-- CRYSTAL INVESTMENTS — live security baseline and transaction-processing controls
-- Incremental migration for the existing live database. It does NOT reset or delete financial rows.
-- Apply only after reviewing the accompanying LIVE-DATABASE-DEPLOYMENT.md and taking a DB backup.
-- Important: financial approvals, allocations, accruals and withdrawals remain fail-closed until
-- the separately documented ledger reconciliation and integrated-financial-controls deployment.

begin;

-- 0. Fail early if this is not the expected live schema. No destructive operations are used.
do $$
begin
  if to_regclass('public.crystal_admin_memberships') is null
     or to_regclass('public.crystal_admin_audit_log') is null
     or to_regclass('public.deposit_requests') is null
     or to_regclass('public.withdrawal_requests') is null
     or to_regclass('public.investment_allocations') is null
     or to_regclass('public.investment_distributions') is null
     or to_regclass('public.investment_earnings') is null
     or to_regclass('public.referral_commissions') is null
     or to_regclass('public.referral_relationships') is null
     or to_regclass('public.investor_ledger_entries') is null then
    raise exception 'CRYSTAL live schema prerequisites are missing; migration stopped without changes';
  end if;
  if to_regprocedure('public.crystal_admin_has_permission(text)') is null then
    raise exception 'crystal_admin_has_permission(text) is missing; migration stopped';
  end if;
  if not exists(select 1 from information_schema.columns where table_schema='public' and table_name='investment_allocations' and column_name='project_name') then
    raise exception 'Expected investment_allocations.project_name is missing; migration stopped';
  end if;
  if not exists(select 1 from information_schema.columns where table_schema='public' and table_name='investment_distributions' and column_name='distribution_date')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='investment_distributions' and column_name='approved_by')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='investment_distributions' and column_name='paid_at')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='investor_ledger_entries' and column_name='source_id')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='investor_profiles' and column_name='referred_by')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='investment_allocations' and column_name='activated_at')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='investment_allocations' and column_name='annual_rate')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='investment_allocations' and column_name='day_count_basis')
     or to_regclass('public.investment_daily_accruals') is null
     or to_regclass('public.investment_opportunities') is null
     or to_regclass('public.investor_profiles') is null
     or to_regclass('public.investor_documents') is null
     or to_regclass('public.investor_ledger_entries') is null
     or to_regclass('public.investment_distributions') is null
     or to_regclass('public.referral_commissions') is null
     or to_regclass('public.referral_relationships') is null
     or to_regclass('public.withdrawal_requests') is null
     or to_regclass('public.crystal_site_configuration') is null
     or to_regclass('public.crystal_admin_conversations') is null
     or to_regclass('public.crystal_support_messages') is null
     or to_regclass('public.crystal_admin_audit_log') is null
     or to_regclass('public.crystal_admin_memberships') is null
     or to_regclass('public.crystal_interest_rate_history') is null
     or to_regclass('storage.buckets') is null
     or to_regclass('storage.objects') is null
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='investor_profiles' and column_name='preferred_currency')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='investor_profiles' and column_name='phone')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='investor_profiles' and column_name='country')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='deposit_requests' and column_name='payment_method')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='deposit_requests' and column_name='payment_reference')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='deposit_requests' and column_name='sender_name')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='investment_daily_accruals' and column_name='accrual_date')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='investment_daily_accruals' and column_name='principal_basis')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='investment_earnings' and column_name='earning_type')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='investor_documents' and column_name='storage_path')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='investor_documents' and column_name='reviewed_by')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='investor_documents' and column_name='reviewed_at')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='crystal_admin_conversations' and column_name='sender_id')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='crystal_admin_conversations' and column_name='sender_email')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='crystal_admin_conversations' and column_name='message')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='crystal_site_configuration' and column_name='config_value')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='crystal_support_messages' and column_name='status')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='crystal_support_messages' and column_name='resolved_at')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='crystal_admin_audit_log' and column_name='details')
     or not exists(select 1 from information_schema.columns where table_schema='public' and table_name='referral_relationships' and column_name='referral_code') then
    raise exception 'Required financial columns are missing; migration stopped';
  end if;
end $$;

-- 1. Keep old policy/function names working, but make them read the authoritative membership table.
create or replace function public.crystal_is_admin()
returns boolean language sql stable security definer set search_path=''
as $$
  select exists (
    select 1 from public.crystal_admin_memberships m
    where m.user_id=(select auth.uid()) and m.is_active=true
  );
$$;
create or replace function public.crystal_is_supa_admin()
returns boolean language sql stable security definer set search_path=''
as $$
  select exists (
    select 1 from public.crystal_admin_memberships m
    where m.user_id=(select auth.uid()) and m.role='Supa Admin' and m.is_active=true
  );
$$;
revoke all on function public.crystal_is_admin() from public, anon;
revoke all on function public.crystal_is_supa_admin() from public, anon;
grant execute on function public.crystal_is_admin() to authenticated;
grant execute on function public.crystal_is_supa_admin() to authenticated;

-- 2. Remove broad/legacy policies that bypass module permissions or allow direct financial mutation.
drop policy if exists "Admins read all deposit requests" on public.deposit_requests;
drop policy if exists "Admins with deposit permission read deposit requests" on public.deposit_requests;
drop policy if exists "Admins read deposit requests" on public.deposit_requests;
drop policy if exists "Admins review deposit requests" on public.deposit_requests;
drop policy if exists "Admins read all withdrawal requests" on public.withdrawal_requests;
drop policy if exists "Admins with withdrawal permission read withdrawal requests" on public.withdrawal_requests;
drop policy if exists "Admins read withdrawal requests" on public.withdrawal_requests;
drop policy if exists "Admins review withdrawal requests" on public.withdrawal_requests;
drop policy if exists "Admins manage allocations" on public.investment_allocations;
drop policy if exists "Admins with portfolio permission read allocations" on public.investment_allocations;
drop policy if exists "Admins read investor allocations" on public.investment_allocations;
drop policy if exists "Admins insert ledger entries" on public.investor_ledger_entries;
drop policy if exists "Admins read all ledger entries" on public.investor_ledger_entries;
drop policy if exists "Admins with reports permission read ledger entries" on public.investor_ledger_entries;
drop policy if exists "Admins manage distributions" on public.investment_distributions;
drop policy if exists "Admins read distributions" on public.investment_distributions;
drop policy if exists "Admins with distributions permission read distributions" on public.investment_distributions;

create policy "Admins with deposit permission read deposit requests"
  on public.deposit_requests for select to authenticated
  using (public.crystal_admin_has_permission('deposit_approvals'));
create policy "Admins with withdrawal permission read withdrawal requests"
  on public.withdrawal_requests for select to authenticated
  using (public.crystal_admin_has_permission('withdrawal_approvals'));
create policy "Admins with portfolio permission read allocations"
  on public.investment_allocations for select to authenticated
  using (public.crystal_admin_has_permission('portfolio'));
create policy "Admins with reports permission read ledger entries"
  on public.investor_ledger_entries for select to authenticated
  using (public.crystal_admin_has_permission('reports'));
create policy "Admins with distributions permission read distributions"
  on public.investment_distributions for select to authenticated
  using (public.crystal_admin_has_permission('distributions'));

-- Investor-owned SELECT policies are intentionally preserved. No authenticated direct financial writes.
revoke insert, update, delete, truncate, references, trigger on public.deposit_requests from anon, authenticated;
revoke insert, update, delete, truncate, references, trigger on public.withdrawal_requests from anon, authenticated;
revoke insert, update, delete, truncate, references, trigger on public.investment_allocations from anon, authenticated;
revoke insert, update, delete, truncate, references, trigger on public.investment_distributions from anon, authenticated;
revoke insert, update, delete, truncate, references, trigger on public.investment_earnings from anon, authenticated;
revoke insert, update, delete, truncate, references, trigger on public.referral_commissions from anon, authenticated;
revoke insert, update, delete, truncate, references, trigger on public.investor_ledger_entries from anon, authenticated;
grant select on public.deposit_requests, public.withdrawal_requests, public.investment_allocations,
  public.investment_distributions, public.investment_earnings, public.referral_commissions,
  public.investor_ledger_entries to authenticated;

-- 3. Enforce KES for new financial rows and currency changes without rewriting historical rows.
create or replace function public.crystal_enforce_new_kes_transaction()
returns trigger language plpgsql set search_path=''
as $$
begin
  if tg_op='INSERT' then
    if new.currency is distinct from 'KES' then
      -- A foreign-currency ledger posting is permitted only to settle or reverse
      -- an already-existing matching historical source record.
      if tg_table_name='investor_ledger_entries' then
        if new.source_id is not null then
        if new.source_type='Deposit' and exists(select 1 from public.deposit_requests d where d.id=new.source_id and d.investor_id=new.investor_id and d.currency=new.currency) then return new; end if;
        if new.source_type='Withdrawal' and exists(select 1 from public.withdrawal_requests w where w.id=new.source_id and w.investor_id=new.investor_id and w.currency=new.currency) then return new; end if;
        if new.source_type='Allocation' and exists(select 1 from public.investment_allocations a where a.id=new.source_id and a.investor_id=new.investor_id and a.currency=new.currency) then return new; end if;
        if new.source_type='Distribution' and exists(select 1 from public.investment_distributions x where x.id=new.source_id and x.investor_id=new.investor_id and x.currency=new.currency) then return new; end if;
        if new.source_type in ('Reversal','Adjustment') and exists(select 1 from public.investor_ledger_entries l where l.investor_id=new.investor_id and l.currency=new.currency and (l.id=new.source_id or l.source_id=new.source_id)) then return new; end if;
        end if;
      end if;
      raise exception 'New CRYSTAL INVESTMENTS transactions must use KES; legacy-currency ledger postings require an existing matching source record';
    end if;
  elsif tg_op='UPDATE' then
    if new.currency is distinct from old.currency and new.currency is distinct from 'KES' then
      raise exception 'Transaction currency cannot be changed to a non-KES currency';
    end if;
  end if;
  return new;
end;
$$;

-- Trigger only on INSERT or explicit currency edits. Ordinary status updates to legacy USD/GBP rows remain possible.
do $$
declare t text;
begin
  foreach t in array array[
    'deposit_requests','withdrawal_requests','investment_allocations','investment_distributions',
    'investment_earnings','referral_commissions','investor_ledger_entries','investment_daily_accruals','investment_opportunities'
  ] loop
    execute format('drop trigger if exists %I on public.%I','crystal_kes_only_'||t||'_insert',t);
    execute format('drop trigger if exists %I on public.%I','crystal_kes_only_'||t||'_update',t);
    execute format('create trigger %I before insert on public.%I for each row execute function public.crystal_enforce_new_kes_transaction()','crystal_kes_only_'||t||'_insert',t);
    execute format('create trigger %I before update of currency on public.%I for each row execute function public.crystal_enforce_new_kes_transaction()','crystal_kes_only_'||t||'_update',t);
  end loop;
end $$;

-- Complete the additive schema fields expected by the active investor/admin modules.
alter table public.investment_allocations
  add column if not exists opportunity_id uuid references public.investment_opportunities(id) on delete restrict,
  add column if not exists source_deposit_id uuid references public.deposit_requests(id) on delete restrict;
create unique index if not exists investment_allocations_deposit_opportunity_uidx
  on public.investment_allocations(source_deposit_id,opportunity_id)
  where source_deposit_id is not null and opportunity_id is not null;

alter table public.deposit_requests
  add column if not exists client_request_id uuid,
  add column if not exists allocation_processed_at timestamptz,
  add column if not exists verification_mode text not null default 'manual',
  add column if not exists verification_reference text;
create unique index if not exists deposit_requests_investor_client_request_uidx
  on public.deposit_requests(investor_id,client_request_id) where client_request_id is not null;

alter table public.withdrawal_requests
  add column if not exists client_request_id uuid,
  add column if not exists principal_reduction numeric(20,6) not null default 0,
  add column if not exists earnings_redeemed numeric(20,6) not null default 0,
  add column if not exists posted_at timestamptz;
create unique index if not exists withdrawal_requests_investor_client_request_uidx
  on public.withdrawal_requests(investor_id,client_request_id) where client_request_id is not null;
