-- Read-only verification for the next-day interest-rate function.
select
  p.oid::regprocedure as function_signature,
  pg_get_functiondef(p.oid) as function_definition
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.proname = 'admin_set_global_interest_rate';

-- Review the most recent effective timestamps without changing history.
select id, annual_rate, day_count_basis, effective_at, created_at
from public.crystal_interest_rate_history
order by created_at desc
limit 10;
