-- CRYSTAL INVESTMENTS — enforce the legal/regulatory activation hold.
-- Corrective, forward-only migration. No investor or financial rows are modified.
-- Product divisions remain Draft until the required legal/regulatory approvals
-- have been obtained and a Supa Admin explicitly approves the disclosures.

begin;

do $$
begin
  if (select count(*) from public.investment_opportunities where division in (
    'Energy & Petroleum','Agriculture & Agribusiness','Real Estate & Infrastructure',
    'Mining & Minerals','Shipping & Logistics','Technology & Innovation',
    'Global Markets & Securities','General Investments & Acquisitions'
  )) <> 8 then
    raise exception 'Expected all eight canonical investment divisions before applying legal hold';
  end if;
end $$;

update public.investment_opportunities
set status='Draft',
    risk_disclosure=case
      when coalesce(risk_disclosure,'') like 'REVIEW_REQUIRED:%' then risk_disclosure
      else 'REVIEW_REQUIRED: ' ||
        coalesce(nullif(trim(risk_disclosure),''),'Supa Admin must enter and approve the transaction-specific risk disclosure') ||
        ' Supa Admin must approve the transaction-specific disclosure after legal/regulatory clearance.'
    end,
    updated_at=now()
where division in (
  'Energy & Petroleum','Agriculture & Agribusiness','Real Estate & Infrastructure',
  'Mining & Minerals','Shipping & Logistics','Technology & Innovation',
  'Global Markets & Securities','General Investments & Acquisitions'
);

update public.crystal_site_configuration
set config_value=coalesce(config_value,'{}'::jsonb) || jsonb_build_object('financial_operations_enabled',false),
    updated_at=now()
where config_key='platform_settings';

update public.crystal_transaction_processing_settings
set automatic_enabled=(category='allocations'),manual_enabled=true,updated_at=now();

insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
select null,'investment_division_deactivated_pending_legal_review','investment_opportunity',o.id::text,
       jsonb_build_object(
         'division',o.division,
         'status','Draft',
         'reason','Corrective legal hold: no activation was authorized; regulatory approval remains outstanding.'
       )
from public.investment_opportunities o
where o.division in (
  'Energy & Petroleum','Agriculture & Agribusiness','Real Estate & Infrastructure',
  'Mining & Minerals','Shipping & Logistics','Technology & Innovation',
  'Global Markets & Securities','General Investments & Acquisitions'
);

commit;
