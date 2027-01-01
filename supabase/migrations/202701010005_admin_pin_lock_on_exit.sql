-- Explicitly lock the current administrator console session when exiting.
CREATE OR REPLACE FUNCTION public.admin_pin_lock()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user uuid := (SELECT auth.uid());
  v_session uuid := nullif((SELECT auth.jwt()->>'session_id'),'')::uuid;
BEGIN
  IF v_user IS NULL OR v_session IS NULL THEN
    RAISE EXCEPTION 'A valid administrator session is required';
  END IF;
  DELETE FROM private.crystal_admin_pin_sessions
  WHERE user_id=v_user AND session_id=v_session;
  INSERT INTO public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  VALUES(v_user,'admin_console_locked','admin',v_user::text,'{}'::jsonb);
END;
$function$;

REVOKE ALL ON FUNCTION public.admin_pin_lock() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_pin_lock() TO authenticated;
