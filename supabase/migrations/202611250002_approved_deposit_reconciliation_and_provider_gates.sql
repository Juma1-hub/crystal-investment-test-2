-- CRYSTAL INVESTMENTS — reconcile previously approved deposits and unlock provider-gated modes.
-- Additive migration. It does not run a reconciliation automatically or modify existing rows.

begin;

do $$
begin
  if to_regclass('public.deposit_requests') is null
     or to_regclass('public.investment_allocations') is null
     or to_regclass('public.investment_opportunities') is null
     or to_regclass('public.investor_ledger_entries') is null
     or to_regclass('public.crystal_interest_rate_history') is null
     or to_regclass('public.crystal_admin_audit_log') is null
     or to_regclass('public.crystal_provider_capabilities') is null
     or to_regclass('public.crystal_transaction_processing_settings') is null
     or to_regprocedure('public.crystal_is_supa_admin()') is null
     or to_regprocedure('public.crystal_require_admin_mfa()') is null then
    raise exception 'Required CRYSTAL schema is missing; no changes applied';
  end if;
end $$;

-- Explicit, Super-Admin-only reconciliation for a deposit that is ALREADY approved.
-- The function is idempotent: it verifies matching ledger/allocation records and never
-- creates a second credit or a second set of eight allocations.
-- The request row itself (status/reviewer/approval timestamp) is never rewritten.
create or replace function public.admin_reconcile_approved_deposit_v2(
  p_request_id uuid,
  p_reconciliation_note text
) returns jsonb
language plpgsql security definer set search_path=''
as $$
declare
  v_actor uuid := (select auth.uid());
  v_deposit public.deposit_requests%rowtype;
  v_rate numeric;
  v_basis integer;
  v_credit_amount numeric;
  v_credit_investor uuid;
  v_credit_currency text;
  v_credit_exists boolean := false;
  v_allocation_count integer;
  v_distinct_divisions integer;
  v_allocation_total numeric;
  v_created_allocations integer := 0;
  v_piece numeric;
  v_index integer := 0;
  v_division record;
begin
  if v_actor is null then raise exception 'Authentication required'; end if;
  if not public.crystal_is_supa_admin() then raise exception 'Only the active Supa Admin may reconcile a previously approved deposit'; end if;
  perform public.crystal_require_admin_mfa();
  if p_request_id is null or length(trim(coalesce(p_reconciliation_note,''))) < 20 then
    raise exception 'A deposit request and a detailed reconciliation note are required';
  end if;

  select * into v_deposit
  from public.deposit_requests
  where id=p_request_id
  for update;
  if not found then raise exception 'Deposit request not found'; end if;
  if lower(coalesce(v_deposit.status,'')) <> 'approved'
     or v_deposit.reviewed_by is null
     or v_deposit.reviewed_at is null then
    raise exception 'Only a previously reviewed and approved deposit can be reconciled';
  end if;
  if v_deposit.currency <> 'KES' or v_deposit.amount <= 0
     or v_deposit.amount <> round(v_deposit.amount,2) then
    raise exception 'Only valid KES deposits can be reconciled';
  end if;

  perform pg_advisory_xact_lock(hashtextextended(v_deposit.investor_id::text||':KES:withdrawal',0));

  if (select count(*) from public.investment_opportunities o
      where o.division in (
        'Energy & Petroleum','Agriculture & Agribusiness','Real Estate & Infrastructure',
        'Mining & Minerals','Shipping & Logistics','Technology & Innovation',
        'Global Markets & Securities','General Investments & Acquisitions'
      ) and o.status='Active' and o.currency='KES'
        and 'KES'=any(o.supported_currencies)
        and coalesce(trim(o.terms_version),'')<>''
        and coalesce(trim(o.risk_disclosure),'')<>'') <> 8 then
    raise exception 'All eight KES divisions must be active with terms and risk disclosures';
  end if;

  select h.annual_rate,h.day_count_basis into v_rate,v_basis
  from public.crystal_interest_rate_history h
  where h.effective_at<=now()
  order by h.effective_at desc limit 1;
  if v_rate is null or v_basis not in (360,365) then
    raise exception 'An effective annual interest rate is required before activating the reconciled allocation';
  end if;

  select l.amount,l.investor_id,l.currency
    into v_credit_amount,v_credit_investor,v_credit_currency
  from public.investor_ledger_entries l
  where l.source_type='Deposit' and l.source_id=p_request_id and l.entry_type='Credit'
  for update;
  v_credit_exists := found;
  if v_credit_exists and (
    v_credit_amount<>v_deposit.amount
    or v_credit_investor<>v_deposit.investor_id
    or v_credit_currency<>'KES'
  ) then
    raise exception 'A conflicting ledger credit exists; manual ledger reconciliation is required';
  end if;

  select count(*),count(distinct o.division),coalesce(sum(a.amount),0)
    into v_allocation_count,v_distinct_divisions,v_allocation_total
  from public.investment_allocations a
  join public.investment_opportunities o on o.id=a.opportunity_id
  where a.source_deposit_id=p_request_id;

  if v_allocation_count=0 then
    for v_division in
      select o.id,o.title,o.terms_version
      from public.investment_opportunities o
      where o.division in (
        'Energy & Petroleum','Agriculture & Agribusiness','Real Estate & Infrastructure',
        'Mining & Minerals','Shipping & Logistics','Technology & Innovation',
        'Global Markets & Securities','General Investments & Acquisitions'
      ) and o.status='Active' and o.currency='KES' and 'KES'=any(o.supported_currencies)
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
        v_deposit.investor_id,v_division.title,v_piece,'KES',v_rate,v_basis,
        v_division.terms_version,'active',now(),now(),v_actor,v_division.id,p_request_id
      );
      v_created_allocations:=v_created_allocations+1;
    end loop;
  elsif v_allocation_count<>8 or v_distinct_divisions<>8
     or abs(v_allocation_total-v_deposit.amount)>0.000001
     or exists (
       select 1 from public.investment_allocations a
       join public.investment_opportunities o on o.id=a.opportunity_id
       where a.source_deposit_id=p_request_id
         and (a.investor_id<>v_deposit.investor_id or a.currency<>'KES'
           or lower(a.status)<>'active' or o.status<>'Active')
     ) then
    raise exception 'Existing allocations for this approved deposit are incomplete or inconsistent; no financial changes were applied';
  end if;

  if not v_credit_exists then
    insert into public.investor_ledger_entries(
      investor_id,source_type,source_id,entry_type,amount,currency,effective_at,description,created_by
    ) values (
      v_deposit.investor_id,'Deposit',p_request_id,'Credit',v_deposit.amount,'KES',
      coalesce(v_deposit.reviewed_at,v_deposit.created_at,now()),
      'Audited reconciliation of a previously manually approved deposit; eight-division allocation verified',v_actor
    ) on conflict(source_type,source_id,entry_type) where source_id is not null do nothing;

    select l.amount,l.investor_id,l.currency
      into v_credit_amount,v_credit_investor,v_credit_currency
    from public.investor_ledger_entries l
    where l.source_type='Deposit' and l.source_id=p_request_id and l.entry_type='Credit';
    if not found or v_credit_amount<>v_deposit.amount
       or v_credit_investor<>v_deposit.investor_id or v_credit_currency<>'KES' then
      raise exception 'The deposit credit could not be verified after insertion';
    end if;
  end if;

  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values(v_actor,'approved_deposit_reconciled','deposit',p_request_id::text,
    jsonb_build_object(
      'amount',v_deposit.amount,'currency','KES','historically_approved_at',v_deposit.reviewed_at,
      'ledger_credit_already_existed',v_credit_exists,
      'new_allocations_created',v_created_allocations,
      'division_count',8,'reconciliation_note',left(trim(p_reconciliation_note),1000)
    ));

  return jsonb_build_object(
    'request_id',p_request_id,
    'ledger_credit','verified',
    'allocations','verified',
    'new_allocations_created',v_created_allocations,
    'amount',v_deposit.amount,
    'currency','KES'
  );