alter table public.referral_commissions
  add column if not exists payment_reference text,
  add column if not exists payment_confirmation_note text;
alter table public.referral_commissions enable row level security;
revoke all on public.referral_commissions from anon,authenticated;
grant select on public.referral_commissions to authenticated;
alter table public.crystal_admin_memberships
  add column if not exists display_name text not null default '';
alter table public.crystal_support_messages
  add column if not exists archived_at timestamptz,
  add column if not exists archived_by uuid references auth.users(id) on delete set null;

-- Investor preference is KES-only; financial history is not converted or deleted.
create or replace function public.crystal_enforce_kes_preference()
returns trigger language plpgsql set search_path=''
as $$ begin
  if new.preferred_currency is distinct from 'KES' then
    raise exception 'CRYSTAL INVESTMENTS account currency is KES';
  end if;
  return new;
end $$;
drop trigger if exists crystal_profile_kes_preference_insert on public.investor_profiles;
drop trigger if exists crystal_profile_kes_preference_update on public.investor_profiles;
create trigger crystal_profile_kes_preference_insert before insert
  on public.investor_profiles for each row execute function public.crystal_enforce_kes_preference();
create trigger crystal_profile_kes_preference_update before update of preferred_currency
  on public.investor_profiles for each row execute function public.crystal_enforce_kes_preference();
alter table public.investor_profiles alter column preferred_currency set default 'KES';
update public.investor_profiles set preferred_currency='KES' where preferred_currency is distinct from 'KES';

-- Investment opportunity metadata is also KES-only; it is not a financial ledger table.
alter table public.investment_opportunities
  add column if not exists supported_currencies text[] not null default array['KES']::text[];
update public.investment_opportunities
  set currency='KES',supported_currencies=array['KES']::text[]
  where currency is distinct from 'KES' or supported_currencies is distinct from array['KES']::text[];
create or replace function public.crystal_enforce_kes_opportunity()
returns trigger language plpgsql set search_path=''
as $$ begin
  new.currency:='KES';
  new.supported_currencies:=array['KES']::text[];
  return new;
end $$;
drop trigger if exists crystal_opportunity_kes_insert on public.investment_opportunities;
drop trigger if exists crystal_opportunity_kes_update on public.investment_opportunities;
create trigger crystal_opportunity_kes_insert before insert on public.investment_opportunities
  for each row execute function public.crystal_enforce_kes_opportunity();
create trigger crystal_opportunity_kes_update before update of currency,supported_currencies on public.investment_opportunities
  for each row execute function public.crystal_enforce_kes_opportunity();

-- Exactly the eight agreed divisions. They start as Draft; no opportunity is activated by this migration.
do $$ begin
  if exists(select 1 from public.investment_opportunities group by division having count(*)>1) then
    raise exception 'Duplicate investment division rows exist; resolve duplicates before seeding canonical divisions';
  end if;
end $$;
create unique index if not exists investment_opportunities_division_uidx
  on public.investment_opportunities(division);
insert into public.investment_opportunities
  (title,division,summary,description,currency,status,terms_version,risk_disclosure,supported_currencies)
values
 ('Energy & Petroleum','Energy & Petroleum','Investment activity across energy and petroleum value chains.','Opportunities may include energy production, storage, distribution and related infrastructure. Participation is subject to approved project terms and risk disclosures.','KES','Draft','v1','REVIEW_REQUIRED: Energy prices, regulation, project execution, environmental and counterparty risks. Supa Admin must approve the transaction-specific disclosure before activation.',array['KES']::text[]),
 ('Agriculture & Agribusiness','Agriculture & Agribusiness','Agricultural production, processing and related value chains.','Opportunities may include farming, processing, storage, inputs and agribusiness infrastructure. Participation is subject to approved project terms and risk disclosures.','KES','Draft','v1','REVIEW_REQUIRED: Weather, biological, commodity-price, logistics and operational risks. Supa Admin must approve the transaction-specific disclosure before activation.',array['KES']::text[]),
 ('Real Estate & Infrastructure','Real Estate & Infrastructure','Property and essential infrastructure opportunities.','Opportunities may include development, property operations and infrastructure assets. Participation is subject to approved project terms and risk disclosures.','KES','Draft','v1','REVIEW_REQUIRED: Construction, valuation, liquidity, occupancy, financing and regulatory risks. Supa Admin must approve the transaction-specific disclosure before activation.',array['KES']::text[]),
 ('Mining & Minerals','Mining & Minerals','Mineral resources, extraction and related value chains.','Opportunities may include exploration, extraction, processing and mineral logistics. Participation is subject to approved project terms and risk disclosures.','KES','Draft','v1','REVIEW_REQUIRED: Geological, commodity-price, licensing, environmental and operational risks. Supa Admin must approve the transaction-specific disclosure before activation.',array['KES']::text[]),
 ('Shipping & Logistics','Shipping & Logistics','Trade, shipping, freight and logistics infrastructure.','Opportunities may include freight, shipping services, warehousing and logistics infrastructure. Participation is subject to approved project terms and risk disclosures.','KES','Draft','v1','REVIEW_REQUIRED: Fuel, freight-rate, counterparty, geopolitical and operational risks. Supa Admin must approve the transaction-specific disclosure before activation.',array['KES']::text[]),
 ('Technology & Innovation','Technology & Innovation','Technology, digital infrastructure and innovation opportunities.','Opportunities may include software, AI infrastructure, data centres, cloud, storage and related technology assets. Participation is subject to approved project terms and risk disclosures.','KES','Draft','v1','REVIEW_REQUIRED: Technology obsolescence, cybersecurity, execution, concentration and valuation risks. Supa Admin must approve the transaction-specific disclosure before activation.',array['KES']::text[]),
 ('Global Markets & Securities','Global Markets & Securities','Eligible global listed and private-market securities opportunities.','Opportunities may include securities and other eligible global market exposures, subject to legal availability and approved project terms. Participation is subject to approved project terms and risk disclosures.','KES','Draft','v1','REVIEW_REQUIRED: Market, currency, custody, liquidity, issuer and cross-border regulatory risks. Supa Admin must approve the transaction-specific disclosure before activation.',array['KES']::text[]),
 ('General Investments & Acquisitions','General Investments & Acquisitions','Other eligible investments, acquisitions and strategic opportunities.','Opportunities may include acquisitions and other approved investment transactions. Participation is subject to approved project terms and risk disclosures.','KES','Draft','v1','REVIEW_REQUIRED: Due diligence, valuation, integration, liquidity and counterparty risks. Supa Admin must approve the transaction-specific disclosure before activation.',array['KES']::text[])
on conflict(division) do nothing;

create or replace function public.crystal_get_public_investment_divisions()
returns table(id uuid,title text,division text,summary text)
language sql stable security definer set search_path=''
as $$
  select o.id,o.title,o.division,o.summary
  from public.investment_opportunities o
  order by case o.division
    when 'Energy & Petroleum' then 1 when 'Agriculture & Agribusiness' then 2
    when 'Real Estate & Infrastructure' then 3 when 'Mining & Minerals' then 4
    when 'Shipping & Logistics' then 5 when 'Technology & Innovation' then 6
    when 'Global Markets & Securities' then 7 when 'General Investments & Acquisitions' then 8 else 99 end;
$$;
revoke all on function public.crystal_get_public_investment_divisions() from public;
grant execute on function public.crystal_get_public_investment_divisions() to anon,authenticated;

-- Opportunity records are read through RLS; status changes use the audited RPC only.
drop policy if exists "Admins manage opportunities" on public.investment_opportunities;
drop policy if exists "Admins read opportunities" on public.investment_opportunities;
drop policy if exists "Active opportunities visible to authenticated investors" on public.investment_opportunities;
drop policy if exists "Investors read active opportunities" on public.investment_opportunities;
drop policy if exists "Admins with opportunities permission read opportunities" on public.investment_opportunities;
create policy "Investors read active opportunities" on public.investment_opportunities
  for select to authenticated using(status='Active');
create policy "Admins with opportunities permission read opportunities" on public.investment_opportunities
  for select to authenticated using(public.crystal_admin_has_permission('opportunities'));
revoke insert,update,delete,truncate on public.investment_opportunities from anon,authenticated;
grant select on public.investment_opportunities to authenticated;

create or replace function public.admin_update_investment_opportunity_terms(
  p_opportunity_id uuid,p_title text,p_summary text,p_description text,p_terms_version text,p_risk_disclosure text,p_minimum_contribution numeric
)
returns void language plpgsql security definer set search_path=''
as $$
begin
  if not public.crystal_admin_has_permission('opportunities') then raise exception 'Opportunity management permission required'; end if;
  perform public.crystal_require_admin_mfa();
  if length(trim(coalesce(p_title,'')))<3 or length(trim(coalesce(p_summary,'')))<10
    or length(trim(coalesce(p_description,'')))<20 or length(trim(coalesce(p_terms_version,'')))<1
    or length(trim(coalesce(p_risk_disclosure,'')))<30 then
    raise exception 'Complete the title, summary, description, terms version and transaction-specific risk disclosure';
  end if;
  if p_minimum_contribution is not null and p_minimum_contribution<0 then raise exception 'Minimum contribution cannot be negative'; end if;
  update public.investment_opportunities set title=left(trim(p_title),180),summary=left(trim(p_summary),500),
    description=p_description,terms_version=left(trim(p_terms_version),80),risk_disclosure=p_risk_disclosure,
    minimum_contribution=p_minimum_contribution,currency='KES',supported_currencies=array['KES']::text[],updated_at=now()
    where id=p_opportunity_id;
  if not found then raise exception 'Investment division not found'; end if;
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values((select auth.uid()),'investment_opportunity_terms_updated','investment_opportunity',p_opportunity_id::text,
    jsonb_build_object('terms_version',p_terms_version,'minimum_contribution',p_minimum_contribution));
end;
$$;
revoke all on function public.admin_update_investment_opportunity_terms(uuid,text,text,text,text,text,numeric) from public,anon;
grant execute on function public.admin_update_investment_opportunity_terms(uuid,text,text,text,text,text,numeric) to authenticated;

create or replace function public.admin_update_opportunity_status(p_opportunity_id uuid,p_status text)
returns void language plpgsql security definer set search_path=''
as $$
declare v_division text; v_terms text; v_risk text;
begin
  if not public.crystal_admin_has_permission('opportunities') then raise exception 'Opportunity management permission required'; end if;
  perform public.crystal_require_admin_mfa();
  if p_status is null or p_status not in ('Draft','Under Review','Active','Paused','Closed','Archived') then raise exception 'Invalid opportunity status'; end if;
  select division,terms_version,risk_disclosure into v_division,v_terms,v_risk
    from public.investment_opportunities where id=p_opportunity_id for update;
  if not found then raise exception 'Opportunity not found'; end if;
  if p_status='Active' and (coalesce(trim(v_terms),'')='' or coalesce(v_risk,'')='' or v_risk like 'REVIEW_REQUIRED:%') then
    raise exception 'Complete and approve the opportunity terms and transaction-specific risk disclosure before activation';
  end if;
  update public.investment_opportunities set status=p_status,updated_at=now() where id=p_opportunity_id;
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values((select auth.uid()),'investment_division_status_changed','investment_opportunity',p_opportunity_id::text,
    jsonb_build_object('division',v_division,'status',p_status));
end;
$$;
revoke all on function public.admin_update_opportunity_status(uuid,text) from public,anon;
grant execute on function public.admin_update_opportunity_status(uuid,text) to authenticated;


create or replace function public.crystal_normalize_kenyan_profile()
returns trigger language plpgsql set search_path=''
as $$
declare v_phone text;
begin
  new.country:=coalesce(nullif(trim(new.country),''),'Kenya');
  if tg_op='UPDATE' then
    if new.phone is not distinct from old.phone then return new; end if;
  end if;
  v_phone:=regexp_replace(coalesce(new.phone,''),'[[:space:]-]','','g');
  if v_phone !~ '^(\+254|0)(7|1)[0-9]{8}$' then
    raise exception 'Enter a valid Kenyan phone number beginning +254, 07 or 01';
  end if;
  new.phone:=v_phone;
  return new;
