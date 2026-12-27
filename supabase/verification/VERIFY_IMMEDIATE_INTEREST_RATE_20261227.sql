-- Read-only verification for immediate interest-rate activation.
-- The function must ignore client-supplied p_effective_at and use the server save timestamp.

select
  p.oid::regprocedure as function_signature,
  pg_get_functiondef(p.oid) as function_definition
from pg_proc p
join pg_namespace n on n.oid=p.pronamespace
where n.nspname='public'
  and p.proname='admin_set_global_interest_rate';

select id,annual_rate,day_count_basis,effective_at,created_at
from public.crystal_interest_rate_history
order by created_at desc
limit 10;

-- Compare effective_at to created_at for newly saved rows.
select id,annual_rate,effective_at,created_at,
       abs(extract(epoch from (effective_at-created_at))) as timestamp_difference_seconds
from public.crystal_interest_rate_history
order by created_at desc
limit 10;
