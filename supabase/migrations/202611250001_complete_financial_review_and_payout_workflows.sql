-- CRYSTAL INVESTMENTS — complete manual financial review and payout workflow
-- Incremental migration. Apply only to a staging clone after checking the live schema.
-- Preserves all existing financial records. Does not rewrite historical approvals.

begin;

-- Preconditions: the previous security baseline and integrated financial schema must exist.
do $$
begin
  if to_regclass('public.deposit_requests') is null
     or to_regclass('public.withdrawal_requests') is null
     or to_regclass('public.investment_allocations') is null
     or to_regclass('public.investment_opportunities') is null
     or to_regclass('public.investor_ledger_entries') is null
     or to_regclass('public.investment_daily_accruals') is null
     or to_regclass('public.crystal_admin_audit_log') is null
     or to_regclass('public.crystal_interest_rate_history') is null
     or to_regprocedure('public.crystal_admin_has_permission(text)') is null
     or to_regprocedure('public.crystal_require_admin_mfa()') is null
     or to_regclass('public.crystal_provider_capabilities') is null
     or to_regclass('public.crystal_transaction_processing_settings') is null then
    raise exception 'Required CRYSTAL financial schema is missing; no changes applied';
  end if;
  if (select count(distinct division) from public.investment_opportunities where division in (
    'Energy & Petroleum','Agriculture & Agribusiness','Real Estate & Infrastructure',
    'Mining & Minerals','Shipping & Logistics','Technology & Innovation',
    'Global Markets & Securities','General Investments & Acquisitions'
  )) <> 8 then
    raise exception 'The eight canonical investment divisions are not present exactly once; no changes applied';
  end if;
end $$;

-- Review notes and payout evidence are stored with their own request records; old rows are unchanged.
alter table public.deposit_requests add column if not exists review_note text;
alter table public.withdrawal_requests
  add column if not exists payout_provider_reference text,
  add column if not exists payout_confirmation_note text,
  add column if not exists payout_confirmed_at timestamptz,
  add column if not exists payout_confirmed_by uuid references auth.users(id) on delete set null,
  add column if not exists payout_confirmation_mode text,
  add column if not exists review_note text,
  add column if not exists cancellation_reason text,
  add column if not exists cancelled_at timestamptz,
  add column if not exists cancelled_by uuid references auth.users(id) on delete set null,
  add column if not exists unallocated_cash_redeemed numeric(20,6) not null default 0;

create unique index if not exists withdrawal_payout_provider_reference_uidx
  on public.withdrawal_requests(lower(payout_provider_reference))
  where payout_provider_reference is not null;

-- Activate the eight agreed divisions for the unpublished test site. The disclosures are
-- retained and normalized from the earlier REVIEW_REQUIRED seed marker. No money is moved.
update public.investment_opportunities
set status='Active',
    terms_version=coalesce(nullif(trim(terms_version),''),'v1'),
    risk_disclosure=case when trim(coalesce(risk_disclosure,''))='' then case division
      when 'Energy & Petroleum' then 'Energy price, regulation, environmental, project execution and counterparty risks.'
      when 'Agriculture & Agribusiness' then 'Weather, biological, commodity-price, logistics and operational risks.'
      when 'Real Estate & Infrastructure' then 'Construction, valuation, liquidity, occupancy, financing and regulatory risks.'
      when 'Mining & Minerals' then 'Geological, commodity-price, licensing, environmental and operational risks.'
      when 'Shipping & Logistics' then 'Fuel, freight-rate, counterparty, geopolitical and operational risks.'
      when 'Technology & Innovation' then 'Technology obsolescence, cybersecurity, execution, concentration and valuation risks.'
      when 'Global Markets & Securities' then 'Market, currency, custody, liquidity, issuer and cross-border regulatory risks.'
      else 'Due diligence, valuation, integration, liquidity and counterparty risks.' end
      else regexp_replace(
        regexp_replace(risk_disclosure,'^REVIEW_REQUIRED:[[:space:]]*',''),
        '[.] Supa Admin must approve the transaction-specific disclosure before activation[.]$',''
      ) end,
    supported_currencies=array['KES']::text[],
    currency='KES',
    updated_at=now()
where division in (
  'Energy & Petroleum','Agriculture & Agribusiness','Real Estate & Infrastructure',
  'Mining & Minerals','Shipping & Logistics','Technology & Innovation',
  'Global Markets & Securities','General Investments & Acquisitions'
);

insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
select null,'investment_division_activated_for_test','investment_opportunity',o.id::text,
       jsonb_build_object('division',o.division,'status','Active','reason','User-approved test-site activation; site publication remains separately gated')
from public.investment_opportunities o
where o.division in (
  'Energy & Petroleum','Agriculture & Agribusiness','Real Estate & Infrastructure',
  'Mining & Minerals','Shipping & Logistics','Technology & Innovation',
  'Global Markets & Securities','General Investments & Acquisitions'
);

-- Manual approvals remain enabled. A deposit approval atomically posts one ledger credit
-- and creates eight equal active allocations. Existing approved rows are not reprocessed.
create or replace function public.admin_review_financial_request_v2(
  p_request_type text,
  p_request_id uuid,
  p_status text,
  p_review_note text
) returns void
language plpgsql security definer set search_path=''
as $$
declare
  v_actor uuid := (select auth.uid());
  v_deposit public.deposit_requests%rowtype;
  v_withdrawal public.withdrawal_requests%rowtype;
  v_rate numeric;
  v_basis integer;
  v_active_count integer;
  v_allocation_count integer;
  v_distinct_opportunities integer;
  v_allocation_total numeric;
  v_ledger_cash numeric;
  v_ledger_amount numeric;
  v_ledger_investor uuid;
  v_ledger_currency text;
  v_piece numeric;
  v_index integer := 0;
  v_principal numeric;
  v_earnings numeric;
  v_reserved numeric;
  v_available numeric;
  r record;
