-- Replace the Admin Console TOTP gate with a per-administrator 8-digit PIN.
-- PINs are bcrypt-hashed, bound to the current Supabase Auth session, and
-- protected by database-side lockout. Existing Auth MFA factors are not deleted.

CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC, anon, authenticated;

CREATE TABLE IF NOT EXISTS private.crystal_admin_pin_credentials (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  pin_hash text NOT NULL,
  failed_attempts integer NOT NULL DEFAULT 0 CHECK (failed_attempts >= 0),
  locked_until timestamptz,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS private.crystal_admin_pin_sessions (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  session_id uuid NOT NULL,
  unlocked_at timestamptz NOT NULL DEFAULT now(),
  expires_at timestamptz NOT NULL,
  PRIMARY KEY (user_id, session_id)
);

REVOKE ALL ON TABLE private.crystal_admin_pin_credentials FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE private.crystal_admin_pin_sessions FROM PUBLIC, anon, authenticated;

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
      JOIN auth.sessions s
        ON s.user_id=m.user_id
       AND s.id=nullif((SELECT auth.jwt()->>'session_id'),'')::uuid
      JOIN private.crystal_admin_pin_sessions ps
        ON ps.user_id=m.user_id
       AND ps.session_id=s.id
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

  SELECT ps.expires_at INTO v_expiry
  FROM private.crystal_admin_pin_sessions ps
  JOIN auth.sessions s ON s.id=ps.session_id AND s.user_id=ps.user_id
  WHERE ps.user_id=v_user AND ps.session_id=v_session AND ps.expires_at>now();

  RETURN jsonb_build_object(
    'pin_configured',v_hash IS NOT NULL,
    'unlocked',v_expiry IS NOT NULL,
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
  v_existing text;
  v_locked timestamptz;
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

  SELECT c.pin_hash,c.locked_until INTO v_existing,v_locked
  FROM private.crystal_admin_pin_credentials c
  WHERE c.user_id=v_user FOR UPDATE;

  IF v_existing IS NOT NULL THEN
    IF v_locked>now() THEN RAISE EXCEPTION 'PIN is temporarily locked. Try again after the lockout expires.'; END IF;
    IF p_current_pin IS NULL OR p_current_pin !~ '^[0-9]{8}$'
       OR extensions.crypt(p_current_pin,v_existing)<>v_existing THEN
      RAISE EXCEPTION 'Current administrator PIN was not accepted';
    END IF;
  END IF;

  INSERT INTO private.crystal_admin_pin_credentials(user_id,pin_hash,failed_attempts,locked_until,updated_at)
  VALUES(v_user,extensions.crypt(p_pin,extensions.gen_salt('bf',12)),0,NULL,now())
  ON CONFLICT(user_id) DO UPDATE
    SET pin_hash=excluded.pin_hash,failed_attempts=0,locked_until=NULL,updated_at=now();

  DELETE FROM private.crystal_admin_pin_sessions WHERE user_id=v_user;

  INSERT INTO public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  VALUES(v_user,CASE WHEN v_existing IS NULL THEN 'admin_console_pin_created' ELSE 'admin_console_pin_changed' END,
    'admin',v_user::text,jsonb_build_object('pin_length',8));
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
  IF v_session IS NULL OR NOT EXISTS (
    SELECT 1 FROM auth.sessions s WHERE s.id=v_session AND s.user_id=v_user
  ) THEN
    RAISE EXCEPTION 'A valid signed-in session is required';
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

CREATE OR REPLACE FUNCTION public.admin_pin_reset(p_user_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT private.crystal_admin_pin_unlocked() OR NOT public.crystal_is_supa_admin_v2() THEN
    RAISE EXCEPTION 'Unlocked Supa Admin access is required to reset an administrator PIN';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.crystal_admin_memberships m
    WHERE m.user_id=p_user_id AND m.is_active=true
  ) THEN
    RAISE EXCEPTION 'Active administrator account not found';
  END IF;
  DELETE FROM private.crystal_admin_pin_credentials WHERE user_id=p_user_id;
  DELETE FROM private.crystal_admin_pin_sessions WHERE user_id=p_user_id;
  INSERT INTO public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  VALUES((SELECT auth.uid()),'admin_console_pin_reset','admin',p_user_id::text,'{}'::jsonb);
END;
$function$;

-- All privileged admin operations now require a valid database-side PIN unlock
-- for the current authenticated session rather than Supabase AAL2/TOTP.
CREATE OR REPLACE FUNCTION public.crystal_admin_has_permission(p_permission text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT private.crystal_admin_pin_unlocked() AND EXISTS (
    SELECT 1 FROM public.crystal_admin_memberships m
    WHERE m.user_id=(SELECT auth.uid()) AND m.is_active=true
      AND (m.role='Supa Admin' OR coalesce((m.permissions->>p_permission)::boolean,false))
  );
$function$;

CREATE OR REPLACE FUNCTION public.crystal_is_supa_admin_v2()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT private.crystal_admin_pin_unlocked() AND EXISTS (
    SELECT 1 FROM public.crystal_admin_memberships m
    WHERE m.user_id=(SELECT auth.uid()) AND m.role='Supa Admin' AND m.is_active=true
  );
$function$;

CREATE OR REPLACE FUNCTION public.crystal_require_admin_mfa()
RETURNS void
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT private.crystal_admin_pin_unlocked() THEN
    RAISE EXCEPTION 'A verified 8-digit administrator PIN is required';
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.can_manage_crystal_referrals()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT private.crystal_admin_pin_unlocked() AND EXISTS (
    SELECT 1 FROM public.crystal_admin_memberships m
    WHERE m.user_id=(SELECT auth.uid()) AND m.is_active=true
      AND (m.role='Supa Admin' OR coalesce((m.permissions->>'referrals')::boolean,false))
  );
$function$;

CREATE OR REPLACE FUNCTION public.is_crystal_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT private.crystal_admin_pin_unlocked() AND EXISTS (
    SELECT 1 FROM public.crystal_admin_memberships m
    WHERE m.user_id=(SELECT auth.uid()) AND m.is_active=true
  );
$function$;

CREATE OR REPLACE FUNCTION public.admin_update_junior_permissions(p_user_id uuid,p_permissions jsonb)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_previous jsonb;
  v_key text;
BEGIN
  IF (SELECT auth.uid()) IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  IF NOT private.crystal_admin_pin_unlocked() OR NOT public.crystal_is_supa_admin_v2() THEN
    RAISE EXCEPTION 'Unlocked Supa Admin access is required';
  END IF;
  IF p_permissions IS NULL OR jsonb_typeof(p_permissions)<>'object' THEN
    RAISE EXCEPTION 'Permissions must be supplied as a JSON object';
  END IF;

  FOR v_key IN SELECT key FROM jsonb_object_keys(p_permissions) AS keys(key) LOOP
    IF v_key NOT IN (
      'overview','analytics','investors','kyc','deposit_approvals',
      'withdrawal_approvals','portfolio','opportunities','distributions',
      'referrals','team','website_content','platform_settings',
      'market_conditions','support','reports','admin_conversations',
      'system_health','security_alerts'
    ) THEN
      RAISE EXCEPTION 'Unsupported Junior Admin permission: %',v_key;
    END IF;
    IF jsonb_typeof(p_permissions->v_key)<>'boolean' THEN
      RAISE EXCEPTION 'Permission % must be true or false',v_key;
    END IF;
  END LOOP;

  SELECT m.permissions INTO v_previous
  FROM public.crystal_admin_memberships m
  WHERE m.user_id=p_user_id AND m.is_active=true AND m.role='Junior Admin'
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Active Junior Admin account not found'; END IF;

  UPDATE public.crystal_admin_memberships
  SET permissions=p_permissions,updated_at=now()
  WHERE user_id=p_user_id AND role='Junior Admin' AND is_active=true;

  INSERT INTO public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  VALUES((SELECT auth.uid()),'junior_admin_permissions_updated','admin',p_user_id::text,
    jsonb_build_object('previous_permissions',coalesce(v_previous,'{}'::jsonb),'new_permissions',p_permissions));
END;
$function$;

REVOKE ALL ON FUNCTION public.admin_pin_status() FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.admin_pin_set(text,text) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.admin_pin_verify(text) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.admin_pin_reset(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_pin_status() TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_pin_set(text,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_pin_verify(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_pin_reset(uuid) TO authenticated;

REVOKE ALL ON FUNCTION private.crystal_admin_pin_unlocked() FROM PUBLIC,anon,authenticated;
