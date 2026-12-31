-- Automatically populate the protected security-alert inbox from sensitive
-- administrator audit events. Email delivery is intentionally separate and
-- requires an approved email provider integration.
CREATE OR REPLACE FUNCTION public.crystal_capture_admin_security_event()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_severity text;
  v_category text;
  v_title text;
  v_affected_user uuid;
BEGIN
  CASE NEW.action
    WHEN 'administrator_membership_changed' THEN
      v_severity := 'critical';
      v_category := 'administrator_access';
      v_title := 'Administrator access or role changed';
      v_affected_user := CASE WHEN coalesce(NEW.target_id,'') ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN NEW.target_id::uuid ELSE NEW.actor_id END;
    WHEN 'administrator_membership_removed' THEN
      v_severity := 'critical';
      v_category := 'administrator_access';
      v_title := 'Administrator access removed';
      v_affected_user := CASE WHEN coalesce(NEW.target_id,'') ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN NEW.target_id::uuid ELSE NEW.actor_id END;
    WHEN 'junior_admin_permissions_updated' THEN
      v_severity := 'high';
      v_category := 'administrator_permissions';
      v_title := 'Junior Admin permissions changed';
      v_affected_user := CASE WHEN coalesce(NEW.target_id,'') ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN NEW.target_id::uuid ELSE NEW.actor_id END;
    WHEN 'global_interest_rate_changed' THEN
      v_severity := 'high';
      v_category := 'financial_control';
      v_title := 'Global investment interest rate changed';
      v_affected_user := NEW.actor_id;
    WHEN 'withdrawal_payout_manually_confirmed' THEN
      v_severity := 'medium';
      v_category := 'financial_control';
      v_title := 'Withdrawal payout manually confirmed';
      v_affected_user := NEW.actor_id;
    ELSE
      RETURN NEW;
  END CASE;

  INSERT INTO public.crystal_admin_security_alerts(
    severity,category,title,description,affected_user_id,status,created_at,updated_at
  ) VALUES (
    v_severity,
    v_category,
    v_title,
    'Automatically generated from the administrator audit log. Review the linked audit record for full context.',
    v_affected_user,
    'open',
    NEW.created_at,
    now()
  );
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.crystal_capture_admin_security_event() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS crystal_admin_security_event_ingestion ON public.crystal_admin_audit_log;
CREATE TRIGGER crystal_admin_security_event_ingestion
AFTER INSERT ON public.crystal_admin_audit_log
FOR EACH ROW
EXECUTE FUNCTION public.crystal_capture_admin_security_event();
