-- Read-only verification for 202611240001_live_security_and_processing_controls.sql

-- 1. Confirm the authoritative admin wrappers use crystal_admin_memberships.
select p.proname, pg_get_functiondef(p.oid) as definition
from pg_proc p join pg_namespace n on n.oid=p.pronamespace
where n.nspname='public' and p.proname in ('crystal_is_admin','crystal_is_supa_admin');

-- 2. Confirm authenticated cannot directly write/truncate financial tables.
select c.relname as table_name,
  has_table_privilege('authenticated',c.oid,'SELECT') as can_select,
  has_table_privilege('authenticated',c.oid,'INSERT') as can_insert,
  has_table_privilege('authenticated',c.oid,'UPDATE') as can_update,
  has_table_privilege('authenticated',c.oid,'DELETE') as can_delete,
  has_table_privilege('authenticated',c.oid,'TRUNCATE') as can_truncate
from pg_class c join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public' and c.relkind='r' and c.relname in (
 'deposit_requests','withdrawal_requests','investment_allocations','investment_distributions',
 'investment_earnings','referral_commissions','investor_ledger_entries'
) order by c.relname;

-- 3. Confirm broad policies are gone and module-scoped policies remain.
select tablename,policyname,cmd,qual,with_check
from pg_policies
where schemaname='public' and tablename in (
 'deposit_requests','withdrawal_requests','investment_allocations','investment_distributions','investor_ledger_entries'
) order by tablename,policyname;

-- 4. Confirm distribution functions exist and are callable only through intended roles.
select p.proname,pg_get_function_identity_arguments(p.oid) as arguments,p.prosecdef,p.proacl
from pg_proc p join pg_namespace n on n.oid=p.pronamespace
where n.nspname='public' and p.proname in (
 'admin_list_investment_distributions','admin_update_distribution_status',
 'admin_confirm_distribution_payout_manual','crystal_confirm_distribution_payout'
) order by p.proname;

-- 5. Confirm KES-only guards are attached. Existing historical USD/GBP rows are intentionally retained.
select c.relname as table_name,t.tgname as trigger_name,pg_get_triggerdef(t.oid) as trigger_definition
from pg_trigger t join pg_class c on c.oid=t.tgrelid join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public' and not t.tgisinternal and t.tgname like 'crystal_kes_only_%'
order by c.relname;

-- 6. Confirm referral trigger function only creates commissions for interest earnings.
select pg_get_functiondef('public.create_crystal_referral_commission()'::regprocedure);

-- 7. Confirm manual mode defaults and automatic processing remains disabled until provider verification.
select s.category,s.automatic_enabled,s.manual_enabled,
  exists(select 1 from public.crystal_provider_capabilities p
    where p.category=s.category and p.is_active=true and p.verified_at is not null) as provider_ready
from public.crystal_transaction_processing_settings s order by s.category;

-- 8. Confirm financial approval functions remain fail-closed pending reconciliation.
select routine_name,specific_name,privilege_type,grantee
from information_schema.routine_privileges
where specific_schema='public' and routine_name in (
 'admin_review_financial_request','admin_create_investment_allocation',
 'admin_set_investment_allocation_status','admin_update_investment_allocation','investor_submit_withdrawal'
) and grantee='authenticated'
order by routine_name,specific_name;

-- 9. Historical currency counts: this query is read-only and does not modify rows.
select 'deposit_requests' as table_name,currency,count(*) as rows
from public.deposit_requests group by currency
union all select 'withdrawal_requests',currency,count(*) from public.withdrawal_requests group by currency
union all select 'investment_allocations',currency,count(*) from public.investment_allocations group by currency
union all select 'investment_distributions',currency,count(*) from public.investment_distributions group by currency
union all select 'investment_earnings',currency,count(*) from public.investment_earnings group by currency
union all select 'referral_commissions',currency,count(*) from public.referral_commissions group by currency
union all select 'investor_ledger_entries',currency,count(*) from public.investor_ledger_entries group by currency
order by table_name,currency;

-- 10. Confirm immediate interest-rate save and Kenya-local intraday accrual functions.
select p.proname,pg_get_function_identity_arguments(p.oid) as arguments,p.prosecdef,p.proacl
from pg_proc p join pg_namespace n on n.oid=p.pronamespace
where n.nspname='public' and p.proname in (
 'admin_set_global_interest_rate','crystal_accrue_all_daily_earnings','investor_get_daily_income_summary'
) order by p.proname;

-- 11. Confirm the accrual scheduler has not silently created any financial earnings.
select currency,count(*) as accrual_rows,min(accrual_date) as first_accrual_date,
       max(accrual_date) as latest_accrual_date,sum(amount) as total_recorded_accrual
from public.investment_daily_accruals
group by currency order by currency;

