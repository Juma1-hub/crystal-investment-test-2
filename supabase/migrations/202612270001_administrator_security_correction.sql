-- CRYSTAL INVESTMENTS — repair stale administrator helpers and restrict admin conversations.
-- Forward-only, idempotent security correction. No financial records are modified.
-- Apply only after migration 202611240001 has completed successfully. That baseline
-- removes broad legacy financial policies and installs the module-permission policies.

begin;

do $$
begin
  if to_regclass('public.crystal_admin_memberships') is null
     or to_regclass('public.crystal_admin_conversations') is null
     or to_regprocedure('public.crystal_admin_has_permission(text)') is null
     or to_regprocedure('public.crystal_is_admin()') is null
     or to_regprocedure('public.crystal_is_supa_admin()') is null then
    raise exception 'Canonical CRYSTAL administrator schema is missing; security correction stopped without changes';
  end if;
  if not exists (
    select 1 from information_schema.columns
    where table_schema='public' and table_name='crystal_admin_memberships'
      and column_name='user_id'
  ) or not exists (
    select 1 from information_schema.columns
    where table_schema='public' and table_name='crystal_admin_memberships'
      and column_name='role'
  ) or not exists (
    select 1 from information_schema.columns
    where table_schema='public' and table_name='crystal_admin_memberships'
      and column_name='is_active'
  ) then
    raise exception 'Canonical administrator membership columns are missing; security correction stopped';
  end if;

  -- Fail closed if the permission-based security baseline has not been applied.
  if exists (
    select 1 from pg_policies
    where schemaname='public'
      and (
        (tablename='deposit_requests' and policyname in ('Admins read all deposit requests','Admins review deposit requests'))
        or (tablename='withdrawal_requests' and policyname in ('Admins read all withdrawal requests','Admins review withdrawal requests'))
        or (tablename='investment_allocations' and policyname='Admins manage allocations')
        or (tablename='investor_ledger_entries' and policyname in ('Admins insert ledger entries','Admins read all ledger entries'))
      )
  ) then
    raise exception 'Apply and verify migration 202611240001 before this correction; broad legacy financial policies remain';
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname='public' and tablename='deposit_requests'
      and policyname='Admins with deposit permission read deposit requests'
  ) or not exists (
    select 1 from pg_policies
    where schemaname='public' and tablename='withdrawal_requests'
      and policyname='Admins with withdrawal permission read withdrawal requests'
  ) or not exists (
    select 1 from pg_policies
    where schemaname='public' and tablename='investment_allocations'
      and policyname='Admins with portfolio permission read allocations'
  ) then
    raise exception 'Permission-based financial policies are missing; security correction stopped';
  end if;
end $$;

-- The legacy helpers were still reading the retired admin_memberships table.
-- Use crystal_admin_memberships as the sole source of administrator roles.
create or replace function public.crystal_is_admin()
returns boolean
language sql
stable
security definer
set search_path=''
as $$
  select exists (
    select 1
    from public.crystal_admin_memberships m
    where m.user_id=(select auth.uid())
      and m.is_active=true
  );
$$;

create or replace function public.crystal_is_supa_admin()
returns boolean
language sql
stable
security definer
set search_path=''
as $$
  select exists (
    select 1
    from public.crystal_admin_memberships m
    where m.user_id=(select auth.uid())
      and m.role='Supa Admin'
      and m.is_active=true
  );
$$;

revoke all on function public.crystal_is_admin() from public, anon;
revoke all on function public.crystal_is_supa_admin() from public, anon;
grant execute on function public.crystal_is_admin() to authenticated, service_role;
grant execute on function public.crystal_is_supa_admin() to authenticated, service_role;

-- An active Junior Admin must not automatically see Supa Admin conversations.
drop policy if exists "Only admins read admin conversations"
  on public.crystal_admin_conversations;
drop policy if exists "Admins with conversation permission read admin conversations"
  on public.crystal_admin_conversations;
create policy "Admins with conversation permission read admin conversations"
  on public.crystal_admin_conversations
  for select
  to authenticated
  using (public.crystal_admin_has_permission('admin_conversations'));

-- rls_auto_enable is an event-trigger handler, not an RPC for browser roles.
-- Revoking direct EXECUTE removes unnecessary API exposure while the database
-- event trigger continues to invoke its handler through PostgreSQL's trigger mechanism.
do $$
begin
  if to_regprocedure('public.rls_auto_enable()') is not null then
    execute 'revoke all on function public.rls_auto_enable() from public, anon, authenticated';
  end if;
end $$;

commit;