end;
$$;
alter table public.investor_profiles alter column country set default 'Kenya';
drop trigger if exists crystal_normalize_kenyan_profile_insert on public.investor_profiles;
drop trigger if exists crystal_normalize_kenyan_profile_update on public.investor_profiles;
create trigger crystal_normalize_kenyan_profile_insert before insert
  on public.investor_profiles for each row execute function public.crystal_normalize_kenyan_profile();
create trigger crystal_normalize_kenyan_profile_update before update of phone,country
  on public.investor_profiles for each row execute function public.crystal_normalize_kenyan_profile();

-- Revoke the legacy deposit RPC overloads; the idempotent six-argument RPC below is the only authenticated submit path.
do $$ begin
  if to_regprocedure('public.investor_submit_deposit(numeric,text,text,text)') is not null then
    execute 'revoke all on function public.investor_submit_deposit(numeric,text,text,text) from public, anon, authenticated';
  end if;
  if to_regprocedure('public.investor_submit_deposit(numeric,text,text,text,text)') is not null then
    execute 'revoke all on function public.investor_submit_deposit(numeric,text,text,text,text) from public, anon, authenticated';
  end if;
end $$;

-- Deposit requests are idempotent. Provider callbacks never credit the ledger.
create or replace function public.investor_submit_deposit(
  p_amount numeric,p_currency text,p_method text,p_reference text,p_sender_name text,p_client_request_id uuid
)
returns uuid language plpgsql security definer set search_path=''
as $$
declare v_user uuid:=(select auth.uid()); v_id uuid; v_existing_amount numeric; v_existing_currency text; v_existing_method text; v_existing_reference text; v_existing_sender text; v_sender text;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if p_client_request_id is null then raise exception 'A request id is required'; end if;
  if p_amount is null or p_amount<=0 or p_amount<>round(p_amount,2) or p_currency is distinct from 'KES' then raise exception 'Enter a positive KES deposit amount with no more than two decimal places'; end if;
  if p_method is null or p_method not in ('M-Pesa prompt request','M-Pesa manual reference','Bank transfer') then raise exception 'Unsupported deposit method'; end if;
  v_sender:=left(trim(coalesce(p_sender_name,'')),160);
  if length(v_sender)<2 then raise exception 'Sender name or M-Pesa phone number is required'; end if;
  if p_method in ('M-Pesa prompt request','M-Pesa manual reference') then
    v_sender:=regexp_replace(v_sender,'[[:space:]-]','','g');
    if v_sender !~ '^(\+254|0)(7|1)[0-9]{8}$' then raise exception 'Enter a valid Kenyan M-Pesa number beginning +254, 07 or 01'; end if;
  end if;
  if p_method='M-Pesa manual reference' and length(trim(coalesce(p_reference,'')))<6 then raise exception 'Enter the M-Pesa transaction reference'; end if;
  if p_method='Bank transfer' and length(trim(coalesce(p_reference,'')))<4 then raise exception 'Enter the bank transaction reference'; end if;
  perform pg_advisory_xact_lock(hashtextextended(v_user::text||':KES:deposit:'||p_client_request_id::text,0));
  select d.id,d.amount,d.currency,d.payment_method,d.payment_reference,d.sender_name
    into v_id,v_existing_amount,v_existing_currency,v_existing_method,v_existing_reference,v_existing_sender
    from public.deposit_requests d where d.investor_id=v_user and d.client_request_id=p_client_request_id;
  if v_id is not null then
    if v_existing_amount<>p_amount or v_existing_currency<>'KES' or v_existing_method<>p_method
      or coalesce(v_existing_reference,'')<>left(trim(coalesce(p_reference,'')),180) or coalesce(v_existing_sender,'')<>v_sender then
      raise exception 'This request id was already used with different deposit details';
    end if;
    return v_id;
  end if;
  insert into public.deposit_requests(investor_id,amount,currency,payment_method,payment_reference,sender_name,client_request_id,verification_mode)
  values(v_user,p_amount,'KES',p_method,nullif(left(trim(coalesce(p_reference,'')),180),''),v_sender,p_client_request_id,'manual')
  returning id into v_id;
  return v_id;
end;
$$;
revoke all on function public.investor_submit_deposit(numeric,text,text,text,text,uuid) from public,anon;
grant execute on function public.investor_submit_deposit(numeric,text,text,text,text,uuid) to authenticated;

-- Private investor KYC uploads and audited review workflow.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('investor-documents','investor-documents',false,10485760,array['application/pdf','image/jpeg','image/png'])
on conflict(id) do update set public=false,file_size_limit=10485760,allowed_mime_types=array['application/pdf','image/jpeg','image/png'];

alter table public.investor_documents enable row level security;
alter table storage.objects enable row level security;
drop policy if exists "Investors read own documents" on public.investor_documents;
drop policy if exists "Investors submit own documents" on public.investor_documents;
drop policy if exists "Admins read investor documents" on public.investor_documents;
drop policy if exists "Admins review documents" on public.investor_documents;
drop policy if exists "Admins with KYC permission read investor documents" on public.investor_documents;
create policy "Investors read own documents" on public.investor_documents
  for select to authenticated using(investor_id=(select auth.uid()));
create policy "Investors submit own documents" on public.investor_documents
  for insert to authenticated with check(
    investor_id=(select auth.uid()) and status='Submitted'
    and reviewed_by is null and reviewed_at is null
    and document_type in ('National ID','Passport','Proof of Address','Other')
    and split_part(storage_path,'/',1)=(select auth.uid())::text
    and exists(select 1 from storage.objects so where so.bucket_id='investor-documents' and so.name=storage_path)
  );
create policy "Admins with KYC permission read investor documents" on public.investor_documents
  for select to authenticated using(public.crystal_admin_has_permission('kyc'));
revoke all on public.investor_documents from anon,authenticated;
grant select,insert on public.investor_documents to authenticated;

-- Storage objects are private; investors can read their own uploads, KYC admins can review them.
drop policy if exists "Investor document owner upload" on storage.objects;
drop policy if exists "Investor document owner read" on storage.objects;
drop policy if exists "KYC admins read investor documents" on storage.objects;
drop policy if exists "Investor can remove unlinked KYC upload" on storage.objects;
create policy "Investor document owner upload" on storage.objects
  for insert to authenticated with check(
    bucket_id='investor-documents' and (storage.foldername(name))[1]=(select auth.uid())::text
  );
create policy "Investor document owner read" on storage.objects
  for select to authenticated using(
    bucket_id='investor-documents' and (storage.foldername(name))[1]=(select auth.uid())::text
  );
create policy "KYC admins read investor documents" on storage.objects
  for select to authenticated using(
    bucket_id='investor-documents' and public.crystal_admin_has_permission('kyc')
  );
create policy "Investor can remove unlinked KYC upload" on storage.objects
  for delete to authenticated using(
    bucket_id='investor-documents' and (storage.foldername(name))[1]=(select auth.uid())::text
    and not exists(select 1 from public.investor_documents d where d.storage_path=storage.objects.name)
  );

create or replace function public.admin_list_kyc_investor_names()
returns table(id uuid,full_name text)
language plpgsql stable security definer set search_path=''
as $$ begin
  if not public.crystal_admin_has_permission('kyc') then raise exception 'KYC permission required'; end if;
  return query select p.id,coalesce(p.full_name,'Investor') from public.investor_profiles p;
end $$;
revoke all on function public.admin_list_kyc_investor_names() from public,anon;
grant execute on function public.admin_list_kyc_investor_names() to authenticated;

create or replace function public.admin_review_investor_document(p_document_id uuid,p_status text)
returns void language plpgsql security definer set search_path=''
as $$ begin
  if not public.crystal_admin_has_permission('kyc') then raise exception 'KYC permission required'; end if;
  perform public.crystal_require_admin_mfa();
  if p_status is null or p_status not in ('Under Review','Accepted','Rejected','Expired') then raise exception 'Invalid document status'; end if;
  update public.investor_documents set status=p_status,reviewed_by=(select auth.uid()),reviewed_at=now()
    where id=p_document_id and status in ('Submitted','Under Review');
  if not found then raise exception 'Pending investor document not found'; end if;
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values((select auth.uid()),'investor_document_reviewed','investor_document',p_document_id::text,jsonb_build_object('status',p_status));
end;
$$;
revoke all on function public.admin_review_investor_document(uuid,text) from public,anon;
grant execute on function public.admin_review_investor_document(uuid,text) to authenticated;

-- Branch records are non-financial company-directory data; direct writes remain RPC-only.
create table if not exists public.crystal_branches(
  id uuid primary key default gen_random_uuid(),
  name text not null,
  location text not null,
  country text not null default 'Kenya',
  contact_email text not null default '',
  contact_phone text not null default '',
  status text not null default 'Active' check(status in ('Active','Inactive')),
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.crystal_branches enable row level security;
drop policy if exists "Admins read branches" on public.crystal_branches;
create policy "Admins read branches" on public.crystal_branches
  for select to authenticated using(public.crystal_admin_has_permission('team'));
revoke all on public.crystal_branches from anon,authenticated;
grant select on public.crystal_branches to authenticated;

create or replace function public.admin_save_branch(p_id uuid,p_name text,p_location text,p_country text,p_email text,p_phone text,p_status text)
returns uuid language plpgsql security definer set search_path=''
as $$ declare v_id uuid;
begin
  if not public.crystal_admin_has_permission('team') then raise exception 'Team management permission required'; end if;
  perform public.crystal_require_admin_mfa();
  if length(trim(coalesce(p_name,'')))<2 or length(trim(coalesce(p_location,'')))<2
    or length(trim(coalesce(p_country,'')))<2 or p_status is null or p_status not in ('Active','Inactive') then
    raise exception 'Invalid branch details';
  end if;
  if p_id is null then
    insert into public.crystal_branches(name,location,country,contact_email,contact_phone,status,created_by)
    values(left(trim(p_name),160),left(trim(p_location),160),left(trim(p_country),100),left(trim(coalesce(p_email,'')),254),left(trim(coalesce(p_phone,'')),60),p_status,(select auth.uid())) returning id into v_id;
  else
    update public.crystal_branches set name=left(trim(p_name),160),location=left(trim(p_location),160),country=left(trim(p_country),100),
      contact_email=left(trim(coalesce(p_email,'')),254),contact_phone=left(trim(coalesce(p_phone,'')),60),status=p_status,updated_at=now()
      where id=p_id returning id into v_id;
    if v_id is null then raise exception 'Branch not found'; end if;
  end if;
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values((select auth.uid()),'branch_saved','branch',v_id::text,jsonb_build_object('name',p_name,'status',p_status));
  return v_id;
end;
$$;
revoke all on function public.admin_save_branch(uuid,text,text,text,text,text,text) from public,anon;
grant execute on function public.admin_save_branch(uuid,text,text,text,text,text,text) to authenticated;

create or replace function public.admin_deactivate_branch(p_id uuid)
returns void language plpgsql security definer set search_path=''
as $$ begin
  if not public.crystal_admin_has_permission('team') then raise exception 'Team management permission required'; end if;
  perform public.crystal_require_admin_mfa();
  update public.crystal_branches set status='Inactive',updated_at=now() where id=p_id and status='Active';
  if not found then raise exception 'Active branch not found'; end if;
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id)
  values((select auth.uid()),'branch_deactivated','branch',p_id::text);
end;
$$;
revoke all on function public.admin_deactivate_branch(uuid) from public,anon;
grant execute on function public.admin_deactivate_branch(uuid) to authenticated;