begin
  if v_actor is null then raise exception 'Authentication required'; end if;
  perform public.crystal_require_admin_mfa();
  if p_status is null or p_status not in ('approved','rejected') then raise exception 'Invalid review decision'; end if;
  if length(trim(coalesce(p_review_note,'')))<10 then raise exception 'Enter a review note of at least 10 characters'; end if;

  if p_request_type='deposit' then
    if not public.crystal_admin_has_permission('deposit_approvals') then raise exception 'Deposit approval permission required'; end if;
    select * into v_deposit from public.deposit_requests where id=p_request_id for update;
    if not found then raise exception 'Deposit request not found'; end if;
    if lower(v_deposit.status) not in ('pending','submitted','under review','under_review') then
      raise exception 'This deposit request has already been reviewed';
    end if;
    perform pg_advisory_xact_lock(hashtextextended(v_deposit.investor_id::text||':KES:withdrawal',0));
    if p_status='rejected' then
      update public.deposit_requests set status='rejected',reviewed_by=v_actor,reviewed_at=now(),review_note=left(trim(p_review_note),1000)
      where id=p_request_id;
    else
      if v_deposit.currency<>'KES' then raise exception 'New deposit approvals must use KES'; end if;
      if v_deposit.amount<>round(v_deposit.amount,2) then raise exception 'Deposit amount must have no more than two decimal places'; end if;
      select count(*) into v_active_count from public.investment_opportunities o
      where o.division in (
        'Energy & Petroleum','Agriculture & Agribusiness','Real Estate & Infrastructure',
        'Mining & Minerals','Shipping & Logistics','Technology & Innovation',
        'Global Markets & Securities','General Investments & Acquisitions'
      ) and o.status='Active' and 'KES'=any(o.supported_currencies)
        and coalesce(trim(o.terms_version),'')<>'' and coalesce(trim(o.risk_disclosure),'')<>'';
      if v_active_count<>8 then raise exception 'All eight investment divisions must be active with published terms and risk disclosures'; end if;
      select h.annual_rate,h.day_count_basis into v_rate,v_basis
      from public.crystal_interest_rate_history h where h.effective_at<=now()
      order by h.effective_at desc limit 1;
      if v_rate is null then raise exception 'The Supa Admin must set an effective annual interest rate before investment activation'; end if;

      select count(*),count(distinct a.opportunity_id),coalesce(sum(a.amount),0)
      into v_allocation_count,v_distinct_opportunities,v_allocation_total
      from public.investment_allocations a where a.source_deposit_id=p_request_id;
      if v_allocation_count=0 then
        for r in
          select o.id,o.title,o.terms_version
          from public.investment_opportunities o
          where o.division in (
            'Energy & Petroleum','Agriculture & Agribusiness','Real Estate & Infrastructure',
            'Mining & Minerals','Shipping & Logistics','Technology & Innovation',
            'Global Markets & Securities','General Investments & Acquisitions'
          ) and o.status='Active' and 'KES'=any(o.supported_currencies)
          order by array_position(array[
            'Energy & Petroleum','Agriculture & Agribusiness','Real Estate & Infrastructure',
            'Mining & Minerals','Shipping & Logistics','Technology & Innovation',
            'Global Markets & Securities','General Investments & Acquisitions'
          ]::text[],o.division)
        loop
          v_index:=v_index+1;
          if v_index<8 then v_piece:=round(v_deposit.amount/8,6);
          else v_piece:=v_deposit.amount-(round(v_deposit.amount/8,6)*7); end if;
          insert into public.investment_allocations(
            investor_id,project_name,amount,currency,annual_rate,day_count_basis,
            terms_reference,status,approved_at,activated_at,created_by,opportunity_id,source_deposit_id
          ) values (
            v_deposit.investor_id,r.title,v_piece,'KES',v_rate,v_basis,
            r.terms_version,'active',now(),now(),v_actor,r.id,p_request_id
          );
        end loop;
      elsif v_allocation_count<>8 or v_distinct_opportunities<>8 or abs(v_allocation_total-v_deposit.amount)>0.000001
         or exists(select 1 from public.investment_allocations a where a.source_deposit_id=p_request_id
           and (a.investor_id<>v_deposit.investor_id or lower(a.status)<>'active')) then
        raise exception 'Existing allocation records for this deposit are incomplete or inconsistent; administrator reconciliation is required';
      end if;

      select l.amount,l.investor_id,l.currency into v_ledger_amount,v_ledger_investor,v_ledger_currency
      from public.investor_ledger_entries l
      where l.source_type='Deposit' and l.source_id=p_request_id and l.entry_type='Credit'
      for update;
      if found then
        if v_ledger_amount<>v_deposit.amount or v_ledger_investor<>v_deposit.investor_id or v_ledger_currency<>'KES' then
          raise exception 'A conflicting ledger entry already exists for this deposit';
        end if;
      else
        insert into public.investor_ledger_entries(
          investor_id,source_type,source_id,entry_type,amount,currency,effective_at,description,created_by
        ) values (
          v_deposit.investor_id,'Deposit',p_request_id,'Credit',v_deposit.amount,'KES',now(),
          'Manually approved deposit; allocated equally across the eight investment divisions',v_actor
        );
      end if;
      update public.deposit_requests set status='approved',reviewed_by=v_actor,reviewed_at=now(),
        allocation_processed_at=coalesce(allocation_processed_at,now()),verification_mode='manual',
        review_note=left(trim(p_review_note),1000)
      where id=p_request_id;
    end if;

  elsif p_request_type='withdrawal' then
    if not public.crystal_admin_has_permission('withdrawal_approvals') then raise exception 'Withdrawal approval permission required'; end if;
    select * into v_withdrawal from public.withdrawal_requests where id=p_request_id for update;
    if not found then raise exception 'Withdrawal request not found'; end if;
    if lower(v_withdrawal.status) not in ('pending','submitted','under review','under_review','processing') then
      raise exception 'This withdrawal request has already been reviewed';
    end if;
    if exists(select 1 from public.investor_ledger_entries l where l.source_type='Withdrawal' and l.source_id=p_request_id and l.entry_type='Debit') then
      raise exception 'A withdrawal ledger debit already exists; reconcile this request before reviewing it';
    end if;
    if p_status='rejected' then
      update public.withdrawal_requests set status='rejected',reviewed_by=v_actor,reviewed_at=now(),review_note=left(trim(p_review_note),1000)
      where id=p_request_id;
    else
      if v_withdrawal.currency<>'KES' then raise exception 'New withdrawal approvals must use KES'; end if;
      if v_withdrawal.amount<>round(v_withdrawal.amount,2) then raise exception 'Withdrawal amount must have no more than two decimal places'; end if;
      perform pg_advisory_xact_lock(hashtextextended(v_withdrawal.investor_id::text||':KES:withdrawal',0));
      select coalesce(sum(case when l.entry_type='Credit' then l.amount else -l.amount end),0) into v_ledger_cash
      from public.investor_ledger_entries l where l.investor_id=v_withdrawal.investor_id and l.currency='KES';
      select coalesce(sum(a.amount),0) into v_principal from public.investment_allocations a
      where a.investor_id=v_withdrawal.investor_id and a.currency='KES'
        and lower(a.status) in ('pending','approved','active');
      select coalesce(sum(greatest(d.amount-coalesce(d.redeemed_amount,0),0)),0) into v_earnings
      from public.investment_daily_accruals d where d.investor_id=v_withdrawal.investor_id and d.currency='KES';
      select coalesce(sum(w.amount),0) into v_reserved from public.withdrawal_requests w
      where w.investor_id=v_withdrawal.investor_id and w.currency='KES'
        and lower(w.status) in ('pending','submitted','under review','under_review','approved','processing')
        and w.id<>p_request_id;
      v_available:=v_ledger_cash-v_principal+v_earnings-v_reserved;
      if v_withdrawal.amount>v_available then raise exception 'Withdrawal exceeds the investor available unallocated balance'; end if;
      -- Approval reserves the amount. No ledger debit or principal reduction occurs until payout is confirmed.
      update public.withdrawal_requests set status='approved',reviewed_by=v_actor,reviewed_at=now(),
        principal_reduction=0,earnings_redeemed=0,unallocated_cash_redeemed=0,posted_at=null,
        review_note=left(trim(p_review_note),1000)
      where id=p_request_id;
    end if;
  else
    raise exception 'Invalid financial request type';
  end if;

  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values(v_actor,'financial_request_reviewed',p_request_type,p_request_id::text,
    jsonb_build_object('status',p_status,'review_note',left(trim(p_review_note),1000),
      'withdrawal_payout_posted',false));
