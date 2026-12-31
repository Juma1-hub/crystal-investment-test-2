-- Restrict direct admin-membership reads to the user's own membership or
-- a verified Supa Admin. Junior Admins must not enumerate all administrator
-- accounts or use legacy broad-admin RPCs to read conversation/audit content.
DROP POLICY IF EXISTS "Administrators can manage administrator memberships" ON public.crystal_admin_memberships;
CREATE POLICY "Admins read own membership; Supa Admin reads all"
ON public.crystal_admin_memberships
FOR SELECT
TO authenticated
USING (
  user_id=(SELECT auth.uid())
  OR public.crystal_is_supa_admin_v2()
);

DO $migration$
DECLARE
  v_definition text;
  v_quote text := chr(39);
  v_old text;
  v_new text;
BEGIN
  v_old := 'if not public.is_crystal_admin() then raise exception ' || v_quote || 'Administrator access required' || v_quote || '; end if;';
  v_new := 'if not public.crystal_is_supa_admin_v2() then raise exception ' || v_quote || 'Supa Admin access required' || v_quote || '; end if;';
  SELECT pg_get_functiondef('public.admin_list_memberships()'::regprocedure) INTO v_definition;
  IF strpos(v_definition,v_old)=0 THEN
    RAISE EXCEPTION 'Expected legacy membership guard was not found; aborting';
  END IF;
  EXECUTE replace(v_definition,v_old,v_new);
END;
$migration$;

REVOKE ALL ON FUNCTION public.admin_list_activity_feed() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.admin_list_conversation_history() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.is_crystal_admin() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.admin_list_memberships() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_memberships() TO authenticated;