-- Staff directory records are non-financial and are deactivated, not hard-deleted.
create table if not exists public.crystal_team_members(
  id uuid primary key default gen_random_uuid(),
  full_name text not null,
  role_title text not null,
  email text not null default '',
  phone text not null default '',
  branch_id uuid references public.crystal_branches(id) on delete set null,
  status text not null default 'Active' check(status in ('Active','Inactive')),
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.crystal_team_members enable row level security;
drop policy if exists "Admins read team members" on public.crystal_team_members;
create policy "Admins read team members" on public.crystal_team_members
  for select to authenticated using(public.crystal_admin_has_permission('team'));
revoke all on public.crystal_team_members from anon,authenticated;
grant select on public.crystal_team_members to authenticated;

create or replace function public.admin_save_team_member(p_id uuid,p_full_name text,p_role_title text,p_email text,p_phone text,p_branch_id uuid,p_status text)
returns uuid language plpgsql security definer set search_path=''
as $$ declare v_id uuid;
begin
  if not public.crystal_admin_has_permission('team') then raise exception 'Team management permission required'; end if;
  perform public.crystal_require_admin_mfa();
  if length(trim(coalesce(p_full_name,'')))<2 or length(trim(coalesce(p_role_title,'')))<2
    or p_status is null or p_status not in ('Active','Inactive') then raise exception 'Invalid team member details'; end if;
  if p_branch_id is not null and not exists(select 1 from public.crystal_branches b where b.id=p_branch_id and b.status='Active') then
    raise exception 'Select an active branch or leave the branch unassigned';
  end if;
  if p_id is null then
    insert into public.crystal_team_members(full_name,role_title,email,phone,branch_id,status,created_by)
    values(left(trim(p_full_name),160),left(trim(p_role_title),120),left(trim(coalesce(p_email,'')),254),left(trim(coalesce(p_phone,'')),60),p_branch_id,p_status,(select auth.uid()))
    returning id into v_id;
  else
    update public.crystal_team_members set full_name=left(trim(p_full_name),160),role_title=left(trim(p_role_title),120),
      email=left(trim(coalesce(p_email,'')),254),phone=left(trim(coalesce(p_phone,'')),60),branch_id=p_branch_id,status=p_status,updated_at=now()
      where id=p_id returning id into v_id;
    if v_id is null then raise exception 'Team member not found'; end if;
  end if;
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values((select auth.uid()),'team_member_saved','team_member',v_id::text,jsonb_build_object('role_title',p_role_title,'status',p_status));
  return v_id;
end;
$$;
revoke all on function public.admin_save_team_member(uuid,text,text,text,text,uuid,text) from public,anon;
grant execute on function public.admin_save_team_member(uuid,text,text,text,text,uuid,text) to authenticated;

create or replace function public.admin_deactivate_team_member(p_id uuid)
returns void language plpgsql security definer set search_path=''
as $$ begin
  if not public.crystal_admin_has_permission('team') then raise exception 'Team management permission required'; end if;
  perform public.crystal_require_admin_mfa();
  update public.crystal_team_members set status='Inactive',updated_at=now() where id=p_id and status='Active';
  if not found then raise exception 'Active team member not found'; end if;
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id)
  values((select auth.uid()),'team_member_deactivated','team_member',p_id::text);
end;
$$;
revoke all on function public.admin_deactivate_team_member(uuid) from public,anon;
grant execute on function public.admin_deactivate_team_member(uuid) to authenticated;

-- Analytics, site configuration and private admin conversations are backed by Supabase RPCs.
create or replace function public.admin_get_analytics_summary()
returns table(currency text,approved_deposits numeric,approved_withdrawals numeric,pending_deposits bigint,pending_withdrawals bigint)
language plpgsql stable security definer set search_path=''
as $$ begin
  if not public.crystal_admin_has_permission('analytics') then raise exception 'Analytics permission required'; end if;
  return query
  with currencies as (
    select l.currency from public.investor_ledger_entries l
    union select d.currency from public.deposit_requests d where lower(d.status) in ('pending','under_review')
    union select w.currency from public.withdrawal_requests w where lower(w.status) in ('pending','under_review')
  ), posted as (
    select l.currency,
      coalesce(sum(l.amount) filter(where l.source_type='Deposit' and l.entry_type='Credit'),0)::numeric as deposits,
      coalesce(sum(l.amount) filter(where l.source_type='Withdrawal' and l.entry_type='Debit'),0)::numeric as withdrawals
    from public.investor_ledger_entries l group by l.currency
  ), pending as (
    select r.currency,
      count(*) filter(where r.kind='deposit')::bigint as deposits,
      count(*) filter(where r.kind='withdrawal')::bigint as withdrawals
    from (
      select d.currency,'deposit'::text as kind from public.deposit_requests d where lower(d.status) in ('pending','under_review')
      union all
      select w.currency,'withdrawal'::text from public.withdrawal_requests w where lower(w.status) in ('pending','under_review')
    ) r group by r.currency
  )
  select c.currency,coalesce(pst.deposits,0),coalesce(pst.withdrawals,0),coalesce(pnd.deposits,0),coalesce(pnd.withdrawals,0)
  from currencies c left join posted pst on pst.currency=c.currency left join pending pnd on pnd.currency=c.currency
  order by c.currency;
end $$;
revoke all on function public.admin_get_analytics_summary() from public,anon;
grant execute on function public.admin_get_analytics_summary() to authenticated;

create or replace function public.admin_get_daily_transaction_history(p_days integer default 30)
returns table(transaction_date date,currency text,transaction_count bigint,deposit_total numeric,withdrawal_total numeric)
language plpgsql stable security definer set search_path=''
as $$ begin
  if not public.crystal_admin_has_permission('analytics') then raise exception 'Analytics permission required'; end if;
  if p_days is null or p_days<1 or p_days>365 then raise exception 'History window must be between 1 and 365 days'; end if;
  return query
  select (l.effective_at at time zone 'Africa/Nairobi')::date as day,l.currency,count(*)::bigint,
    coalesce(sum(l.amount) filter(where l.source_type='Deposit' and l.entry_type='Credit'),0)::numeric,
    coalesce(sum(l.amount) filter(where l.source_type='Withdrawal' and l.entry_type='Debit'),0)::numeric
  from public.investor_ledger_entries l
  where l.effective_at>=((now() at time zone 'Africa/Nairobi')::date-p_days)::timestamp at time zone 'Africa/Nairobi'
  group by (l.effective_at at time zone 'Africa/Nairobi')::date,l.currency
  order by day desc,l.currency;
end $$;
revoke all on function public.admin_get_daily_transaction_history(integer) from public,anon;
grant execute on function public.admin_get_daily_transaction_history(integer) to authenticated;


-- Site configuration is read through allow-listed RPCs. Raw config JSON is never public.
insert into public.crystal_site_configuration(config_key,config_value)
values
 ('platform_settings',jsonb_build_object('contactEmail','','contactPhone','','headquarters','Kenya','defaultCurrency','KES','footerTagline','Investing Today. Building Tomorrow.')),
 ('website_content',jsonb_build_object(
   'homeEyebrow','A considered approach to investing',
   'homeDescription','We explore investment opportunities across sectors and markets, guided by disciplined evaluation, thoughtful capital allocation and a long-term perspective.',
   'aboutIntro','Headquartered in Kenya, Crystal Investments explores relevant opportunities around the world, across a diverse range of industries and markets.',
   'opportunitiesIntro','We consider opportunities worldwide, from operating businesses and real assets to infrastructure, technology and eligible financial markets.'
 ))
on conflict(config_key) do update set config_value=excluded.config_value||coalesce(crystal_site_configuration.config_value,'{}'::jsonb),updated_at=now();
alter table public.crystal_site_configuration enable row level security;
revoke all on public.crystal_site_configuration from public,anon,authenticated;

create or replace function public.admin_get_site_configuration(p_key text)
returns jsonb language plpgsql security definer set search_path=''
as $$ declare v_value jsonb;
begin
  if p_key is null or p_key not in ('platform_settings','website_content') then raise exception 'Invalid configuration key'; end if;
  if not public.crystal_admin_has_permission(case when p_key='website_content' then 'website_content' else 'platform_settings' end) then
    raise exception 'Configuration access permission required';
  end if;
  select c.config_value into v_value from public.crystal_site_configuration c where c.config_key=p_key;
  if p_key='platform_settings' then
    return jsonb_build_object(
      'contactEmail',coalesce(v_value->'contactEmail','""'::jsonb),'contactPhone',coalesce(v_value->'contactPhone','""'::jsonb),
      'headquarters',coalesce(v_value->'headquarters','"Kenya"'::jsonb),'defaultCurrency','KES','footerTagline',coalesce(v_value->'footerTagline','"Investing Today. Building Tomorrow."'::jsonb)
    );
  end if;
  return jsonb_build_object(
    'homeEyebrow',coalesce(v_value->'homeEyebrow','"A considered approach to investing"'::jsonb),
    'homeDescription',coalesce(v_value->'homeDescription','"We explore investment opportunities across sectors and markets."'::jsonb),
    'aboutIntro',coalesce(v_value->'aboutIntro','"Headquartered in Kenya, Crystal Investments explores opportunities around the world."'::jsonb),
    'opportunitiesIntro',coalesce(v_value->'opportunitiesIntro','"We consider opportunities worldwide across eligible sectors and markets."'::jsonb)
  );
end;
$$;
revoke all on function public.admin_get_site_configuration(text) from public,anon;
grant execute on function public.admin_get_site_configuration(text) to authenticated;

create or replace function public.admin_save_site_configuration(p_key text,p_value jsonb)
returns void language plpgsql security definer set search_path=''
as $$ declare v_key text;
begin
  if p_key is null or p_key not in ('platform_settings','website_content') then raise exception 'Invalid configuration key'; end if;
  if p_key='platform_settings' and not public.crystal_admin_has_permission('platform_settings') then raise exception 'Platform settings permission required'; end if;
  if p_key='website_content' and not public.crystal_admin_has_permission('website_content') then raise exception 'Website content permission required'; end if;
  perform public.crystal_require_admin_mfa();
  if p_value is null or jsonb_typeof(p_value)<>'object' then raise exception 'Configuration must be a JSON object'; end if;
  for v_key in select key from jsonb_object_keys(p_value) as keys(key) loop
    if (p_key='platform_settings' and v_key not in ('contactEmail','contactPhone','headquarters','defaultCurrency','footerTagline'))
       or (p_key='website_content' and v_key not in ('homeEyebrow','homeDescription','aboutIntro','opportunitiesIntro')) then
      raise exception 'Unsupported configuration field: %',v_key;
    end if;
    if jsonb_typeof(p_value->v_key)<>'string' or length(p_value->>v_key)>5000 then
      raise exception 'Configuration field % must be text up to 5000 characters',v_key;
    end if;
  end loop;
  if p_key='platform_settings' and p_value ? 'defaultCurrency' and p_value->>'defaultCurrency'<>'KES' then
    raise exception 'CRYSTAL INVESTMENTS default currency must remain KES';
  end if;
  insert into public.crystal_site_configuration(config_key,config_value,updated_by)
  values(p_key,p_value,(select auth.uid()))
  on conflict(config_key) do update set config_value=crystal_site_configuration.config_value||excluded.config_value,
    updated_by=excluded.updated_by,updated_at=now();
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values((select auth.uid()),'site_configuration_saved',p_key,p_key,jsonb_build_object('fields',(select coalesce(jsonb_agg(key),'[]'::jsonb) from jsonb_object_keys(p_value) as keys(key))));
end;
$$;
revoke all on function public.admin_save_site_configuration(text,jsonb) from public,anon;
grant execute on function public.admin_save_site_configuration(text,jsonb) to authenticated;

create or replace function public.crystal_get_public_site_configuration()
returns jsonb language sql stable security definer set search_path=''
as $$
  select jsonb_build_object(
    'platform_settings',coalesce((select jsonb_build_object(
      'contactEmail',c.config_value->'contactEmail','contactPhone',c.config_value->'contactPhone',
      'headquarters',c.config_value->'headquarters','defaultCurrency',c.config_value->'defaultCurrency',
      'footerTagline',c.config_value->'footerTagline') from public.crystal_site_configuration c where c.config_key='platform_settings'),'{}'::jsonb),
    'website_content',coalesce((select jsonb_build_object(
      'homeEyebrow',c.config_value->'homeEyebrow','homeDescription',c.config_value->'homeDescription',
      'aboutIntro',c.config_value->'aboutIntro','opportunitiesIntro',c.config_value->'opportunitiesIntro')
      from public.crystal_site_configuration c where c.config_key='website_content'),'{}'::jsonb)
  );
$$;
revoke all on function public.crystal_get_public_site_configuration() from public,anon,authenticated;
grant execute on function public.crystal_get_public_site_configuration() to anon,authenticated;

