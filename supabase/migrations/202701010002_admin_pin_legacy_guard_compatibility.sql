-- Keep legacy admin helper RPCs aligned with the PIN-gated authorization model
-- and replace stale MFA wording in protected admin error messages.

CREATE OR REPLACE FUNCTION public.crystal_is_admin()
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

CREATE OR REPLACE FUNCTION public.crystal_is_supa_admin()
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

DO $migration$
DECLARE
  r record;
  v_definition text;
BEGIN
  FOR r IN
    SELECT p.oid
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public'
      AND p.prokind='f'
      AND p.proname IN (
        'admin_acknowledge_security_alert',
        'admin_get_platform_snapshot_v2',
        'admin_get_site_configuration',
        'admin_list_audit_log_v2',
        'admin_list_general_notifications',
        'admin_list_investor_profiles_v2',
        'admin_list_security_alerts',
        'admin_save_site_configuration',
        'admin_update_security_alert_status'
      )
  LOOP
    v_definition:=pg_get_functiondef(r.oid);
    v_definition:=replace(v_definition,'Security alerts permission with MFA (AAL2) is required','A verified administrator PIN and security-alert permission are required');
    v_definition:=replace(v_definition,'Supa Admin access with MFA (AAL2) is required','A verified administrator PIN and Supa Admin access are required');
    v_definition:=replace(v_definition,'AAL2 administrator permission for this configuration is required','Administrator PIN and permission for this configuration are required');
    v_definition:=replace(v_definition,'Reports permission with MFA (AAL2) is required','A verified administrator PIN and reports permission are required');
    v_definition:=replace(v_definition,'Platform settings permission and AAL2 are required','Platform settings permission and a verified administrator PIN are required');
    v_definition:=replace(v_definition,'Website content permission and AAL2 are required','Website content permission and a verified administrator PIN are required');
    EXECUTE v_definition;
  END LOOP;
END;
$migration$;
