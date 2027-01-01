-- Fix PIN unlock binding: use the signed Supabase JWT session_id claim
-- consistently, without a second lookup against auth.sessions. This avoids
-- false negatives when the Auth session has rotated/refreshed while the JWT
-- remains valid. A PIN unlock remains bound to one user + one signed session.

CREATE OR REPLACE FUNCTION private.crystal_admin_pin_unlocked()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT
    (SELECT auth.uid()) IS NOT NULL
    AND nullif((SELECT auth.jwt()->>'session_id'),'') IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM public.crystal_admin_memberships m
      JOIN private.crystal_admin_pin_sessions ps
        ON ps.user_id=m.user_id
       AND ps.session_id=nullif((SELECT auth.jwt()->>'session_id'),'')::uuid
      WHERE m.user_id=(SELECT auth.uid())
        AND m.is_active=true
        AND ps.expires_at>now()
    );
$function$;

CREATE OR REPLACE FUNCTION public.admin_pin_status()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user uuid := (SELECT auth.uid());
  v_session uuid := nullif((SELECT auth.jwt()->>'session_id'),'')::uuid;
  v_hash text;
  v_locked timestamptz;
  v_expiry timestamptz;
BEGIN
  IF v_user IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.crystal_admin_memberships m
    WHERE m.user_id=v_user AND m.is_active=true
  ) THEN
    RAISE EXCEPTION 'Active administrator access required';
  END IF;

  SELECT c.pin_hash,c.locked_until INTO v_hash,v_locked
  FROM private.crystal_admin_pin_credentials c WHERE c.user_id=v_user;

  IF v_session IS NOT NULL THEN
    SELECT ps.expires_at INTO v_expiry
    FROM private.crystal_admin_pin_sessions ps
    WHERE ps.user_id=v_user AND ps.session_id=v_session AND ps.expires_at>now();
  END IF;

  RETURN jsonb_build_object(
    'pin_configured',v_hash IS NOT NULL,
    'unlocked',v_expiry IS NOT NULL,
    'session_available',v_session IS NOT NULL,
    'expires_at',v_expiry,
    'locked_until',CASE WHEN v_locked>now() THEN v_locked ELSE NULL END
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_pin_set(p_pin text,p_current_pin text DEFAULT NULL)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user uuid := (SELECT auth.uid());
  v_session uuid := nullif((SELECT auth.jwt()->>'session_id'),'')::uuid;
BEGIN
  IF v_user IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.crystal_admin_memberships m
    WHERE m.user_id=v_user AND m.is_active=true
  ) THEN
    RAISE EXCEPTION 'Active administrator access required';
  END IF;
  IF v_session IS NULL THEN
    RAISE EXCEPTION 'Your signed-in session is missing its security identifier. Sign out and sign in again.';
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

CREATE OR REPLACE FUNCTION public.admin_pin_verify(p_pin text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user uuid := (SELECT auth.uid());
  v_session uuid := nullif((SELECT auth.jwt()->>'session_id'),'')::uuid;
  v_hash text;
  v_attempts integer;
  v_locked timestamptz;
  v_next_lock timestamptz;
  v_expiry timestamptz;
BEGIN
  IF v_user IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.crystal_admin_memberships m
    WHERE m.user_id=v_user AND m.is_active=true
  ) THEN
    RAISE EXCEPTION 'Active administrator access required';
  END IF;
  IF v_session IS NULL THEN
    RAISE EXCEPTION 'Your signed-in session is missing its security identifier. Sign out and sign in again.';
  END IF;

  SELECT c.pin_hash,c.failed_attempts,c.locked_until
  INTO v_hash,v_attempts,v_locked
  FROM private.crystal_admin_pin_credentials c
  WHERE c.user_id=v_user FOR UPDATE;

  IF v_hash IS NULL THEN
    RETURN jsonb_build_object('verified',false,'pin_setup_required',true);
  END IF;
  IF v_locked>now() THEN
    RETURN jsonb_build_object('verified',false,'locked_until',v_locked);
  END IF;

  IF p_pin IS NULL OR p_pin !~ '^[0-9]{8}$'
     OR extensions.crypt(p_pin,v_hash)<>v_hash THEN
    v_attempts:=CASE WHEN v_locked IS NOT NULL AND v_locked<=now() THEN 0 ELSE coalesce(v_attempts,0) END;
    v_attempts:=v_attempts+1;
    v_next_lock:=CASE WHEN v_attempts>=5 THEN now()+interval '15 minutes' ELSE NULL END;
    UPDATE private.crystal_admin_pin_credentials
    SET failed_attempts=v_attempts,locked_until=v_next_lock,updated_at=now()
    WHERE user_id=v_user;
    RETURN jsonb_build_object(
      'verified',false,
      'attempts_remaining',greatest(5-v_attempts,0),
      'locked_until',v_next_lock
    );
  END IF;

  UPDATE private.crystal_admin_pin_credentials
  SET failed_attempts=0,locked_until=NULL,updated_at=now()
  WHERE user_id=v_user;

  v_expiry:=now()+interval '15 minutes';
  INSERT INTO private.crystal_admin_pin_sessions(user_id,session_id,unlocked_at,expires_at)
  VALUES(v_user,v_session,now(),v_expiry)
  ON CONFLICT(user_id,session_id) DO UPDATE
    SET unlocked_at=excluded.unlocked_at,expires_at=excluded.expires_at;

  INSERT INTO public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  VALUES(v_user,'admin_console_pin_verified','admin',v_user::text,'{}'::jsonb);

  RETURN jsonb_build_object('verified',true,'expires_at',v_expiry);
END;
$function$;