-- Admin conversation rows are readable only by the conversation module; writes use an audited RPC.
drop policy if exists "Only admins read admin conversations" on public.crystal_admin_conversations;
drop policy if exists "Admins read conversations" on public.crystal_admin_conversations;
drop policy if exists "Admins with conversation permission read admin conversations" on public.crystal_admin_conversations;
create policy "Admins with conversation permission read admin conversations" on public.crystal_admin_conversations
  for select to authenticated using(public.crystal_admin_has_permission('admin_conversations'));

drop policy if exists "Admins read all audit entries" on public.crystal_admin_audit_log;
drop policy if exists "Admins read audit log" on public.crystal_admin_audit_log;
drop policy if exists "admins read audit log" on public.crystal_admin_audit_log;
drop policy if exists "Admins with reports permission read crystal audit log" on public.crystal_admin_audit_log;
create policy "Admins with reports permission read crystal audit log" on public.crystal_admin_audit_log
  for select to authenticated using(public.crystal_admin_has_permission('reports'));
alter table public.crystal_admin_audit_log enable row level security;
revoke all on public.crystal_admin_audit_log from anon,authenticated;
grant select on public.crystal_admin_audit_log to authenticated;
alter table public.crystal_admin_conversations enable row level security;
revoke all on public.crystal_admin_conversations from anon,authenticated;
grant select on public.crystal_admin_conversations to authenticated;
create or replace function public.admin_send_conversation_message(p_message text)
returns uuid language plpgsql security definer set search_path=''
as $$ declare v_id uuid; v_email text;
begin
  if not public.crystal_admin_has_permission('admin_conversations') then raise exception 'Administrator conversations permission required'; end if;
  perform public.crystal_require_admin_mfa();
  if length(trim(coalesce(p_message,'')))<1 or length(p_message)>5000 then raise exception 'Message must be 1 to 5000 characters'; end if;
  select u.email into v_email from auth.users u where u.id=(select auth.uid());
  insert into public.crystal_admin_conversations(sender_id,sender_email,message)
  values((select auth.uid()),coalesce(v_email,''),trim(p_message)) returning id into v_id;
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id)
  values((select auth.uid()),'admin_conversation_message_sent','admin_conversation',v_id::text);
  return v_id;
end;
$$;
revoke all on function public.admin_send_conversation_message(text) from public,anon;
grant execute on function public.admin_send_conversation_message(text) to authenticated;

-- Support inbox permissions are enforced by RPC/RLS. Archiving hides records but never deletes them.
drop policy if exists "Admins read support inbox" on public.crystal_support_messages;
drop policy if exists "Admins with support permission read inbox" on public.crystal_support_messages;
create policy "Admins with support permission read inbox" on public.crystal_support_messages
  for select to authenticated using(public.crystal_admin_has_permission('support'));
alter table public.crystal_support_messages enable row level security;
revoke all on public.crystal_support_messages from anon,authenticated;
grant select on public.crystal_support_messages to authenticated;

create or replace function public.admin_update_support_message(p_message_id uuid,p_status text)
returns void language plpgsql security definer set search_path=''
as $$ begin
  if not public.crystal_admin_has_permission('support') then raise exception 'Support inbox permission required'; end if;
  perform public.crystal_require_admin_mfa();
  if p_status is null or p_status not in ('open','resolved') then raise exception 'Invalid support status'; end if;
  update public.crystal_support_messages set status=p_status,
    resolved_by=case when p_status='resolved' then (select auth.uid()) else null end,
    resolved_at=case when p_status='resolved' then now() else null end
  where id=p_message_id and archived_at is null;
  if not found then raise exception 'Active support message not found'; end if;
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values((select auth.uid()),'support_message_status_changed','support_message',p_message_id::text,jsonb_build_object('status',p_status));
end;
$$;
revoke all on function public.admin_update_support_message(uuid,text) from public,anon;
grant execute on function public.admin_update_support_message(uuid,text) to authenticated;

create or replace function public.admin_archive_resolved_support_message(p_message_id uuid)
returns void language plpgsql security definer set search_path=''
as $$ begin
  if not public.crystal_is_supa_admin() then raise exception 'Only Supa Admin may archive support records'; end if;
  perform public.crystal_require_admin_mfa();
  update public.crystal_support_messages set archived_at=now(),archived_by=(select auth.uid())
  where id=p_message_id and status='resolved' and archived_at is null;
  if not found then raise exception 'Only an unarchived resolved support message can be archived'; end if;
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id)
  values((select auth.uid()),'support_message_archived','support_message',p_message_id::text);
end;
$$;
revoke all on function public.admin_archive_resolved_support_message(uuid) from public,anon;
grant execute on function public.admin_archive_resolved_support_message(uuid) to authenticated;

-- M-Pesa STK Push metadata and provider callback evidence. These columns do not alter old requests.
alter table public.deposit_requests
  add column if not exists provider_checkout_request_id text,
  add column if not exists provider_merchant_request_id text,
  add column if not exists provider_status text not null default 'not_started',
  add column if not exists provider_receipt text,
  add column if not exists provider_phone text,
  add column if not exists provider_verified_at timestamptz;
create unique index if not exists deposit_requests_provider_checkout_uidx
  on public.deposit_requests(provider_checkout_request_id)
  where provider_checkout_request_id is not null;
create unique index if not exists deposit_requests_provider_receipt_uidx
  on public.deposit_requests(provider_receipt)
  where provider_receipt is not null;

create table if not exists public.crystal_deposit_verification_events (
  id uuid primary key default gen_random_uuid(),
  provider text not null,
  provider_event_id text not null,
  deposit_request_id uuid not null references public.deposit_requests(id) on delete restrict,
  provider_reference text not null default '',
  verification_status text not null check(verification_status in ('received','verified','rejected','review_required')),
  payload jsonb not null default '{}'::jsonb,
  received_at timestamptz not null default now(),
  unique(provider,provider_event_id)
);
alter table public.crystal_deposit_verification_events enable row level security;
revoke all on public.crystal_deposit_verification_events from public,anon,authenticated;
grant select,insert,update on public.crystal_deposit_verification_events to service_role;

-- Investors may submit a KES withdrawal request only against unallocated cash plus unredeemed
-- recorded interest, less all existing reservations. Submission never marks a payout as paid.
create or replace function public.investor_submit_withdrawal(p_amount numeric,p_currency text,p_destination jsonb)
returns uuid language plpgsql security definer set search_path=''
as $$
declare v_user uuid:=(select auth.uid()); v_ledger_cash numeric; v_allocated numeric; v_earnings numeric; v_reserved numeric; v_available numeric; v_id uuid; v_phone text; v_request_id uuid; v_existing_amount numeric; v_existing_destination jsonb; v_destination jsonb:=p_destination;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if p_amount is null or p_amount<=0 or p_currency is distinct from 'KES' then raise exception 'Enter a positive KES withdrawal amount'; end if;
  if p_destination is null or jsonb_typeof(p_destination)<>'object'
    or length(trim(coalesce(p_destination->>'account_holder','')))<2
    or length(trim(coalesce(p_destination->>'account_number','')))<4
    or coalesce(p_destination->>'method','') not in ('Bank transfer','M-Pesa') then
    raise exception 'Complete the withdrawal destination details';
  end if;
  if coalesce(p_destination->>'request_id','') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$' then raise exception 'A valid request id is required'; end if;
  v_request_id:=(p_destination->>'request_id')::uuid;
  v_destination:=jsonb_build_object('method',p_destination->>'method','account_holder',left(trim(p_destination->>'account_holder'),160),
    'account_number',left(trim(p_destination->>'account_number'),100),'bank_name',left(trim(coalesce(p_destination->>'bank_name','')),160));
  if p_destination->>'method'='Bank transfer' and length(trim(coalesce(p_destination->>'bank_name','')))<2 then
    raise exception 'Bank name is required for bank transfers';
  end if;
  if p_destination->>'method'='M-Pesa' then
    v_phone:=regexp_replace(coalesce(p_destination->>'account_number',''),'[[:space:]-]','','g');
    if v_phone !~ '^(\+254|0)(7|1)[0-9]{8}$' then raise exception 'Enter a valid Kenyan M-Pesa number beginning +254, 07 or 01'; end if;
    v_destination:=jsonb_set(v_destination,'{account_number}',to_jsonb(v_phone),true);
  end if;
  perform pg_advisory_xact_lock(hashtextextended(v_user::text||':KES:withdrawal',0));
  select w.id,w.amount,w.destination_details into v_id,v_existing_amount,v_existing_destination from public.withdrawal_requests w where w.investor_id=v_user and w.client_request_id=v_request_id;
  if v_id is not null then
    if v_existing_amount<>p_amount or v_existing_destination is distinct from v_destination then raise exception 'This request id was already used with different withdrawal details'; end if;
    return v_id;
  end if;
  perform 1 from public.investor_profiles p where p.id=v_user for update;
  if not found then raise exception 'Investor profile not found'; end if;
  select coalesce(sum(case when l.entry_type='Credit' then l.amount else -l.amount end),0)
    into v_ledger_cash from public.investor_ledger_entries l where l.investor_id=v_user and l.currency='KES';
  select coalesce(sum(a.amount),0) into v_allocated from public.investment_allocations a
    where a.investor_id=v_user and a.currency='KES' and lower(a.status) in ('pending','approved','active');
  select coalesce(sum(greatest(d.amount-coalesce(d.redeemed_amount,0),0)),0)
    into v_earnings from public.investment_daily_accruals d where d.investor_id=v_user and d.currency='KES';
  select coalesce(sum(w.amount),0) into v_reserved from public.withdrawal_requests w
    where w.investor_id=v_user and w.currency='KES'
      and lower(w.status) in ('pending','under_review','approved','processing');
  v_available:=v_ledger_cash-v_allocated+v_earnings-v_reserved;
  if v_available<0 or p_amount>v_available then raise exception 'Withdrawal exceeds your available unallocated balance and recorded earnings'; end if;
  insert into public.withdrawal_requests(investor_id,amount,currency,destination_details,client_request_id)
  values(v_user,p_amount,'KES',v_destination,v_request_id) returning id into v_id;
  return v_id;
end;
$$;
revoke all on function public.investor_submit_withdrawal(numeric,text,jsonb) from public,anon;
grant execute on function public.investor_submit_withdrawal(numeric,text,jsonb) to authenticated;

create or replace function public.investor_get_account_balances()
returns table(currency text,available_balance numeric,invested_capital numeric,accumulated_interest numeric,total_account_value numeric)
language sql stable security definer set search_path=''
as $$
  with currencies as (
    select l.currency from public.investor_ledger_entries l where l.investor_id=(select auth.uid())
    union select a.currency from public.investment_allocations a where a.investor_id=(select auth.uid())
    union select d.currency from public.investment_daily_accruals d where d.investor_id=(select auth.uid())
  ), balances as (
    select c.currency,
      coalesce((select sum(case when l.entry_type='Credit' then l.amount else -l.amount end) from public.investor_ledger_entries l where l.investor_id=(select auth.uid()) and l.currency=c.currency),0)::numeric as ledger_cash,
      coalesce((select sum(a.amount) from public.investment_allocations a where a.investor_id=(select auth.uid()) and a.currency=c.currency and lower(a.status)='active'),0)::numeric as principal,
      coalesce((select sum(d.amount) from public.investment_daily_accruals d where d.investor_id=(select auth.uid()) and d.currency=c.currency),0)::numeric as interest,
      coalesce((select sum(a.amount) from public.investment_allocations a where a.investor_id=(select auth.uid()) and a.currency=c.currency and lower(a.status) in ('pending','approved','active')),0)::numeric as reserved_allocations,
      coalesce((select sum(w.amount) from public.withdrawal_requests w where w.investor_id=(select auth.uid()) and w.currency=c.currency and lower(w.status) in ('pending','under_review','approved','processing')),0)::numeric as reserved_withdrawals
    from currencies c
  )
  select b.currency,b.ledger_cash-b.reserved_allocations-b.reserved_withdrawals,b.principal,b.interest,b.ledger_cash+b.interest
  from balances b order by b.currency;
$$;
revoke all on function public.investor_get_account_balances() from public,anon;
grant execute on function public.investor_get_account_balances() to authenticated;

