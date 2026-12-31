-- CRYSTAL INVESTMENTS: reconcile the original table definitions with the
-- legacy allocation RPCs still used by migrations 004/006 and the current
-- eight-division workflow introduced by migration 008.
-- Additive compatibility only. No investor or financial rows are deleted.

begin;

alter table public.investment_allocations
  add column if not exists opportunity_id uuid references public.investment_opportunities(id) on delete restrict,
  add column if not exists contribution_amount numeric(20,6),
  add column if not exists economic_interest numeric(20,8),
  add column if not exists approved_by uuid references auth.users(id) on delete set null,
  add column if not exists terms_version text,
  add column if not exists updated_at timestamptz not null default now(),
  add column if not exists project_name text,
  add column if not exists amount numeric(20,6),
  add column if not exists annual_rate numeric(8,4) not null default 0,
  add column if not exists day_count_basis integer not null default 365,
  add column if not exists terms_reference text,
  add column if not exists approved_at timestamptz,
  add column if not exists created_by uuid references auth.users(id);

-- Backfill the original principal and compatibility timestamps without changing
-- current principal, project labels, approval state, or existing ledger records.
update public.investment_allocations
set contribution_amount = coalesce(contribution_amount, amount),
    terms_version = coalesce(terms_version, terms_reference),
    updated_at = coalesce(updated_at, created_at)
where contribution_amount is null or terms_version is null or updated_at is null;

alter table public.investment_allocations
  alter column contribution_amount set not null;

update public.investment_allocations
set amount = coalesce(amount, contribution_amount),
    project_name = coalesce(nullif(project_name,''), (
      select o.title from public.investment_opportunities o
      where o.id = investment_allocations.opportunity_id
    )),
    terms_reference = coalesce(terms_reference, terms_version, 'Pending approved terms'),
    approved_at = coalesce(approved_at, updated_at)
where amount is null or project_name is null or terms_reference is null;

alter table public.investment_allocations
  alter column amount set not null,
  alter column project_name set not null,
  alter column terms_reference set not null;

alter table public.investment_allocations
  drop constraint if exists investment_allocations_status_check;
alter table public.investment_allocations
  add constraint investment_allocations_status_check
  check (status in (
    'Pending','Approved','Active','Completed','Suspended','Cancelled',
    'pending','approved','active','declined','closed'
  ));

alter table public.deposit_requests
  add column if not exists payment_reference text not null default '',
  add column if not exists sender_name text not null default '',
  add column if not exists client_request_id uuid;

alter table public.deposit_requests
  drop constraint if exists deposit_requests_status_check;
alter table public.deposit_requests
  add constraint deposit_requests_status_check
  check (status in (
    'Submitted','Under Review','Approved','Rejected','Cancelled','Reconciled',
    'pending','under_review','approved','rejected','cancelled'
  ));

alter table public.withdrawal_requests
  drop constraint if exists withdrawal_requests_status_check;
alter table public.withdrawal_requests
  add constraint withdrawal_requests_status_check
  check (status in (
    'Submitted','Under Review','Approved','Rejected','Processing','Paid','Cancelled',
    'pending','under_review','approved','rejected','processing','paid','cancelled'
  ));

create or replace function public.crystal_sync_allocation_compat_columns()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_opportunity_id uuid;
  v_title text;
begin
  -- contribution_amount is the original contribution; amount is the current
  -- principal after any verified redemption. Synchronise only on INSERT.
  if tg_op = 'INSERT' then
    if new.amount is null then new.amount := new.contribution_amount; end if;
    if new.contribution_amount is null then new.contribution_amount := new.amount; end if;
  end if;

  if tg_op = 'INSERT' and new.opportunity_id is null then
    select o.id, o.title into v_opportunity_id, v_title
    from public.investment_opportunities o
    where o.division = new.project_name or o.title = new.project_name
    order by case when o.division = new.project_name then 0 else 1 end
    limit 1;
    if v_opportunity_id is null then
      raise exception 'Allocation must reference one of the eight approved investment divisions';
    end if;
    new.opportunity_id := v_opportunity_id;
    new.project_name := v_title;
  elsif tg_op = 'INSERT' and (new.project_name is null or btrim(new.project_name) = '') then
    select o.title into new.project_name
    from public.investment_opportunities o where o.id = new.opportunity_id;
  elsif tg_op = 'UPDATE' and new.opportunity_id is distinct from old.opportunity_id then
    select o.title into new.project_name
    from public.investment_opportunities o where o.id = new.opportunity_id;
  elsif tg_op = 'UPDATE' and new.project_name is distinct from old.project_name then
    select o.id, o.title into v_opportunity_id, v_title
    from public.investment_opportunities o
    where o.division = new.project_name or o.title = new.project_name
    order by case when o.division = new.project_name then 0 else 1 end
    limit 1;
    if v_opportunity_id is null then
      raise exception 'Allocation must reference one of the eight approved investment divisions';
    end if;
    new.opportunity_id := v_opportunity_id;
    new.project_name := v_title;
  end if;

  if new.amount is null or new.amount <= 0 then
    raise exception 'Allocation amount must be positive';
  end if;
  if new.contribution_amount is null then
    new.contribution_amount := new.amount;
  end if;
  if new.project_name is null or btrim(new.project_name) = '' then
    raise exception 'Allocation division is required';
  end if;
  return new;
end;
$$;

revoke all on function public.crystal_sync_allocation_compat_columns() from public, anon, authenticated;

drop trigger if exists crystal_sync_allocation_compat_columns on public.investment_allocations;
create trigger crystal_sync_allocation_compat_columns
before insert or update of amount, contribution_amount, project_name, opportunity_id
on public.investment_allocations
for each row execute function public.crystal_sync_allocation_compat_columns();

create unique index if not exists deposit_requests_client_request_id_uidx
  on public.deposit_requests(client_request_id)
  where client_request_id is not null;

commit;