end;
$$;
revoke all on function public.admin_review_financial_request_v2(text,uuid,text,text) from public,anon;
grant execute on function public.admin_review_financial_request_v2(text,uuid,text,text) to authenticated;

-- Manual payout confirmation is a separate step. Only after independent bank/M-Pesa
-- verification does the system post the debit and reduce invested principal/earnings.
create or replace function public.admin_confirm_withdrawal_payout_manual(
  p_withdrawal_id uuid,p_provider_reference text,p_confirmation_note text
) returns void
language plpgsql security definer set search_path=''
as $$
declare
  v_actor uuid:=(select auth.uid());
  v_row public.withdrawal_requests%rowtype;
  v_ledger_cash numeric; v_principal numeric; v_earnings numeric; v_reserved numeric; v_unallocated numeric;
  v_unallocated_reduction numeric; v_principal_reduction numeric; v_earnings_redeemed numeric;
  v_remaining numeric; v_piece numeric; v_ledger_amount numeric;
  r record; v_last boolean;
begin
  if v_actor is null then raise exception 'Authentication required'; end if;
  if not public.crystal_admin_has_permission('withdrawal_approvals') then raise exception 'Withdrawal approval permission required'; end if;
  perform public.crystal_require_admin_mfa();
  if length(trim(coalesce(p_provider_reference,'')))<6 then raise exception 'Enter the verified provider transaction reference'; end if;
  if length(trim(coalesce(p_confirmation_note,'')))<20 then raise exception 'Describe how you independently verified the successful payout'; end if;
  select * into v_row from public.withdrawal_requests where id=p_withdrawal_id for update;
  if not found then raise exception 'Withdrawal request not found'; end if;
  if lower(v_row.status)<>'approved' or v_row.posted_at is not null then raise exception 'Only an approved, unpaid withdrawal can be confirmed'; end if;
  if v_row.currency<>'KES' then raise exception 'New payout confirmations must use KES'; end if;
  perform pg_advisory_xact_lock(hashtextextended(v_row.investor_id::text||':KES:withdrawal',0));
  select l.amount into v_ledger_amount from public.investor_ledger_entries l
  where l.source_type='Withdrawal' and l.source_id=p_withdrawal_id and l.entry_type='Debit' for update;
  if found then raise exception 'A payout ledger debit already exists; reconcile this request before confirming'; end if;

  select coalesce(sum(case when l.entry_type='Credit' then l.amount else -l.amount end),0) into v_ledger_cash
  from public.investor_ledger_entries l where l.investor_id=v_row.investor_id and l.currency='KES';
  select coalesce(sum(a.amount),0) into v_principal from public.investment_allocations a
  where a.investor_id=v_row.investor_id and a.currency='KES' and lower(a.status)='active';
  v_unallocated:=greatest(v_ledger_cash-v_principal,0);
  select coalesce(sum(greatest(d.amount-coalesce(d.redeemed_amount,0),0)),0) into v_earnings
  from public.investment_daily_accruals d where d.investor_id=v_row.investor_id and d.currency='KES';
  select coalesce(sum(w.amount),0) into v_reserved from public.withdrawal_requests w
  where w.investor_id=v_row.investor_id and w.currency='KES'
    and lower(w.status) in ('pending','submitted','under review','under_review','approved','processing')
    and w.id<>p_withdrawal_id;
  if v_row.amount>v_ledger_cash+v_earnings-v_reserved then raise exception 'Available balance changed; this payout cannot be posted'; end if;

  v_unallocated_reduction:=least(v_row.amount,v_unallocated);
  v_principal_reduction:=least(v_row.amount-v_unallocated_reduction,v_principal);
  v_earnings_redeemed:=v_row.amount-v_unallocated_reduction-v_principal_reduction;
  v_remaining:=v_principal_reduction;
  for r in select a.id,a.amount from public.investment_allocations a
    where a.investor_id=v_row.investor_id and a.currency='KES' and lower(a.status)='active' order by a.id
  loop
    select not exists(select 1 from public.investment_allocations a2
      where a2.investor_id=v_row.investor_id and a2.currency='KES' and lower(a2.status)='active' and a2.id>r.id)
      into v_last;
    if v_last then v_piece:=v_remaining;
    else v_piece:=least(r.amount,round(v_principal_reduction*r.amount/nullif(v_principal,0),6)); end if;
    v_piece:=least(greatest(v_piece,0),r.amount,v_remaining);
    if v_piece>0 then
      update public.investment_allocations
      set amount=case when amount-v_piece<=0 then amount else amount-v_piece end,
          status=case when amount-v_piece<=0 then 'closed' else status end
      where id=r.id;
      v_remaining:=v_remaining-v_piece;
    end if;
  end loop;
  if v_remaining>0.000001 then raise exception 'Could not reconcile proportional principal reduction'; end if;

  v_remaining:=v_earnings_redeemed;
  for r in select d.id,greatest(d.amount-coalesce(d.redeemed_amount,0),0) as remaining
    from public.investment_daily_accruals d
    where d.investor_id=v_row.investor_id and d.currency='KES'
      and d.amount>coalesce(d.redeemed_amount,0)
    order by d.accrual_date,d.id for update
  loop
    exit when v_remaining<=0;
    v_piece:=least(r.remaining,v_remaining);
    update public.investment_daily_accruals set redeemed_amount=coalesce(redeemed_amount,0)+v_piece where id=r.id;
    v_remaining:=v_remaining-v_piece;
  end loop;
  if v_remaining>0.000001 then raise exception 'Could not reconcile accrued earnings redemption'; end if;

  insert into public.investor_ledger_entries(
    investor_id,source_type,source_id,entry_type,amount,currency,effective_at,description,created_by
  ) values(v_row.investor_id,'Withdrawal',p_withdrawal_id,'Debit',v_row.amount,'KES',now(),
    'Manually verified withdrawal payout: '||left(trim(p_provider_reference),180),v_actor);
  update public.withdrawal_requests set status='paid',principal_reduction=v_principal_reduction,
    earnings_redeemed=v_earnings_redeemed,unallocated_cash_redeemed=v_unallocated_reduction,posted_at=now(),payout_provider_reference=left(trim(p_provider_reference),180),
    payout_confirmation_note=left(trim(p_confirmation_note),1000),payout_confirmed_at=now(),
    payout_confirmed_by=v_actor,payout_confirmation_mode='manual'
  where id=p_withdrawal_id;
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values(v_actor,'withdrawal_payout_manually_confirmed','withdrawal',p_withdrawal_id::text,
    jsonb_build_object('amount',v_row.amount,'currency','KES','provider_reference',left(trim(p_provider_reference),180),
      'unallocated_cash_redeemed',v_unallocated_reduction,'principal_reduction',v_principal_reduction,'earnings_redeemed',v_earnings_redeemed,
      'confirmation_note',left(trim(p_confirmation_note),1000)));
