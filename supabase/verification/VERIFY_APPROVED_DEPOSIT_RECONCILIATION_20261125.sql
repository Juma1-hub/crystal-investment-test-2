-- Read-only verification for the approved-deposit reconciliation and provider-gate migration.
-- Run after migrations 24, 25 and 26 on a staging clone.

select
  'approved-deposit reconciliation RPC exists' as check_name,
  to_regprocedure('public.admin_reconcile_approved_deposit_v2(uuid,text)') is not null as passed;

select
  'only authenticated callers may execute reconciliation' as check_name,
  not has_function_privilege('anon','public.admin_reconcile_approved_deposit_v2(uuid,text)','EXECUTE')
  and has_function_privilege('authenticated','public.admin_reconcile_approved_deposit_v2(uuid,text)','EXECUTE') as passed;

select
  'eight canonical KES divisions are active with terms and risk disclosures' as check_name,
  count(*)=8 as passed,
  count(*) as active_division_count
from public.investment_opportunities
where division in (
  'Energy & Petroleum','Agriculture & Agribusiness','Real Estate & Infrastructure',
  'Mining & Minerals','Shipping & Logistics','Technology & Innovation',
  'Global Markets & Securities','General Investments & Acquisitions'
)
  and status='Active'
  and currency='KES'
  and 'KES'=any(supported_currencies)
  and coalesce(trim(terms_version),'')<>''
  and coalesce(trim(risk_disclosure),'')<>'';

select
  'manual verification remains enabled for every processing category' as check_name,
  count(*)=7 and bool_and(manual_enabled=true) as passed,
  count(*) as configured_categories
from public.crystal_transaction_processing_settings;

select
  'internal eight-division allocation is automatic' as check_name,
  coalesce(bool_and(automatic_enabled and manual_enabled),false) as passed
from public.crystal_transaction_processing_settings
where category='allocations';

select
  'provider capability registry is not directly accessible to browser roles' as check_name,
  not has_table_privilege('anon','public.crystal_provider_capabilities','SELECT')
  and not has_table_privilege('authenticated','public.crystal_provider_capabilities','SELECT') as passed;
