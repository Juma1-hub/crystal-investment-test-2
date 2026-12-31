-- Keep web-push VAPID private material in Supabase Vault, never in source
-- control or browser environment variables. Only the service role can retrieve it.
CREATE OR REPLACE FUNCTION public.crystal_get_push_vapid_config()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_public text;
  v_private text;
  v_subject text;
BEGIN
  IF auth.role() IS DISTINCT FROM 'service_role' THEN
    RAISE EXCEPTION 'Trusted notification service required';
  END IF;

  SELECT decrypted_secret INTO v_public
  FROM vault.decrypted_secrets WHERE name='crystal_vapid_public_key' LIMIT 1;
  SELECT decrypted_secret INTO v_private
  FROM vault.decrypted_secrets WHERE name='crystal_vapid_private_key' LIMIT 1;
  SELECT decrypted_secret INTO v_subject
  FROM vault.decrypted_secrets WHERE name='crystal_vapid_subject' LIMIT 1;

  IF coalesce(v_public,'')='' OR coalesce(v_private,'')='' OR coalesce(v_subject,'')='' THEN
    RAISE EXCEPTION 'Web push delivery keys are not configured';
  END IF;

  RETURN jsonb_build_object(
    'public_key',v_public,
    'private_key',v_private,
    'subject',v_subject
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.crystal_get_push_vapid_config() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.crystal_get_push_vapid_config() TO service_role;
