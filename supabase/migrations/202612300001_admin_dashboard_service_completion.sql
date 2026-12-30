-- CRYSTAL INVESTMENTS — Admin Dashboard service completion.
-- Additive only: no financial records, investor balances, payment settings or credentials are changed.
-- M-Pesa and all external payment integrations remain intentionally unconfigured.

begin;

-- Complete platform settings fields already exposed by the Admin UI.
create or replace function public.admin_get_site_configuration(p_key text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare v_value jsonb;
begin
  if p_key is null or p_key not in ('platform_settings','website_content') then
    raise exception 'Invalid configuration key';
  end if;
  if not public.crystal_admin_has_permission(
    case when p_key='website_content' then 'website_content' else 'platform_settings' end
  ) then
    raise exception 'AAL2 administrator permission for this configuration is required';
  end if;

  select c.config_value into v_value
  from public.crystal_site_configuration c where c.config_key=p_key;

  if p_key='platform_settings' then
    return jsonb_build_object(
      'contactEmail',coalesce(v_value->'contactEmail','""'::jsonb),
      'supportEmail',coalesce(v_value->'supportEmail','""'::jsonb),
      'contactPhone',coalesce(v_value->'contactPhone','""'::jsonb),
      'supportPhone',coalesce(v_value->'supportPhone','""'::jsonb),
      'headquarters',coalesce(v_value->'headquarters','"Kenya"'::jsonb),
      'physicalAddress',coalesce(v_value->'physicalAddress','""'::jsonb),
      'defaultCurrency','"KES"'::jsonb,
      'footerTagline',coalesce(v_value->'footerTagline','"Investing Today. Building Tomorrow."'::jsonb)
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

create or replace function public.admin_save_site_configuration(p_key text,p_value jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare v_key text;
begin
  if p_key is null or p_key not in ('platform_settings','website_content') then
    raise exception 'Invalid configuration key';
  end if;
  if p_key='platform_settings' and not public.crystal_admin_has_permission('platform_settings') then
    raise exception 'Platform settings permission and AAL2 are required';
  end if;
  if p_key='website_content' and not public.crystal_admin_has_permission('website_content') then
    raise exception 'Website content permission and AAL2 are required';
  end if;
  perform public.crystal_require_admin_mfa();
  if p_value is null or jsonb_typeof(p_value)<>'object' then
    raise exception 'Configuration must be a JSON object';
  end if;

  for v_key in select key from jsonb_object_keys(p_value) as keys(key) loop
    if (p_key='platform_settings' and v_key not in
      ('contactEmail','supportEmail','contactPhone','supportPhone','headquarters','physicalAddress','defaultCurrency','footerTagline'))
      or (p_key='website_content' and v_key not in
      ('homeEyebrow','homeDescription','aboutIntro','opportunitiesIntro')) then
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
  on conflict(config_key) do update
    set config_value=public.crystal_site_configuration.config_value||excluded.config_value,
        updated_by=excluded.updated_by,updated_at=now();

  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values((select auth.uid()),'site_configuration_saved',p_key,p_key,
    jsonb_build_object('fields',(select coalesce(jsonb_agg(key),'[]'::jsonb) from jsonb_object_keys(p_value) as keys(key))));
end;
$$;

-- A single Supa Admin snapshot RPC returns the counts the Overview actually displays.
create or replace function public.admin_get_platform_snapshot_v2()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare v_metrics jsonb;
begin
  if not public.crystal_is_supa_admin_v2() then
    raise exception 'Supa Admin access with MFA (AAL2) is required';
  end if;

  select to_jsonb(a) into v_metrics
  from public.admin_get_platform_analytics() a;

  return coalesce(v_metrics,'{}'::jsonb) || jsonb_build_object(
    'total_investors',(select count(*) from public.investor_profiles),
    'pending_kyc',(select count(*) from public.investor_documents where lower(status) in ('submitted','pending','under review','under_review')),
    'active_opportunities',(select count(*) from public.investment_opportunities where status='Active'),
    'allocation_records',(select count(*) from public.investment_allocations),
    'pending_deposits',(select count(*) from public.deposit_requests where lower(status) in ('pending','submitted','under review','under_review','processing')),
    'pending_withdrawals',(select count(*) from public.withdrawal_requests where lower(status) in ('pending','submitted','under review','under_review','processing'))
  );
end;
$$;

-- Reports/audit API matching the fields consumed by the dashboard.
create or replace function public.admin_list_audit_log_v2(p_limit integer default 500)
returns table(
  id uuid,
  action text,
  administrator_name text,
  administrator_email text,
  administrator_phone text,
  category text,
  affected_record text,
  status text,
  created_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare v_supa boolean;
begin
  if not public.crystal_admin_has_permission('reports') then
    raise exception 'Reports permission with MFA (AAL2) is required';
  end if;
  v_supa:=public.crystal_is_supa_admin_v2();

  return query
  select l.id,l.action,
    case when v_supa then coalesce(nullif(l.details->>'admin_name',''),u.email,'Administrator')
         else 'Administrator' end,
    case when v_supa then coalesce(nullif(l.details->>'email',''),u.email,'')
         else '' end,
    case when v_supa then coalesce(l.details->>'phone',p.phone,'')
         else '' end,
    coalesce(l.target_type,'Other'),
    coalesce(nullif(l.target_id,''),l.details->>'record_id',l.details->>'subject_admin_name',''),
    coalesce(l.details->>'status','Recorded'),
    l.created_at
  from public.crystal_admin_audit_log l
  left join auth.users u on u.id=l.actor_id
  left join public.investor_profiles p on p.id=l.actor_id
  where l.archived_at is null
  order by l.created_at desc
  limit greatest(1,least(coalesce(p_limit,500),1000));
end;
$$;

-- Notification history for the existing database queue; this does not send or integrate payments.
create or replace function public.admin_list_general_notifications(p_limit integer default 50)
returns table(
  id uuid,
  title text,
  audience text,
  recipient_count integer,
  status text,
  created_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.crystal_is_supa_admin_v2() then
    raise exception 'Supa Admin access with MFA (AAL2) is required';
  end if;
  return query
  select n.id,n.title,n.audience,n.queued_count,n.status,n.created_at
  from public.crystal_general_notifications n
  order by n.created_at desc
  limit greatest(1,least(coalesce(p_limit,50),200));
end;
$$;

-- Persisted security-alert inbox. No alert is fabricated or seeded.
create table if not exists public.crystal_admin_security_alerts(
  id uuid primary key default gen_random_uuid(),
  severity text not null check(severity in ('low','medium','high','critical')),
  category text not null,
  title text not null,
  description text,
  affected_user_id uuid references auth.users(id) on delete set null,
  status text not null default 'open' check(status in ('open','acknowledged','investigating','resolved')),
  created_at timestamptz not null default now(),
  acknowledged_at timestamptz,
  acknowledged_by uuid references auth.users(id) on delete set null,
  resolved_at timestamptz,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id) on delete set null
);
create index if not exists crystal_admin_security_alerts_status_created_idx
  on public.crystal_admin_security_alerts(status,created_at desc);
create index if not exists crystal_admin_security_alerts_severity_created_idx
  on public.crystal_admin_security_alerts(severity,created_at desc);
alter table public.crystal_admin_security_alerts enable row level security;
revoke all on public.crystal_admin_security_alerts from public,anon,authenticated;

create or replace function public.admin_list_security_alerts(p_status text default null)
returns table(
  id uuid,severity text,category text,title text,description text,
  affected_user_id uuid,created_at timestamptz,status text,acknowledged_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.crystal_admin_has_permission('security_alerts') then
    raise exception 'Security alerts permission with MFA (AAL2) is required';
  end if;
  if p_status is not null and p_status not in ('open','acknowledged','investigating','resolved') then
    raise exception 'Invalid security alert status filter';
  end if;
  return query
  select a.id,a.severity,a.category,a.title,a.description,a.affected_user_id,
    a.created_at,a.status,a.acknowledged_at
  from public.crystal_admin_security_alerts a
  where p_status is null or a.status=p_status
  order by case a.severity when 'critical' then 1 when 'high' then 2 when 'medium' then 3 else 4 end,
    a.created_at desc;
end;
$$;

create or replace function public.admin_acknowledge_security_alert(p_alert_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.crystal_admin_has_permission('security_alerts') then
    raise exception 'Security alerts permission with MFA (AAL2) is required';
  end if;
  update public.crystal_admin_security_alerts
  set status='acknowledged',acknowledged_at=coalesce(acknowledged_at,now()),
      acknowledged_by=(select auth.uid()),updated_by=(select auth.uid()),updated_at=now()
  where id=p_alert_id and status='open';
  if not found then raise exception 'Open security alert not found'; end if;
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values((select auth.uid()),'security_alert_acknowledged','security_alert',p_alert_id::text,'{}'::jsonb);
end;
$$;

create or replace function public.admin_update_security_alert_status(p_alert_id uuid,p_status text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.crystal_admin_has_permission('security_alerts') then
    raise exception 'Security alerts permission with MFA (AAL2) is required';
  end if;
  if p_status not in ('investigating','resolved') then
    raise exception 'Security alert status must be investigating or resolved';
  end if;
  update public.crystal_admin_security_alerts
  set status=p_status,
      acknowledged_at=case when p_status='investigating' then coalesce(acknowledged_at,now()) else acknowledged_at end,
      acknowledged_by=case when p_status='investigating' then coalesce(acknowledged_by,(select auth.uid())) else acknowledged_by end,
      resolved_at=case when p_status='resolved' then now() else null end,
      updated_by=(select auth.uid()),updated_at=now()
  where id=p_alert_id and status<>'resolved';
  if not found then raise exception 'Unresolved security alert not found'; end if;
  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values((select auth.uid()),'security_alert_status_changed','security_alert',p_alert_id::text,jsonb_build_object('status',p_status));
end;
$$;

-- Explicit ACLs: only authenticated sessions can invoke the admin RPCs; each RPC
-- performs its own role/permission/AAL2 check. The security-alert table stays private.
revoke all on function public.admin_get_platform_snapshot_v2() from public,anon;
grant execute on function public.admin_get_platform_snapshot_v2() to authenticated;
revoke all on function public.admin_list_audit_log_v2(integer) from public,anon;
grant execute on function public.admin_list_audit_log_v2(integer) to authenticated;
revoke all on function public.admin_list_general_notifications(integer) from public,anon;
grant execute on function public.admin_list_general_notifications(integer) to authenticated;
revoke all on function public.admin_list_security_alerts(text) from public,anon;
grant execute on function public.admin_list_security_alerts(text) to authenticated;
revoke all on function public.admin_acknowledge_security_alert(uuid) from public,anon;
grant execute on function public.admin_acknowledge_security_alert(uuid) to authenticated;
revoke all on function public.admin_update_security_alert_status(uuid,text) from public,anon;
grant execute on function public.admin_update_security_alert_status(uuid,text) to authenticated;

commit;
