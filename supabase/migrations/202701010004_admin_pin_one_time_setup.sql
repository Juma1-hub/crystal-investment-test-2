-- PIN creation is a one-time setup operation. Subsequent resets must be
-- performed by an already-unlocked Supa Admin to prevent a separate
-- unthrottled current-PIN guessing path.
CREATE OR REPLACE FUNCTION public.admin_pin_set(p_pin text,p_current_pin text DEFAULT NULL)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user uuid := (SELECT auth.uid());
BEGIN
  IF v_user IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.crystal_admin_memberships m
    WHERE m.user_id=v_user AND m.is_active=true
  ) THEN
    RAISE EXCEPTION 'Active administrator access required';
  END IF;
  IF nullif((SELECT auth.jwt()->>'session_id'),'') IS NULL OR NOT EXISTS (
    SELECT 1 FROM auth.sessions s
    WHERE s.id=nullif((SELECT auth.jwt()->>'session_id'),'')::uuid AND s.user_id=v_user
  ) THEN
    RAISE EXCEPTION 'A valid signed-in session is required';
  END IF;
  IF p_pin IS NULL OR p_pin !~ '^[0-9]{8}$' THEN
    RAISE EXCEPTION 'PIN must contain exactly 8 digits';
  END IF;
  IF EXISTS (SELECT 1 FROM private.crystal_admin_pin_credentials c WHERE c.user_id=v_user) THEN
    RAISE EXCEPTION 'An administrator PIN is already set. Ask the Supa Admin to reset it before creating a new one.';
  END IF;

  INSERT INTO private.crystal_admin_pin_credentials(user_id,pin_hash,failed_attempts,locked_until,updated_at)
  VALUES(v_user,extensions.crypt(p_pin,extensions.gen_salt('bf',12)),0,NULL,now());

  DELETE FROM private.crystal_admin_pin_sessions WHERE user_id=v_user;

  INSERT INTO public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  VALUES(v_user,'admin_console_pin_created','admin',v_user::text,jsonb_build_object('pin_length',8));
END;
$function$;