-- 12. Confirm new M-Pesa metadata and provider verification event table exist.
select column_name,data_type,column_default
from information_schema.columns
where table_schema='public' and table_name='deposit_requests'
  and column_name in ('provider_checkout_request_id','provider_merchant_request_id','provider_status','provider_receipt','provider_phone','provider_verified_at')
order by column_name;
select to_regclass('public.crystal_deposit_verification_events') as deposit_verification_events_table;

-- 13. Confirm opportunity metadata is KES-only (non-financial configuration rows).
select count(*) as non_kes_opportunities
from public.investment_opportunities
where currency is distinct from 'KES'
   or supported_currencies is distinct from array['KES']::text[];

-- 14. Confirm new deposit submission is KES-only and the legacy overload is not executable by authenticated.
select p.proname,pg_get_function_identity_arguments(p.oid) as arguments,p.proacl
from pg_proc p join pg_namespace n on n.oid=p.pronamespace
where n.nspname='public' and p.proname='investor_submit_deposit'
order by arguments;

-- 15. Confirm no provider callback has been mistaken for a deposit approval.
select provider_status,count(*) as requests
from public.deposit_requests
group by provider_status order by provider_status;

-- 16. Confirm the eight investment divisions are present as KES-only Draft opportunities.
select division,status,currency,supported_currencies
from public.investment_opportunities
order by division;

-- 17. Confirm frontend RPCs for analytics, site configuration, opportunities and conversations exist.
select p.proname,pg_get_function_identity_arguments(p.oid) as arguments,p.prosecdef,p.proacl
from pg_proc p join pg_namespace n on n.oid=p.pronamespace
where n.nspname='public' and p.proname in (
 'admin_get_analytics_summary','admin_get_daily_transaction_history',
 'admin_get_site_configuration','admin_save_site_configuration','crystal_get_public_site_configuration',
 'crystal_get_public_investment_divisions','admin_update_opportunity_status','admin_update_investment_opportunity_terms',
 'admin_send_conversation_message','admin_update_support_message','admin_archive_resolved_support_message','admin_get_system_health'
) order by p.proname;

-- 18. Confirm authenticated users cannot directly write or truncate support, audit or conversation history.
select table_name,
  has_table_privilege('authenticated','public.'||table_name,'INSERT') as can_insert,
  has_table_privilege('authenticated','public.'||table_name,'UPDATE') as can_update,
  has_table_privilege('authenticated','public.'||table_name,'DELETE') as can_delete,
  has_table_privilege('authenticated','public.'||table_name,'TRUNCATE') as can_truncate
from (values ('crystal_support_messages'),('crystal_admin_audit_log'),('crystal_admin_conversations'),('crystal_site_configuration')) as t(table_name)
order by table_name;

-- 19. Confirm the private KYC bucket and reviewer/upload functions are present.
select id,name,public,file_size_limit,allowed_mime_types
from storage.buckets where id='investor-documents';
select p.proname,pg_get_function_identity_arguments(p.oid) as arguments,p.proacl
from pg_proc p join pg_namespace n on n.oid=p.pronamespace
where n.nspname='public' and p.proname in (
 'admin_list_kyc_investor_names','admin_review_investor_document',
 'admin_save_branch','admin_deactivate_branch','admin_save_team_member','admin_deactivate_team_member'
) order by p.proname;

-- 20. Confirm team and branch records are retained and readable only through the team permission.
select to_regclass('public.crystal_branches') as branches_table,
       to_regclass('public.crystal_team_members') as team_members_table;

-- 21. Confirm secure withdrawal submission and balance-summary functions exist.
select p.proname,pg_get_function_identity_arguments(p.oid) as arguments,p.proacl
from pg_proc p join pg_namespace n on n.oid=p.pronamespace
where n.nspname='public' and p.proname in ('investor_submit_withdrawal','investor_get_account_balances','investor_get_daily_income_summary')
order by p.proname;

-- 22. Confirm verified interest earnings and referral commission records are idempotent and traceable.
select earning_type,status,count(*) as rows,coalesce(sum(amount),0) as total_amount
from public.investment_earnings group by earning_type,status order by earning_type,status;
select status,count(*) as rows,coalesce(sum(commission_amount),0) as total_commission
from public.referral_commissions group by status order by status;

-- 23. Confirm deposit and withdrawal client-request idempotency indexes and the secure deposit RPC.
select tablename,indexname,indexdef
from pg_indexes
where schemaname='public' and tablename in ('deposit_requests','withdrawal_requests')
  and indexname in ('deposit_requests_investor_client_request_uidx','withdrawal_requests_investor_client_request_uidx')
order by tablename,indexname;
select p.proname,pg_get_function_identity_arguments(p.oid) as arguments,p.proacl
from pg_proc p join pg_namespace n on n.oid=p.pronamespace
where n.nspname='public' and p.proname in ('investor_submit_deposit','investor_submit_withdrawal')
order by p.proname,arguments;