-- 5. Financial mutation RPCs remain disabled until the live KES 7T deposit / KES 7 withdrawal
-- reconciliation and eight-division allocation workflow have been formally completed.
do $$
begin
  if to_regprocedure('public.admin_review_financial_request(text,uuid,text)') is not null then
    execute 'revoke all on function public.admin_review_financial_request(text,uuid,text) from public, anon, authenticated';
  end if;
  if to_regprocedure('public.admin_create_investment_allocation(text,text,numeric,text,text)') is not null then
    execute 'revoke all on function public.admin_create_investment_allocation(text,text,numeric,text,text) from public, anon, authenticated';
  end if;
  if to_regprocedure('public.admin_set_investment_allocation_status(uuid,text)') is not null then
    execute 'revoke all on function public.admin_set_investment_allocation_status(uuid,text) from public, anon, authenticated';
  end if;
  if to_regprocedure('public.admin_update_investment_allocation(uuid,text)') is not null then
    execute 'revoke all on function public.admin_update_investment_allocation(uuid,text) from public, anon, authenticated';
  end if;
  if to_regprocedure('public.investor_accrue_daily_earnings()') is not null then
    execute 'revoke all on function public.investor_accrue_daily_earnings() from public, anon, authenticated';
  end if;
  if to_regprocedure('public.crystal_accrue_investor_daily_earnings(uuid)') is not null then
    execute 'revoke all on function public.crystal_accrue_investor_daily_earnings(uuid) from public, anon, authenticated';
  end if;
  if to_regprocedure('public.investor_get_earnings_summary()') is not null then
    execute 'revoke all on function public.investor_get_earnings_summary() from public, anon, authenticated';
  end if;
  if to_regprocedure('public.admin_set_fx_rate(text,text,numeric)') is not null then
    execute 'revoke all on function public.admin_set_fx_rate(text,text,numeric) from public, anon, authenticated';
  end if;
  if to_regprocedure('public.admin_clear_resolved_support_messages()') is not null then
    execute 'revoke all on function public.admin_clear_resolved_support_messages() from public, anon, authenticated';
  end if;
  if to_regprocedure('public.admin_clear_support_history()') is not null then
    execute 'revoke all on function public.admin_clear_support_history() from public, anon, authenticated';
  end if;
  if to_regprocedure('public.admin_clear_conversation_history()') is not null then
    execute 'revoke all on function public.admin_clear_conversation_history() from public, anon, authenticated';
  end if;
  if to_regprocedure('public.admin_clear_activity_feed()') is not null then
    execute 'revoke all on function public.admin_clear_activity_feed() from public, anon, authenticated';
  end if;
  if to_regprocedure('public.admin_delete_branch(uuid)') is not null then
    execute 'revoke all on function public.admin_delete_branch(uuid) from public, anon, authenticated';
  end if;
end $$;

-- 6. New interest rates take effect at 00:00 Africa/Nairobi on the following calendar day.
-- The supplied timestamp is ignored so clients cannot backdate or accelerate a rate change.
create or replace function public.admin_set_global_interest_rate(
  p_annual_rate numeric,p_day_count_basis integer,p_effective_at timestamptz
) returns uuid language plpgsql security definer set search_path=''
as $$
declare v_id uuid; v_effective_at timestamptz;
begin
  if not public.crystal_is_supa_admin() then raise exception 'Only Supa Admin may change the global interest rate'; end if;
  v_effective_at := (date_trunc('day', timezone('Africa/Nairobi', clock_timestamp())) + interval '1 day') at time zone 'Africa/Nairobi';
  perform public.crystal_require_admin_mfa();
  if p_annual_rate is null or p_annual_rate<0 or p_annual_rate>100 or p_day_count_basis is null or p_day_count_basis not in (360,365) then
    raise exception 'Invalid annual rate or day-count basis';
  end if;
  insert into public.crystal_interest_rate_history(annual_rate,day_count_basis,effective_at,created_by)
  values(p_annual_rate,p_day_count_basis,v_effective_at,(select auth.uid())) returning id into v_id;
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values((select auth.uid()),'global_interest_rate_changed','interest_rate',v_id::text,
    jsonb_build_object('annual_rate',p_annual_rate,'day_count_basis',p_day_count_basis,'effective_at',v_effective_at,'timing','following_kenya_calendar_day'));
  return v_id;
end;
$$;
revoke all on function public.admin_set_global_interest_rate(numeric,integer,timestamptz) from public,anon;
grant execute on function public.admin_set_global_interest_rate(numeric,integer,timestamptz) to authenticated;

-- Additive accrual metadata; existing accrual rows are retained exactly as recorded.
alter table public.investment_daily_accruals
  add column if not exists redeemed_amount numeric(20,6) not null default 0,
  add column if not exists rate_components jsonb not null default '[]'::jsonb;

-- Trusted scheduled job only. It accrues completed Kenya-local calendar days, splitting each
-- day at every rate effective_at timestamp. No investor page or browser call can trigger accrual.
create or replace function public.crystal_accrue_all_daily_earnings(
  p_through_date date default ((now() at time zone 'Africa/Nairobi')::date - 1)
) returns integer language plpgsql security definer set search_path=''
as $$
declare
  a record; v_day date; v_start timestamptz; v_end timestamptz;
  v_amount numeric(20,6); v_components jsonb; v_rate numeric(8,4); v_basis integer;
  v_inserted integer:=0; v_rows integer;
begin
  if (select auth.role()) is distinct from 'service_role' then raise exception 'Trusted scheduled service required'; end if;
  if p_through_date is null or p_through_date>((now() at time zone 'Africa/Nairobi')::date - 1) then
    raise exception 'Only completed Kenya-local days may be accrued';
  end if;
  for a in
    select id,investor_id,amount,currency,activated_at
    from public.investment_allocations
    where lower(status)='active' and activated_at is not null and currency='KES' and amount>0
    order by investor_id,id
  loop
    for v_day in
      select generate_series(
        greatest((a.activated_at at time zone 'Africa/Nairobi')::date,
          (select min(h.effective_at at time zone 'Africa/Nairobi')::date from public.crystal_interest_rate_history h)),
        p_through_date,interval '1 day'
      )::date
    loop
      v_start:=greatest(v_day::timestamp at time zone 'Africa/Nairobi',a.activated_at);
      v_end:=(v_day+1)::timestamp at time zone 'Africa/Nairobi';
      if v_start>=v_end then continue; end if;
      select coalesce(sum(a.amount*r.annual_rate/100/r.day_count_basis*
                  (extract(epoch from (seg.end_at-seg.start_at))/86400)),0)::numeric(20,6),
             coalesce(jsonb_agg(jsonb_build_object(
                'from',seg.start_at,'to',seg.end_at,'annual_rate',r.annual_rate,
                'day_count_basis',r.day_count_basis,'seconds',extract(epoch from (seg.end_at-seg.start_at))
             ) order by seg.start_at),'[]'::jsonb),
             (array_agg(r.annual_rate order by seg.start_at desc))[1],
             (array_agg(r.day_count_basis order by seg.start_at desc))[1]
        into v_amount,v_components,v_rate,v_basis
      from (
        select b.start_at,lead(b.start_at) over(order by b.start_at) as end_at
        from (
          select v_start as start_at
          union select h.effective_at from public.crystal_interest_rate_history h
            where h.effective_at>v_start and h.effective_at<v_end
          union select v_end as start_at
        ) b
      ) seg
      join lateral (
        select h.annual_rate,h.day_count_basis from public.crystal_interest_rate_history h
        where h.effective_at<=seg.start_at order by h.effective_at desc limit 1
      ) r on true
      where seg.end_at is not null and seg.end_at>seg.start_at;
      if v_rate is null then continue; end if;
      insert into public.investment_daily_accruals(
        allocation_id,investor_id,accrual_date,principal_basis,annual_rate,day_count_basis,amount,currency,rate_components
      ) values(a.id,a.investor_id,v_day,a.amount,v_rate,v_basis,coalesce(v_amount,0),'KES',coalesce(v_components,'[]'::jsonb))
      on conflict(allocation_id,accrual_date) do nothing;
      get diagnostics v_rows=row_count;
      v_inserted:=v_inserted+v_rows;
      if coalesce(v_amount,0)>0 then
        insert into public.investment_earnings(
          investor_id,investment_reference,amount,currency,earning_type,status,source_reference,earned_at,verified_at
        ) values (
          a.investor_id,a.id::text,v_amount,a.currency,'interest','verified',
          format('daily-accrual:%s:%s',a.id,v_day),
          ((v_day+1)::timestamp at time zone 'Africa/Nairobi')-interval '1 second',now()
        ) on conflict(source_reference) do nothing;
      end if;
    end loop;
  end loop;
  return v_inserted;
end;
$$;
revoke all on function public.crystal_accrue_all_daily_earnings(date) from public,anon,authenticated;
grant execute on function public.crystal_accrue_all_daily_earnings(date) to service_role;

-- Investor read-only daily-income view: latest completed accrual and cumulative recorded accruals.
create or replace function public.investor_get_daily_income_summary()
returns table(currency text,latest_accrual_date date,latest_daily_income numeric,total_recorded_income numeric)
language sql stable security definer set search_path=''
as $$
  select d.currency,max(d.accrual_date),
    coalesce(sum(d.amount) filter(where d.accrual_date=(select max(x.accrual_date) from public.investment_daily_accruals x where x.investor_id=(select auth.uid()) and x.currency=d.currency)),0)::numeric,
    coalesce(sum(d.amount),0)::numeric
  from public.investment_daily_accruals d
  where d.investor_id=(select auth.uid())
  group by d.currency
$$;
revoke all on function public.investor_get_daily_income_summary() from public,anon;
grant execute on function public.investor_get_daily_income_summary() to authenticated;

create or replace function public.investor_get_daily_income_history()
returns table(currency text,accrual_date date,daily_income numeric,cumulative_income numeric)
language sql stable security definer set search_path=''
as $$
  select d.currency,d.accrual_date,sum(d.amount)::numeric,
    sum(sum(d.amount)) over(partition by d.currency order by d.accrual_date rows between unbounded preceding and current row)::numeric
  from public.investment_daily_accruals d
  where d.investor_id=(select auth.uid())
  group by d.currency,d.accrual_date
  order by d.currency,d.accrual_date desc
$$;
revoke all on function public.investor_get_daily_income_history() from public,anon;
grant execute on function public.investor_get_daily_income_history() to authenticated;

-- 7. Referral commissions are created only for verified INTEREST earnings.
-- Existing commission rows are preserved. Paid commission reversals still require separate recovery.
create or replace function public.create_crystal_referral_commission()
returns trigger language plpgsql security definer set search_path=''
as $$
declare v_referrer uuid; v_should_create boolean := false;
begin
  if new.status='verified' and new.earning_type='interest' and new.currency='KES' then
    if tg_op='INSERT' then v_should_create:=true;
    else v_should_create:=old.status is distinct from 'verified' or old.earning_type is distinct from 'interest'; end if;
    if v_should_create then
      select referred_by into v_referrer from public.investor_profiles where id=new.investor_id;
      if v_referrer is not null then
        insert into public.referral_commissions(
          referrer_id,referred_investor_id,earning_id,commission_rate,eligible_earnings,commission_amount,currency
        ) values(v_referrer,new.investor_id,new.id,20.00,new.amount,round(new.amount*0.20,6),new.currency)
        on conflict(earning_id) do nothing;
      end if;
    end if;
  elsif new.status='reversed' then
    if exists(select 1 from public.referral_commissions where earning_id=new.id and status='paid') then
      raise exception 'A paid referral commission requires a separate audited recovery entry';
    end if;
    update public.referral_commissions set status='void'
      where earning_id=new.id and status in ('pending','approved');
  end if;
  return new;
end;
$$;