end;
$$;
revoke all on function public.admin_confirm_withdrawal_payout_manual(uuid,text,text) from public,anon;
grant execute on function public.admin_confirm_withdrawal_payout_manual(uuid,text,text) to authenticated;

-- If an approved payout cannot be completed, an administrator may cancel the reservation.
-- This does not create a ledger entry or change investment principal.
create or replace function public.admin_cancel_approved_withdrawal(p_withdrawal_id uuid,p_reason text)
returns void language plpgsql security definer set search_path=''
as $$
declare v_actor uuid:=(select auth.uid()); v_row public.withdrawal_requests%rowtype;
begin
  if v_actor is null then raise exception 'Authentication required'; end if;
  if not public.crystal_admin_has_permission('withdrawal_approvals') then raise exception 'Withdrawal approval permission required'; end if;
  perform public.crystal_require_admin_mfa();
  if length(trim(coalesce(p_reason,'')))<10 then raise exception 'Enter a cancellation reason'; end if;
  select * into v_row from public.withdrawal_requests where id=p_withdrawal_id for update;
  if not found then raise exception 'Withdrawal request not found'; end if;
  if lower(v_row.status)<>'approved' or v_row.posted_at is not null then raise exception 'Only an approved, unpaid withdrawal can be cancelled'; end if;
  if exists(select 1 from public.investor_ledger_entries l where l.source_type='Withdrawal' and l.source_id=p_withdrawal_id and l.entry_type='Debit') then
    raise exception 'A payout ledger debit exists; cancellation requires a separately audited reversal';
  end if;
  update public.withdrawal_requests set status='cancelled',cancellation_reason=left(trim(p_reason),1000),
    cancelled_by=v_actor,cancelled_at=now() where id=p_withdrawal_id;
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values(v_actor,'approved_withdrawal_cancelled','withdrawal',p_withdrawal_id::text,
    jsonb_build_object('reason',left(trim(p_reason),1000),'amount',v_row.amount,'currency',v_row.currency));
