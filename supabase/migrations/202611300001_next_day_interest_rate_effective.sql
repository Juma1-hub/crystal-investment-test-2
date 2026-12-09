-- CRYSTAL INVESTMENTS — enforce the agreed next-day interest-rate effective date.
-- A new annual rate begins at 00:00 Africa/Nairobi on the calendar day after it is saved.
-- The database clock is authoritative; client timestamps cannot backdate or accelerate a rate.
-- Existing rate-history and daily-accrual rows are preserved.

begin;

do $$
begin
  if to_regprocedure('public.crystal_is_supa_admin()') is null
     or to_regprocedure('public.crystal_require_admin_mfa()') is null
     or to_regclass('public.crystal_interest_rate_history') is null
     or to_regclass('public.crystal_admin_audit_log') is null then
    raise exception 'Required CRYSTAL interest-rate security prerequisites are missing; migration stopped';
  end if;
end $$;

create or replace function public.admin_set_global_interest_rate(
  p_annual_rate numeric,
  p_day_count_basis integer,
  p_effective_at timestamptz
) returns uuid
language plpgsql
security definer
set search_path=''
as $$
declare
  v_id uuid;
  v_effective_at timestamptz;
begin
  if not public.crystal_is_supa_admin() then
    raise exception 'Only Supa Admin may change the global interest rate';
  end if;
  perform public.crystal_require_admin_mfa();

  if p_annual_rate is null or p_annual_rate < 0 or p_annual_rate > 100
     or p_day_count_basis is null or p_day_count_basis not in (360,365) then
    raise exception 'Invalid annual rate or day-count basis';
  end if;

  -- Calculate next midnight in Kenya on the server, ignoring the supplied client timestamp.
  v_effective_at := (
    date_trunc('day', timezone('Africa/Nairobi', clock_timestamp()))
    + interval '1 day'
  ) at time zone 'Africa/Nairobi';

  insert into public.crystal_interest_rate_history(
    annual_rate, day_count_basis, effective_at, created_by
  ) values (
    p_annual_rate, p_day_count_basis, v_effective_at, (select auth.uid())
  ) returning id into v_id;

  insert into public.crystal_admin_audit_log(actor_id, action, target_type, target_id, details)
  values (
    (select auth.uid()),
    'global_interest_rate_changed',
    'interest_rate',
    v_id::text,
    jsonb_build_object(
      'annual_rate', p_annual_rate,
      'day_count_basis', p_day_count_basis,
      'effective_at', v_effective_at,
      'timing', 'following_kenya_calendar_day'
    )
  );

  return v_id;
end;
$$;

revoke all on function public.admin_set_global_interest_rate(numeric,integer,timestamptz) from public, anon;
grant execute on function public.admin_set_global_interest_rate(numeric,integer,timestamptz) to authenticated;

commit;