end;
$$;
revoke all on function public.admin_reconcile_approved_deposit_v2(uuid,text) from public,anon;
grant execute on function public.admin_reconcile_approved_deposit_v2(uuid,text) to authenticated;

-- Provider readiness is recorded only by trusted server-side deployment operations.
-- Automatic mode becomes selectable after the category's adapter is verified; manual
-- review remains mandatory. Internal eight-division allocation is always automatic.
create or replace function public.admin_get_transaction_processing_settings()
returns table(category text,automatic_enabled boolean,manual_enabled boolean,provider_ready boolean)
language plpgsql security definer set search_path=''
as $$ begin
  if not public.crystal_is_supa_admin() then raise exception 'Supa Admin permission required'; end if;
  return query
  select s.category,s.automatic_enabled,s.manual_enabled,
    (s.category='allocations' or exists(
      select 1 from public.crystal_provider_capabilities p
      where p.category=s.category and p.is_active=true
        and p.verified_at is not null and p.verified_at>now()-interval '24 hours'
    ))
  from public.crystal_transaction_processing_settings s
  order by s.category;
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
  select (p_category='allocations' or exists(
    select 1 from public.crystal_provider_capabilities p
    where p.category=p_category and p.is_active=true
      and p.verified_at is not null and p.verified_at>now()-interval '24 hours'
  )) into v_ready;
  if p_automatic_enabled and not v_ready then
    raise exception 'Automatic processing requires a deployed and recently verified provider adapter for this category';
  end if;
  insert into public.crystal_transaction_processing_settings(category,automatic_enabled,manual_enabled,updated_by,updated_at)
  values(p_category,p_automatic_enabled,true,(select auth.uid()),now())
  on conflict(category) do update set automatic_enabled=excluded.automatic_enabled,
    manual_enabled=true,updated_by=excluded.updated_by,updated_at=now();
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values((select auth.uid()),'transaction_processing_modes_changed','processing_setting',p_category,
    jsonb_build_object('automatic_enabled',p_automatic_enabled,'manual_enabled',true,'provider_ready',v_ready));
end $$;
revoke all on function public.admin_set_transaction_processing_modes(text,boolean,boolean) from public,anon;
grant execute on function public.admin_set_transaction_processing_modes(text,boolean,boolean) to authenticated;

commit;
