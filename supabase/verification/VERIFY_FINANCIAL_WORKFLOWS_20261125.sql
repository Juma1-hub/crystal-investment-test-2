-- Read-only verification for 202611250001_complete_financial_review_and_payout_workflows.sql
-- Run after applying migrations to a staging clone. This script performs no writes.

select
  count(*) as canonical_divisions,
  count(*) filter (where status='Active' and currency='KES' and 'KES'=any(supported_currencies)) as active_kes_divisions,
  count(distinct division) as distinct_divisions
from public.investment_opportunities
where division in (
  'Energy & Petroleum','Agriculture & Agribusiness','Real Estate & Infrastructure',
  'Mining & Minerals','Shipping & Logistics','Technology & Innovation',
  'Global Markets & Securities','General Investments & Acquisitions'
);

select
  to_regprocedure('public.admin_review_financial_request_v2(text,uuid,text,text)') is not null as deposit_withdrawal_review_rpc_exists,
  has_function_privilege('authenticated','public.admin_review_financial_request_v2(text,uuid,text,text)','EXECUTE') as authenticated_can_call_review_rpc,
  to_regprocedure('public.admin_confirm_withdrawal_payout_manual(uuid,text,text)') is not null as manual_payout_rpc_exists,
  has_function_privilege('authenticated','public.admin_confirm_withdrawal_payout_manual(uuid,text,text)','EXECUTE') as authenticated_can_call_manual_payout_rpc,
  to_regprocedure('public.admin_cancel_approved_withdrawal(uuid,text)') is not null as approved_withdrawal_cancel_rpc_exists,
  has_function_privilege('authenticated','public.admin_cancel_approved_withdrawal(uuid,text)','EXECUTE') as authenticated_can_call_cancel_rpc,
  has_function_privilege('authenticated','public.crystal_accrue_all_daily_earnings(date)','EXECUTE') as authenticated_can_call_daily_accrual,
  has_function_privilege('service_role','public.crystal_accrue_all_daily_earnings(date)','EXECUTE') as service_role_can_call_daily_accrual;

select category,automatic_enabled,manual_enabled
from public.crystal_transaction_processing_settings
order by category;

select
  count(*) filter(where status='approved') as approved_withdrawals,
  count(*) filter(where status='paid' and payout_confirmed_at is not null and payout_provider_reference is not null) as confirmed_paid_withdrawals,
  count(*) filter(where status='approved' and posted_at is null) as approved_awaiting_payout,
  count(*) filter(where status='paid' and posted_at is null) as paid_without_ledger_posting
from public.withdrawal_requests;

select
  count(*) as approved_deposits,
  count(*) filter(where exists(
    select 1 from public.investor_ledger_entries l
    where l.source_type='Deposit' and l.source_id=d.id and l.entry_type='Credit'
      and l.investor_id=d.investor_id and l.amount=d.amount and l.currency=d.currency
  )) as approved_deposits_with_matching_ledger_credit,
  count(*) filter(where not exists(
    select 1 from public.investor_ledger_entries l
    where l.source_type='Deposit' and l.source_id=d.id and l.entry_type='Credit'
  )) as approved_deposits_without_ledger_credit
from public.deposit_requests d where lower(d.status)='approved';

select
  count(*) filter(where lower(status)='active') as active_allocations,
  count(*) filter(where source_deposit_id is not null) as deposit_linked_allocations,
  count(distinct source_deposit_id) filter(where source_deposit_id is not null) as deposits_with_allocations
from public.investment_allocations;

-- Confirm that the fixed source no longer contains the earlier undeclared variable typo.
select position('v_allocation.' in pg_get_functiondef('public.crystal_accrue_all_daily_earnings(date)'::regprocedure))=0
  as daily_accrual_function_has_no_undeclared_allocation_reference;
