-- CRYSTAL INVESTMENTS — consolidate intended investor/admin SELECT access paths.
-- This removes duplicate permissive policies without broadening access.

begin;

drop policy if exists "Admins with deposit permission read deposit requests" on public.deposit_requests;
drop policy if exists "Investors read own deposit requests" on public.deposit_requests;
create policy "Investors and permitted admins read deposit requests"
  on public.deposit_requests for select to authenticated
  using (investor_id=(select auth.uid()) or public.crystal_admin_has_permission('deposit_approvals'));

drop policy if exists "Admins with portfolio permission read allocations" on public.investment_allocations;
drop policy if exists "Investors read own allocations" on public.investment_allocations;
create policy "Investors and permitted admins read allocations"
  on public.investment_allocations for select to authenticated
  using (investor_id=(select auth.uid()) or public.crystal_admin_has_permission('portfolio'));

drop policy if exists "Admins with distributions permission read distributions" on public.investment_distributions;
drop policy if exists "Investors read own distributions" on public.investment_distributions;
create policy "Investors and permitted admins read distributions"
  on public.investment_distributions for select to authenticated
  using (investor_id=(select auth.uid()) or public.crystal_admin_has_permission('distributions'));

drop policy if exists "Admins with opportunities permission read opportunities" on public.investment_opportunities;
drop policy if exists "Investors read active opportunities" on public.investment_opportunities;
create policy "Investors and permitted admins read opportunities"
  on public.investment_opportunities for select to authenticated
  using (status='Active' or public.crystal_admin_has_permission('opportunities'));

drop policy if exists "Admins with KYC permission read investor documents" on public.investor_documents;
drop policy if exists "Investors read own documents" on public.investor_documents;
create policy "Investors and permitted admins read investor documents"
  on public.investor_documents for select to authenticated
  using (investor_id=(select auth.uid()) or public.crystal_admin_has_permission('kyc'));

drop policy if exists "Admins with reports permission read ledger entries" on public.investor_ledger_entries;
drop policy if exists "Investors read own ledger" on public.investor_ledger_entries;
drop policy if exists "Investors read own ledger entries" on public.investor_ledger_entries;
create policy "Investors and permitted admins read ledger entries"
  on public.investor_ledger_entries for select to authenticated
  using (
    investor_id=(select auth.uid())
    or public.crystal_admin_has_permission('reports')
    or public.crystal_admin_has_permission('portfolio')
  );

drop policy if exists "Admins with investor permission read investor profiles" on public.investor_profiles;
drop policy if exists "Investors can view their own profile" on public.investor_profiles;
create policy "Investors and permitted admins read investor profiles"
  on public.investor_profiles for select to authenticated
  using (id=(select auth.uid()) or public.crystal_admin_has_permission('investors'));

drop policy if exists "Admins with withdrawal permission read withdrawal requests" on public.withdrawal_requests;
drop policy if exists "Investors read own withdrawal requests" on public.withdrawal_requests;
create policy "Investors and permitted admins read withdrawal requests"
  on public.withdrawal_requests for select to authenticated
  using (investor_id=(select auth.uid()) or public.crystal_admin_has_permission('withdrawal_approvals'));

commit;