-- Referral approval/void decisions remain manual and are audited. Only verified interest
-- earnings may be approved; historical non-interest commission rows are retained but cannot be newly approved.
create or replace function public.admin_set_referral_commission_status(p_commission_id uuid,p_status text)
returns void language plpgsql security definer set search_path=''
as $$
declare v_row public.referral_commissions%rowtype; v_earning_type text; v_earning_status text;
begin
  if not public.can_manage_crystal_referrals() then raise exception 'Referral management permission required'; end if;
  perform public.crystal_require_admin_mfa();
  if p_status is null or p_status not in ('approved','void') then raise exception 'Unsupported commission status'; end if;
  select * into v_row from public.referral_commissions where id=p_commission_id for update;
  if not found or v_row.status<>'pending' then raise exception 'Pending commission not found'; end if;
  select e.earning_type,e.status into v_earning_type,v_earning_status
    from public.investment_earnings e where e.id=v_row.earning_id;
  if p_status='approved' and (v_earning_type is distinct from 'interest' or v_earning_status is distinct from 'verified') then
    raise exception 'Only commissions from verified interest earnings can be approved';
  end if;
  update public.referral_commissions set status=p_status,
    approved_at=case when p_status='approved' then now() else approved_at end,
    reviewed_by=(select auth.uid()),reviewed_at=now()
  where id=p_commission_id and status='pending';
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values((select auth.uid()),'referral_commission_reviewed','referral_commission',p_commission_id::text,
    jsonb_build_object('status',p_status,'earning_type',v_earning_type,'earning_status',v_earning_status,
      'commission_amount',v_row.commission_amount,'currency',v_row.currency));
end;
$$;
revoke all on function public.admin_set_referral_commission_status(uuid,text) from public,anon;
grant execute on function public.admin_set_referral_commission_status(uuid,text) to authenticated;

create or replace function public.admin_get_system_health()
returns jsonb language plpgsql stable security definer set search_path=''
as $$ declare v_result jsonb;
begin
  if not public.crystal_admin_has_permission('system_health') then raise exception 'System health permission required'; end if;
  select jsonb_build_object(
    'database_time',now(),
    'last_kes_accrual_date',(select max(a.accrual_date) from public.investment_daily_accruals a where a.currency='KES'),
    'pending_deposit_requests',(select count(*) from public.deposit_requests d where lower(d.status) in ('pending','under_review')),
    'pending_withdrawal_requests',(select count(*) from public.withdrawal_requests w where lower(w.status) in ('pending','under_review')),
    'approved_unposted_deposit_count',(select count(*) from public.deposit_requests d where lower(d.status)='approved' and not exists(select 1 from public.investor_ledger_entries l where l.source_type='Deposit' and l.source_id=d.id and l.entry_type='Credit')),
    'approved_unposted_withdrawal_count',(select count(*) from public.withdrawal_requests w where lower(w.status)='approved' and not exists(select 1 from public.investor_ledger_entries l where l.source_type='Withdrawal' and l.source_id=w.id and l.entry_type='Debit')),
    'active_divisions',(select count(*) from public.investment_opportunities o where o.status='Active' and o.currency='KES'),
    'active_admin_count',(select count(*) from public.crystal_admin_memberships m where m.is_active=true),
    'legacy_admin_membership_count',(select count(*) from public.admin_memberships m where m.status='Active'),
    'kyc_bucket_private',exists(select 1 from storage.buckets b where b.id='investor-documents' and b.public=false),
    'deposit_approval_paused',not has_function_privilege('authenticated','public.admin_review_financial_request(text,uuid,text)','EXECUTE'),
    'withdrawal_payout_paused',not has_function_privilege('authenticated','public.admin_review_financial_request(text,uuid,text)','EXECUTE'),
    'allocation_mutations_paused',not has_function_privilege('authenticated','public.admin_create_investment_allocation(text,text,numeric,text,text)','EXECUTE'),
    'mpesa_provider_ready',exists(select 1 from public.crystal_provider_capabilities c where c.category='deposits' and c.provider_key='mpesa' and c.is_active=true and c.verified_at>now()-interval '24 hours'),
    'distribution_provider_ready',exists(select 1 from public.crystal_provider_capabilities c where c.category='distributions' and c.is_active=true and c.verified_at>now()-interval '24 hours'),
    'automatic_categories_enabled',(select coalesce(jsonb_agg(s.category order by s.category),'[]'::jsonb) from public.crystal_transaction_processing_settings s where s.automatic_enabled=true)
  ) into v_result;
  return v_result;
end;
$$;
revoke all on function public.admin_get_system_health() from public,anon;
grant execute on function public.admin_get_system_health() to authenticated;

-- Referral codes require MFA; referral payouts are manually confirmed with provider evidence.
create or replace function public.admin_update_investor_profile(p_investor_id uuid,p_full_name text,p_phone text,p_country text)
returns void language plpgsql security definer set search_path=''
as $$ declare v_phone text; v_country text;
begin
  if not public.crystal_admin_has_permission('investors') then raise exception 'Investor management permission required'; end if;
  perform public.crystal_require_admin_mfa();
  v_country:=coalesce(nullif(trim(p_country),''),'Kenya');
  v_phone:=regexp_replace(coalesce(p_phone,''),'[[:space:]-]','','g');
  if length(trim(coalesce(p_full_name,'')))<2 then raise exception 'Enter the investor full name'; end if;
  if v_country='Kenya' and v_phone !~ '^(\+254|0)(7|1)[0-9]{8}$' then raise exception 'Enter a valid Kenyan phone number beginning +254, 07 or 01'; end if;
  update public.investor_profiles set full_name=left(trim(p_full_name),160),phone=left(v_phone,40),country=left(v_country,100),updated_at=now()
    where id=p_investor_id;
  if not found then raise exception 'Investor profile not found'; end if;
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values((select auth.uid()),'investor_profile_updated','investor',p_investor_id::text,jsonb_build_object('country',v_country));
end;
$$;
revoke all on function public.admin_update_investor_profile(uuid,text,text,text) from public,anon;
grant execute on function public.admin_update_investor_profile(uuid,text,text,text) to authenticated;

create or replace function public.admin_list_referral_investors()
returns table(id uuid,full_name text,referral_code text)
language plpgsql stable security definer set search_path=''
as $$ begin
  if not public.crystal_admin_has_permission('referrals') then raise exception 'Referral management permission required'; end if;
  return query select p.id,coalesce(p.full_name,'Investor'),p.referral_code
    from public.investor_profiles p order by p.created_at desc limit 500;
end $$;
revoke all on function public.admin_list_referral_investors() from public,anon;
grant execute on function public.admin_list_referral_investors() to authenticated;

create or replace function public.admin_update_investor_referral_code(p_investor_id uuid,p_new_code text)
returns void language plpgsql security definer set search_path=''
as $$ declare v_code text;
begin
  if not public.crystal_admin_has_permission('referrals') then raise exception 'Referral management permission required'; end if;
  perform public.crystal_require_admin_mfa();
  v_code:=upper(regexp_replace(trim(coalesce(p_new_code,'')),'[^A-Za-z0-9_-]','','g'));
  if length(v_code)<4 or length(v_code)>24 then raise exception 'Referral code must be 4 to 24 letters, numbers, underscores or hyphens'; end if;
  if exists(select 1 from public.investor_profiles where upper(referral_code)=v_code and id<>p_investor_id) then raise exception 'That referral code is already in use'; end if;
  update public.investor_profiles set referral_code=v_code where id=p_investor_id;
  if not found then raise exception 'Investor profile not found'; end if;
  update public.referral_relationships set referral_code=v_code where referrer_id=p_investor_id;
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values((select auth.uid()),'referral_code_changed','investor',p_investor_id::text,jsonb_build_object('new_code',v_code));
end;
$$;
revoke all on function public.admin_update_investor_referral_code(uuid,text) from public,anon;
grant execute on function public.admin_update_investor_referral_code(uuid,text) to authenticated;

create or replace function public.admin_mark_referral_commission_paid(p_commission_id uuid,p_payment_reference text,p_confirmation_note text)
returns void language plpgsql security definer set search_path=''
as $$ declare v_amount numeric; v_currency text; v_referrer uuid;
begin
  if not public.can_manage_crystal_referrals() then raise exception 'Referral management permission required'; end if;
  perform public.crystal_require_admin_mfa();
  if length(trim(coalesce(p_payment_reference,'')))<6 or length(trim(coalesce(p_confirmation_note,'')))<10 then
    raise exception 'Enter the verified provider payment reference and a meaningful confirmation note';
  end if;
  select commission_amount,currency,referrer_id into v_amount,v_currency,v_referrer
    from public.referral_commissions where id=p_commission_id and status='approved' for update;
  if not found then raise exception 'Only an approved referral commission can be marked paid'; end if;
  update public.referral_commissions set status='paid',paid_at=now(),payment_reference=left(trim(p_payment_reference),180),
    payment_confirmation_note=left(trim(p_confirmation_note),1000),reviewed_by=(select auth.uid()),reviewed_at=now()
    where id=p_commission_id and status='approved';
  if not found then raise exception 'Referral commission state changed; refresh and try again'; end if;
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values((select auth.uid()),'referral_commission_payment_confirmed','referral_commission',p_commission_id::text,
    jsonb_build_object('referrer_id',v_referrer,'amount',v_amount,'currency',v_currency,'payment_reference',left(trim(p_payment_reference),180)));
end;
$$;
revoke all on function public.admin_mark_referral_commission_paid(uuid,text,text) from public,anon;
grant execute on function public.admin_mark_referral_commission_paid(uuid,text,text) to authenticated;

-- 8. Distribution workflow: manual approval is allowed; Paid requires provider confirmation or
-- an explicitly audited manual confirmation after independently checking provider records.
alter table public.investment_distributions
  add column if not exists provider_reference text,
  add column if not exists payment_confirmation_source text,
  add column if not exists payment_confirmed_at timestamptz;

create or replace function public.crystal_require_positive_distribution_amount()
returns trigger language plpgsql set search_path=''
as $$ begin
  if new.amount is null or new.amount<=0 then raise exception 'Distribution amount must be greater than zero'; end if;
  return new;
end $$;
drop trigger if exists crystal_distribution_positive_amount_insert on public.investment_distributions;
drop trigger if exists crystal_distribution_positive_amount_update on public.investment_distributions;
create trigger crystal_distribution_positive_amount_insert before insert
  on public.investment_distributions for each row execute function public.crystal_require_positive_distribution_amount();
create trigger crystal_distribution_positive_amount_update before update of amount
  on public.investment_distributions for each row execute function public.crystal_require_positive_distribution_amount();

create or replace function public.crystal_require_admin_mfa()
returns void language plpgsql stable security definer set search_path=''
as $$ begin
  if coalesce((select auth.jwt()->>'aal'),'aal1')<>'aal2' then
    raise exception 'Multi-factor authentication (AAL2) is required';
  end if;
end $$;
revoke all on function public.crystal_require_admin_mfa() from public,anon;
grant execute on function public.crystal_require_admin_mfa() to authenticated;

create or replace function public.admin_list_investment_distributions()
returns table(
  id uuid, investor_name text, investor_email text, project_name text, amount numeric,
  currency text, distribution_date date, status text, description text
)
language plpgsql security definer set search_path=''
as $$
begin
  if not public.crystal_admin_has_permission('distributions') then raise exception 'Distribution permission required'; end if;
  return query
    select d.id,coalesce(p.full_name,'Investor'),coalesce(u.email,''),a.project_name,
      d.amount,d.currency,d.distribution_date,d.status,d.description
    from public.investment_distributions d
    left join public.investment_allocations a on a.id=d.allocation_id
    left join public.investor_profiles p on p.id=d.investor_id
    left join auth.users u on u.id=d.investor_id
    order by d.distribution_date desc,d.created_at desc;
end;
$$;
revoke all on function public.admin_list_investment_distributions() from public,anon;
grant execute on function public.admin_list_investment_distributions() to authenticated;

create or replace function public.admin_update_distribution_status(p_distribution_id uuid,p_status text)
returns void language plpgsql security definer set search_path=''
as $$
declare v_old text; v_amount numeric; v_currency text;
begin
  if not public.crystal_admin_has_permission('distributions') then raise exception 'Distribution permission required'; end if;
  perform public.crystal_require_admin_mfa();
  if p_status is null or p_status not in ('Approved','Cancelled') then
    raise exception 'Only approval or cancellation is available here. Payment completion requires verified payout confirmation.';
  end if;
  select status,amount,currency into v_old,v_amount,v_currency from public.investment_distributions where id=p_distribution_id for update;
  if not found then raise exception 'Distribution not found'; end if;
  if p_status='Approved' and v_old<>'Draft' then raise exception 'Only Draft distributions can be approved'; end if;
  if p_status='Approved' and (v_amount<=0 or v_currency<>'KES') then raise exception 'New distribution approvals must have a positive KES amount'; end if;
  if p_status='Cancelled' and v_old not in ('Draft','Approved') then raise exception 'Only Draft or Approved distributions can be cancelled'; end if;
  update public.investment_distributions
    set status=p_status,approved_by=case when p_status='Approved' then (select auth.uid()) else approved_by end
    where id=p_distribution_id;
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
    values((select auth.uid()),'investment_distribution_status_changed','distribution',p_distribution_id::text,
      jsonb_build_object('previous_status',v_old,'new_status',p_status));