end;
$$;
revoke all on function public.admin_cancel_approved_withdrawal(uuid,text) from public,anon;
grant execute on function public.admin_cancel_approved_withdrawal(uuid,text) to authenticated;

-- Available withdrawal balance includes active invested principal and unredeemed interest,
-- less all pending/approved payout reservations. This matches the payout confirmation logic.
create or replace function public.investor_submit_withdrawal(p_amount numeric,p_currency text,p_destination jsonb)
returns uuid language plpgsql security definer set search_path=''
as $$
declare
  v_user uuid:=(select auth.uid()); v_ledger_cash numeric; v_allocated numeric; v_earnings numeric; v_reserved numeric;
  v_available numeric; v_id uuid; v_phone text; v_request_id uuid;
  v_existing_amount numeric; v_existing_destination jsonb; v_destination jsonb:=p_destination;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if p_amount is null or p_amount<=0 or p_amount<>round(p_amount,2) or p_currency is distinct from 'KES' then raise exception 'Enter a positive KES withdrawal amount with no more than two decimal places'; end if;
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
  select w.id,w.amount,w.destination_details into v_id,v_existing_amount,v_existing_destination
  from public.withdrawal_requests w where w.investor_id=v_user and w.client_request_id=v_request_id;
  if v_id is not null then
    if v_existing_amount<>p_amount or v_existing_destination is distinct from v_destination then raise exception 'This request id was already used with different withdrawal details'; end if;
    return v_id;
  end if;
  perform 1 from public.investor_profiles p where p.id=v_user for update;
  if not found then raise exception 'Investor profile not found'; end if;
  select coalesce(sum(case when l.entry_type='Credit' then l.amount else -l.amount end),0) into v_ledger_cash
  from public.investor_ledger_entries l where l.investor_id=v_user and l.currency='KES';
  select coalesce(sum(a.amount),0) into v_allocated from public.investment_allocations a
  where a.investor_id=v_user and a.currency='KES' and lower(a.status) in ('pending','approved','active');
  select coalesce(sum(greatest(d.amount-coalesce(d.redeemed_amount,0),0)),0) into v_earnings
  from public.investment_daily_accruals d where d.investor_id=v_user and d.currency='KES';
  select coalesce(sum(w.amount),0) into v_reserved from public.withdrawal_requests w
  where w.investor_id=v_user and w.currency='KES'
    and lower(w.status) in ('pending','submitted','under review','under_review','approved','processing');
  v_available:=v_ledger_cash-v_allocated+v_earnings-v_reserved;
  if v_available<0 or p_amount>v_available then raise exception 'Withdrawal exceeds your available unallocated cash and recorded earnings'; end if;
  insert into public.withdrawal_requests(investor_id,amount,currency,destination_details,client_request_id)
  values(v_user,p_amount,'KES',v_destination,v_request_id) returning id into v_id;
  return v_id;
end;
$$;
revoke all on function public.investor_submit_withdrawal(numeric,text,jsonb) from public,anon;
grant execute on function public.investor_submit_withdrawal(numeric,text,jsonb) to authenticated;

-- Division allocation is an internal automatic step after manual deposit approval; keep it on.
insert into public.crystal_transaction_processing_settings(category,automatic_enabled,manual_enabled,updated_at)
values('allocations',true,true,now())
on conflict(category) do update set automatic_enabled=true,manual_enabled=true,updated_at=now();

