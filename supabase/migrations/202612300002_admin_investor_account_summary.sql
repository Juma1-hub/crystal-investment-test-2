-- CRYSTAL INVESTMENTS — accurate administrator investor account summary.
-- Values are derived from ledger, current allocation principal, accruals and pending withdrawal reservations.
-- No financial records are written or changed.

begin;

create or replace function public.admin_list_investor_profiles_v2()
returns table(
  id uuid,
  email text,
  full_name text,
  phone text,
  country text,
  preferred_currency text,
  created_at timestamptz,
  account_status text,
  available_balance numeric,
  invested_capital numeric,
  accumulated_interest numeric
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.crystal_admin_has_permission('investors') then
    raise exception 'Investor management permission with MFA (AAL2) is required';
  end if;

  return query
  select
    p.id,
    u.email::text,
    p.full_name,
    p.phone,
    p.country,
    p.preferred_currency,
    p.created_at,
    'Registered'::text,
    greatest(coalesce(l.cash,0)+coalesce(e.interest,0)-coalesce(w.reserved,0),0)::numeric,
    coalesce(a.principal,0)::numeric,
    coalesce(e.interest,0)::numeric
  from public.investor_profiles p
  join auth.users u on u.id=p.id
  left join lateral (
    select coalesce(sum(case when lower(le.entry_type)='credit' then le.amount else -le.amount end),0)::numeric as cash
    from public.investor_ledger_entries le
    where le.investor_id=p.id and le.currency='KES'
  ) l on true
  left join lateral (
    select coalesce(sum(a.amount),0)::numeric as principal
    from public.investment_allocations a
    where a.investor_id=p.id and a.currency='KES' and lower(a.status)='active'
  ) a on true
  left join lateral (
    select coalesce(sum(greatest(d.amount-coalesce(d.redeemed_amount,0),0)),0)::numeric as interest
    from public.investment_daily_accruals d
    where d.investor_id=p.id and d.currency='KES'
  ) e on true
  left join lateral (
    select coalesce(sum(r.amount),0)::numeric as reserved
    from public.withdrawal_requests r
    where r.investor_id=p.id and r.currency='KES'
      and lower(r.status) in ('pending','submitted','under review','under_review','approved','processing')
      and r.posted_at is null
  ) w on true
  order by p.created_at desc;
end;
$$;

revoke all on function public.admin_list_investor_profiles_v2() from public,anon;
grant execute on function public.admin_list_investor_profiles_v2() to authenticated;

commit;
