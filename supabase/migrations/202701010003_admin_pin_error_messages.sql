-- Replace the last stale AAL2 wording with the new PIN guard wording.
DO $migration$
DECLARE v_definition text;
BEGIN
  SELECT pg_get_functiondef('public.admin_list_investor_profiles_v2()'::regprocedure)
    INTO v_definition;
  v_definition:=replace(
    v_definition,
    'Investor management permission with MFA (AAL2) is required',
    'A verified administrator PIN and investor-management permission are required'
  );
  EXECUTE v_definition;
END;
$migration$;