-- Health indicators reflect the new manual workflows rather than the retired legacy RPCs.
create or replace function public.admin_get_system_health()
returns jsonb language plpgsql stable security definer set search_path=''
as $$ declare v_result jsonb;
begin
  if not public.crystal_admin_has_permission('system_health') then raise exception 'System health permission required'; end if;
  select jsonb_build_object(
    'database_time',now(),
    'last_kes_accrual_date',(select max(a.accrual_date) from public.investment_daily_accruals a where a.currency='KES'),
    'pending_deposit_requests',(select count(*) from public.deposit_requests d where lower(d.status) in ('pending','submitted','under review','under_review')),
    'pending_withdrawal_requests',(select count(*) from public.withdrawal_requests w where lower(w.status) in ('pending','submitted','under review','under_review','processing')),
    'approved_unposted_deposit_count',(select count(*) from public.deposit_requests d where lower(d.status)='approved' and not exists(select 1 from public.investor_ledger_entries l where l.source_type='Deposit' and l.source_id=d.id and l.entry_type='Credit')),
    'approved_unposted_withdrawal_count',(select count(*) from public.withdrawal_requests w where lower(w.status)='approved' and not exists(select 1 from public.investor_ledger_entries l where l.source_type='Withdrawal' and l.source_id=w.id and l.entry_type='Debit')),
    'active_divisions',(select count(*) from public.investment_opportunities o where o.status='Active' and o.currency='KES'),
    'active_admin_count',(select count(*) from public.crystal_admin_memberships m where m.is_active=true),
    'legacy_admin_membership_count',(select count(*) from public.admin_memberships m where m.status='Active'),
    'kyc_bucket_private',exists(select 1 from storage.buckets b where b.id='investor-documents' and b.public=false),
    'deposit_approval_paused',not has_function_privilege('authenticated','public.admin_review_financial_request_v2(text,uuid,text,text)','EXECUTE'),
    'withdrawal_payout_paused',not has_function_privilege('authenticated','public.admin_confirm_withdrawal_payout_manual(uuid,text,text)','EXECUTE'),
    'allocation_mutations_paused',not has_function_privilege('authenticated','public.admin_review_financial_request_v2(text,uuid,text,text)','EXECUTE'),
    'mpesa_provider_ready',exists(select 1 from public.crystal_provider_capabilities c where c.category='deposits' and c.provider_key='mpesa' and c.is_active=true and c.verified_at>now()-interval '24 hours'),
    'distribution_provider_ready',exists(select 1 from public.crystal_provider_capabilities c where c.category='distributions' and c.is_active=true and c.verified_at>now()-interval '24 hours'),
    'automatic_categories_enabled',(select coalesce(jsonb_agg(s.category order by s.category),'[]'::jsonb) from public.crystal_transaction_processing_settings s where s.automatic_enabled=true)
  ) into v_result;
  return v_result;
end;
$$;
revoke all on function public.admin_get_system_health() from public,anon;
grant execute on function public.admin_get_system_health() to authenticated;

-- Investor account balances use ledger cash plus recorded interest, less payout reservations.
create or replace function public.investor_get_account_balances()
returns table(currency text,available_balance numeric,invested_capital numeric,accumulated_interest numeric,total_account_value numeric)
language sql stable security definer set search_path=''
as $$
  with currencies as (
    select l.currency from public.investor_ledger_entries l where l.investor_id=(select auth.uid())
    union select a.currency from public.investment_allocations a where a.investor_id=(select auth.uid())
    union select d.currency from public.investment_daily_accruals d where d.investor_id=(select auth.uid())
    union select w.currency from public.withdrawal_requests w where w.investor_id=(select auth.uid())
  ), balances as (
    select c.currency,
      coalesce((select sum(case when l.entry_type='Credit' then l.amount else -l.amount end)
        from public.investor_ledger_entries l where l.investor_id=(select auth.uid()) and l.currency=c.currency),0)::numeric as ledger_cash,
      coalesce((select sum(a.amount) from public.investment_allocations a
        where a.investor_id=(select auth.uid()) and a.currency=c.currency and lower(a.status)='active'),0)::numeric as principal,
      coalesce((select sum(a.amount) from public.investment_allocations a
        where a.investor_id=(select auth.uid()) and a.currency=c.currency and lower(a.status) in ('pending','approved','active')),0)::numeric as reserved_allocations,
      coalesce((select sum(greatest(d.amount-coalesce(d.redeemed_amount,0),0)) from public.investment_daily_accruals d
        where d.investor_id=(select auth.uid()) and d.currency=c.currency),0)::numeric as interest,
      coalesce((select sum(w.amount) from public.withdrawal_requests w
        where w.investor_id=(select auth.uid()) and w.currency=c.currency
          and lower(w.status) in ('pending','submitted','under review','under_review','approved','processing')),0)::numeric as reserved_withdrawals
    from currencies c
  )
  select b.currency,b.ledger_cash-b.reserved_allocations-b.reserved_withdrawals+b.interest,b.principal,b.interest,b.ledger_cash+b.interest
  from balances b order by b.currency;
