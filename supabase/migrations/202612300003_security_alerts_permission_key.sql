-- Add the security-alert module to the approved Junior Admin permission set.
begin;

create or replace function public.admin_update_junior_permissions(p_user_id uuid,p_permissions jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_previous jsonb;
  v_key text;
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required';
  end if;
  if not exists (
    select 1 from public.crystal_admin_memberships m
    where m.user_id=(select auth.uid()) and m.role='Supa Admin' and m.is_active=true
  ) then
    raise exception 'Only an active Supa Admin may change Junior Admin permissions';
  end if;
  if coalesce((select auth.jwt()->>'aal'),'aal1')<>'aal2' then
    raise exception 'Multi-factor authentication (AAL2) is required';
  end if;
  if p_permissions is null or jsonb_typeof(p_permissions)<>'object' then
    raise exception 'Permissions must be supplied as a JSON object';
  end if;

  for v_key in select key from jsonb_object_keys(p_permissions) as keys(key) loop
    if v_key not in (
      'overview','analytics','investors','kyc','deposit_approvals',
      'withdrawal_approvals','portfolio','opportunities','distributions',
      'referrals','team','website_content','platform_settings',
      'market_conditions','support','reports','admin_conversations',
      'system_health','security_alerts'
    ) then
      raise exception 'Unsupported Junior Admin permission: %',v_key;
    end if;
    if jsonb_typeof(p_permissions->v_key)<>'boolean' then
      raise exception 'Permission % must be true or false',v_key;
    end if;
  end loop;

  select m.permissions into v_previous
  from public.crystal_admin_memberships m
  where m.user_id=p_user_id and m.is_active=true and m.role='Junior Admin'
  for update;
  if not found then raise exception 'Active Junior Admin account not found'; end if;

  update public.crystal_admin_memberships
  set permissions=p_permissions,updated_at=now()
  where user_id=p_user_id and role='Junior Admin' and is_active=true;

  insert into public.crystal_admin_audit_log(actor_id,action,target_type,target_id,details)
  values(
    (select auth.uid()),
    'junior_admin_permissions_updated',
    'admin',
    p_user_id::text,
    jsonb_build_object('previous_permissions',coalesce(v_previous,'{}'::jsonb),'new_permissions',p_permissions)
  );
end;
$$;

revoke all on function public.admin_update_junior_permissions(uuid,jsonb) from public,anon;
grant execute on function public.admin_update_junior_permissions(uuid,jsonb) to authenticated;

commit;