end;
$$;
revoke all on function public.admin_update_distribution_status(uuid,text) from public,anon;
grant execute on function public.admin_update_distribution_status(uuid,text) to authenticated;

-- Service-role-only provider event ledger. Only a trusted provider callback verifier may write here.
create table if not exists public.crystal_provider_payment_events (
  id uuid primary key default gen_random_uuid(),
  provider text not null,
  provider_event_id text not null,
  transaction_type text not null check(transaction_type in ('distribution_payout')),
  source_id uuid not null references public.investment_distributions(id) on delete restrict,
  provider_reference text not null,
  amount numeric(20,6) not null check(amount>0),
  currency text not null check(currency='KES'),
  payload_sha256 text not null,
  verified_at timestamptz not null,
  created_at timestamptz not null default now(),
  unique(provider,provider_event_id)
);
revoke all on public.crystal_provider_payment_events from public,anon,authenticated;
grant all on public.crystal_provider_payment_events to service_role;
alter table public.crystal_provider_payment_events enable row level security;

create or replace function public.crystal_confirm_distribution_payout(
  p_provider text,p_event_id text,p_distribution_id uuid,p_provider_reference text,
  p_amount numeric,p_currency text,p_payload_sha256 text,p_verified_at timestamptz
) returns void language plpgsql security definer set search_path=''
as $$
declare v_row public.investment_distributions%rowtype; v_inserted integer;
begin
  if (select auth.role()) is distinct from 'service_role' then raise exception 'Trusted payment service required'; end if;
  if length(trim(coalesce(p_provider,'')))<2 or length(trim(coalesce(p_event_id,'')))<4
     or length(trim(coalesce(p_provider_reference,'')))<4 or length(coalesce(p_payload_sha256,''))<>64
     or p_amount is null or p_amount<=0 or p_currency<>'KES' or p_verified_at is null then
    raise exception 'Invalid verified provider event';
  end if;
  if not exists(select 1 from public.crystal_provider_capabilities c where c.category='distributions' and c.provider_key=p_provider and c.is_active=true and c.verified_at is not null) then
    raise exception 'This payout provider is not registered as verified for distribution processing';
  end if;
  select * into v_row from public.investment_distributions where id=p_distribution_id for update;
  if not found then raise exception 'Distribution not found'; end if;
  if v_row.status='Paid' then
    if exists(select 1 from public.crystal_provider_payment_events e where e.provider=p_provider and e.provider_event_id=p_event_id and e.source_id=p_distribution_id) then return; end if;
    raise exception 'Distribution already has a payment confirmation';
  end if;
  if v_row.status<>'Approved' then raise exception 'Only Approved distributions can be paid'; end if;
  if v_row.amount<>p_amount or v_row.currency<>p_currency then raise exception 'Provider amount/currency does not match distribution'; end if;
  insert into public.crystal_provider_payment_events(provider,provider_event_id,transaction_type,source_id,provider_reference,amount,currency,payload_sha256,verified_at)
  values(p_provider,p_event_id,'distribution_payout',p_distribution_id,p_provider_reference,p_amount,p_currency,p_payload_sha256,p_verified_at)
  on conflict(provider,provider_event_id) do nothing;
  get diagnostics v_inserted = row_count;
  if v_inserted=0 and not exists(select 1 from public.crystal_provider_payment_events e where e.provider=p_provider and e.provider_event_id=p_event_id and e.source_id=p_distribution_id and e.amount=p_amount and e.currency=p_currency and e.provider_reference=p_provider_reference and e.payload_sha256=p_payload_sha256) then
    raise exception 'Provider event ID was already used for a different transaction';
  end if;
  update public.investment_distributions set status='Paid',paid_at=p_verified_at,
    provider_reference=p_provider_reference,payment_confirmation_source='provider',payment_confirmed_at=p_verified_at
    where id=p_distribution_id and status='Approved';
  if exists(select 1 from public.investor_ledger_entries l where l.source_type='Distribution' and l.source_id=p_distribution_id and l.entry_type='Credit'
      and (l.investor_id<>v_row.investor_id or l.amount<>p_amount or l.currency<>p_currency)) then
    raise exception 'An existing distribution ledger entry conflicts with the provider confirmation';
  end if;
  insert into public.investor_ledger_entries(investor_id,source_type,source_id,entry_type,amount,currency,effective_at,description,created_by)
  values(v_row.investor_id,'Distribution',p_distribution_id,'Credit',p_amount,p_currency,p_verified_at,'Provider-confirmed investment distribution',null)
  on conflict(source_type,source_id,entry_type) where source_id is not null do nothing;
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values(null,'investment_distribution_provider_paid','distribution',p_distribution_id::text,
    jsonb_build_object('provider',p_provider,'provider_reference',p_provider_reference,'amount',p_amount,'currency',p_currency,'provider_event_id',p_event_id));
end;
$$;
revoke all on function public.crystal_confirm_distribution_payout(text,text,uuid,text,numeric,text,text,timestamptz) from public,anon,authenticated;
grant execute on function public.crystal_confirm_distribution_payout(text,text,uuid,text,numeric,text,text,timestamptz) to service_role;

create or replace function public.admin_confirm_distribution_payout_manual(
  p_distribution_id uuid,p_provider_reference text,p_confirmation_note text
) returns void language plpgsql security definer set search_path=''
as $$
declare v_row public.investment_distributions%rowtype; v_now timestamptz:=now();
begin
  if not public.crystal_admin_has_permission('distributions') then raise exception 'Distribution permission required'; end if;
  perform public.crystal_require_admin_mfa();
  if length(trim(coalesce(p_provider_reference,'')))<4 or length(trim(coalesce(p_confirmation_note,'')))<20 then
    raise exception 'Enter the provider reference and a meaningful note describing independent payment verification';
  end if;
  select * into v_row from public.investment_distributions where id=p_distribution_id for update;
  if not found then raise exception 'Distribution not found'; end if;
  if v_row.status<>'Approved' then raise exception 'Only Approved distributions can be manually confirmed'; end if;
  if v_row.currency<>'KES' then raise exception 'New manual payout confirmations must be in KES'; end if;
  update public.investment_distributions set status='Paid',paid_at=v_now,provider_reference=left(trim(p_provider_reference),160),
    payment_confirmation_source='manual',payment_confirmed_at=v_now where id=p_distribution_id;
  if exists(select 1 from public.investor_ledger_entries l where l.source_type='Distribution' and l.source_id=p_distribution_id and l.entry_type='Credit'
      and (l.investor_id<>v_row.investor_id or l.amount<>v_row.amount or l.currency<>v_row.currency)) then
    raise exception 'An existing distribution ledger entry conflicts with this payout';
  end if;
  insert into public.investor_ledger_entries(investor_id,source_type,source_id,entry_type,amount,currency,effective_at,description,created_by)
  values(v_row.investor_id,'Distribution',p_distribution_id,'Credit',v_row.amount,v_row.currency,v_now,'Manually verified investment distribution payout',(select auth.uid()))
  on conflict(source_type,source_id,entry_type) where source_id is not null do nothing;
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values((select auth.uid()),'investment_distribution_manual_paid','distribution',p_distribution_id::text,
    jsonb_build_object('provider_reference',p_provider_reference,'confirmation_note',p_confirmation_note,'amount',v_row.amount,'currency',v_row.currency));
end;
$$;
revoke all on function public.admin_confirm_distribution_payout_manual(uuid,text,text) from public,anon;
grant execute on function public.admin_confirm_distribution_payout_manual(uuid,text,text) to authenticated;

-- 9. Automatic/manual controls. Manual is on by default; automatic is off until a trusted
-- provider capability has been registered by the secured backend deployment.
create table if not exists public.crystal_provider_capabilities (
  category text not null check(category in ('deposits','withdrawals','allocations','distributions','referral_commissions','refunds','reversals')),
  provider_key text not null,
  is_active boolean not null default false,
  verified_at timestamptz,
  updated_at timestamptz not null default now(),
  primary key(category,provider_key)
);
revoke all on public.crystal_provider_capabilities from public,anon,authenticated;
grant select,insert,update,delete on public.crystal_provider_capabilities to service_role;
alter table public.crystal_provider_capabilities enable row level security;

create table if not exists public.crystal_transaction_processing_settings (
  category text primary key check(category in ('deposits','withdrawals','allocations','distributions','referral_commissions','refunds','reversals')),
  automatic_enabled boolean not null default false,
  manual_enabled boolean not null default true,
  updated_by uuid references auth.users(id),
  updated_at timestamptz not null default now(),
  check(manual_enabled = true)
);
insert into public.crystal_transaction_processing_settings(category,automatic_enabled,manual_enabled)
values ('deposits',false,true),('withdrawals',false,true),('allocations',false,true),('distributions',false,true),
       ('referral_commissions',false,true),('refunds',false,true),('reversals',false,true)
on conflict(category) do nothing;
revoke all on public.crystal_transaction_processing_settings from public,anon,authenticated;
alter table public.crystal_transaction_processing_settings enable row level security;

create or replace function public.admin_get_transaction_processing_settings()
returns table(category text,automatic_enabled boolean,manual_enabled boolean,provider_ready boolean)
language plpgsql security definer set search_path=''
as $$ begin
  if not public.crystal_is_supa_admin() then raise exception 'Supa Admin permission required'; end if;
  return query select s.category,s.automatic_enabled,s.manual_enabled,
    (s.category='allocations' or exists(select 1 from public.crystal_provider_capabilities p where p.category=s.category and p.is_active=true and p.verified_at is not null))
  from public.crystal_transaction_processing_settings s order by s.category;
end $$;
revoke all on function public.admin_get_transaction_processing_settings() from public,anon;
grant execute on function public.admin_get_transaction_processing_settings() to authenticated;

create or replace function public.admin_set_transaction_processing_modes(p_category text,p_automatic_enabled boolean,p_manual_enabled boolean)
returns void language plpgsql security definer set search_path=''
as $$
declare v_ready boolean;
begin
  if not public.crystal_is_supa_admin() then raise exception 'Only Supa Admin may change transaction processing modes'; end if;
  perform public.crystal_require_admin_mfa();
  if p_category is null or p_category not in ('deposits','withdrawals','allocations','distributions','referral_commissions','refunds','reversals') then
    raise exception 'Unsupported transaction category';
  end if;
  if p_automatic_enabled is null then raise exception 'Automatic processing mode must be specified'; end if;
  if p_manual_enabled is distinct from true then
    raise exception 'Manual verification must remain enabled, including when automatic processing is active';
  end if;
  select exists(select 1 from public.crystal_provider_capabilities p where p.category=p_category and p.is_active=true and p.verified_at is not null) into v_ready;
  if p_automatic_enabled and not v_ready then raise exception 'Automatic processing cannot be enabled until a trusted provider integration is configured and verified'; end if;
  insert into public.crystal_transaction_processing_settings(category,automatic_enabled,manual_enabled,updated_by,updated_at)
  values(p_category,p_automatic_enabled,p_manual_enabled,(select auth.uid()),now())
  on conflict(category) do update set automatic_enabled=excluded.automatic_enabled,manual_enabled=excluded.manual_enabled,updated_by=excluded.updated_by,updated_at=now();
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values((select auth.uid()),'transaction_processing_modes_changed','processing_setting',p_category,
    jsonb_build_object('automatic_enabled',p_automatic_enabled,'manual_enabled',p_manual_enabled,'provider_ready',v_ready));
end $$;
revoke all on function public.admin_set_transaction_processing_modes(text,boolean,boolean) from public,anon;
grant execute on function public.admin_set_transaction_processing_modes(text,boolean,boolean) to authenticated;

commit;