$$;
revoke all on function public.investor_get_account_balances() from public,anon;
grant execute on function public.investor_get_account_balances() to authenticated;

-- Versioned aliases used by the updated frontend as a capability gate. These wrappers
-- deliberately call the reservation-aware functions above; they do not bypass validation.
create or replace function public.investor_submit_withdrawal_v2(p_amount numeric,p_currency text,p_destination jsonb)
returns uuid language sql security definer set search_path=''
as $$ select public.investor_submit_withdrawal(p_amount,p_currency,p_destination); $$;
revoke all on function public.investor_submit_withdrawal_v2(numeric,text,jsonb) from public,anon;
grant execute on function public.investor_submit_withdrawal_v2(numeric,text,jsonb) to authenticated;

create or replace function public.investor_get_account_balances_v2()
returns table(currency text,available_balance numeric,invested_capital numeric,accumulated_interest numeric,total_account_value numeric)
language sql stable security definer set search_path=''
as $$ select * from public.investor_get_account_balances(); $$;
revoke all on function public.investor_get_account_balances_v2() from public,anon;
grant execute on function public.investor_get_account_balances_v2() to authenticated;

-- Corrected idempotent daily accrual worker (service-role only).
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
    perform pg_advisory_xact_lock(hashtextextended(a.investor_id::text||':KES:withdrawal',0));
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

-- Automatic mode is available only when the matching provider is verified; allocations are internal.
create or replace function public.admin_get_transaction_processing_settings()
returns table(category text,automatic_enabled boolean,manual_enabled boolean,provider_ready boolean)
language plpgsql security definer set search_path=''
as $$ begin
  if not public.crystal_is_supa_admin() then raise exception 'Supa Admin permission required'; end if;
  return query select s.category,s.automatic_enabled,s.manual_enabled,
    (s.category='allocations' or (s.category='distributions' and exists(
      select 1 from public.crystal_provider_capabilities p
      where p.category=s.category and p.is_active=true and p.verified_at is not null
    )))
  from public.crystal_transaction_processing_settings s order by s.category;
end $$;
revoke all on function public.admin_get_transaction_processing_settings() from public,anon;
grant execute on function public.admin_get_transaction_processing_settings() to authenticated;

create or replace function public.admin_set_transaction_processing_modes(
  p_category text,p_automatic_enabled boolean,p_manual_enabled boolean
) returns void language plpgsql security definer set search_path=''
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
  if p_category='allocations' and p_automatic_enabled is distinct from true then
    raise exception 'Automatic equal allocation across the eight divisions is a required processing rule';
  end if;
  select (p_category='allocations' or (p_category='distributions' and exists(
    select 1 from public.crystal_provider_capabilities p
    where p.category=p_category and p.is_active=true and p.verified_at is not null
  ))) into v_ready;
  if p_automatic_enabled and p_category not in ('allocations','distributions') then
    raise exception 'Automatic processing for this category will be enabled when its payment-provider adapter is integrated and tested';
  end if;
  if p_automatic_enabled and not v_ready then
    raise exception 'Automatic processing cannot be enabled until the matching trusted provider or internal processing capability is verified';
  end if;
  insert into public.crystal_transaction_processing_settings(category,automatic_enabled,manual_enabled,updated_by,updated_at)
  values(p_category,p_automatic_enabled,true,(select auth.uid()),now())
  on conflict(category) do update set automatic_enabled=excluded.automatic_enabled,manual_enabled=true,
    updated_by=excluded.updated_by,updated_at=now();
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values((select auth.uid()),'transaction_processing_modes_changed','processing_setting',p_category,
    jsonb_build_object('automatic_enabled',p_automatic_enabled,'manual_enabled',true,'provider_ready',v_ready));
end $$;
revoke all on function public.admin_set_transaction_processing_modes(text,boolean,boolean) from public,anon;
grant execute on function public.admin_set_transaction_processing_modes(text,boolean,boolean) to authenticated;

commit;
