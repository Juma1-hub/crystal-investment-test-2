-- Further constrain the bootstrap exception: the credential row must
-- already exist in this same transaction before the creation audit event.
CREATE OR REPLACE FUNCTION public.crystal_attach_audit_actor_name()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user uuid := (SELECT auth.uid());
  v_session text := nullif((SELECT auth.jwt()->>'session_id'),'');
  v_is_pin_bootstrap boolean := false;
BEGIN
  IF NEW.actor_id IS NOT NULL THEN
    v_is_pin_bootstrap :=
      NEW.action='admin_console_pin_created'
      AND NEW.actor_id=v_user
      AND v_session IS NOT NULL
      AND EXISTS (
        SELECT 1
        FROM public.crystal_admin_memberships m
        WHERE m.user_id=v_user AND m.is_active=true
      )
      AND EXISTS (
        SELECT 1
        FROM private.crystal_admin_pin_credentials c
        WHERE c.user_id=v_user
      );

    IF NOT v_is_pin_bootstrap THEN
      PERFORM public.crystal_require_admin_mfa();
    END IF;

    NEW.details:=jsonb_set(
      coalesce(NEW.details,'{}'::jsonb),
      '{admin_name}',
      to_jsonb(coalesce(public.crystal_actor_name(NEW.actor_id),'Administrator')),
      true
    );
  END IF;
  RETURN NEW;
END;
$function$;
