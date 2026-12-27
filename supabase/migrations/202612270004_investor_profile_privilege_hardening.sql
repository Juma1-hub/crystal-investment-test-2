-- CRYSTAL INVESTMENTS — close inherited investor-profile table grants and clean duplicate policies.
-- RLS is not a substitute for table privileges: authenticated users must not have
-- INSERT, DELETE or TRUNCATE on investor_profiles.

begin;

revoke all on public.investor_profiles from anon,authenticated;
grant select on public.investor_profiles to authenticated;
grant update (full_name,phone,country,preferred_currency)
  on public.investor_profiles to authenticated;

drop policy if exists "Investors can view their own profile" on public.investor_profiles;
create policy "Investors can view their own profile"
  on public.investor_profiles
  for select to authenticated
  using ((select auth.uid())=id);

drop policy if exists "Investors can update their own profile" on public.investor_profiles;
create policy "Investors can update their own profile"
  on public.investor_profiles
  for update to authenticated
  using ((select auth.uid())=id)
  with check ((select auth.uid())=id);

-- The legacy administrator membership table is retired and has no browser grants.
drop policy if exists "Admin memberships visible to self and admins" on public.admin_memberships;
drop policy if exists "Supa Admin manages admin memberships" on public.admin_memberships;

-- Remove duplicate/redundant policies while retaining the permission-checked policies.
drop policy if exists "Admins read site configuration" on public.crystal_site_configuration;
drop policy if exists "Investors read own ledger entries" on public.investor_ledger_entries;

commit;
