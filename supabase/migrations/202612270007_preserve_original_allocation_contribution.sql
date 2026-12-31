-- Preserve original contribution_amount while amount tracks current principal.
begin;
create or replace function public.crystal_sync_allocation_compat_columns()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_opportunity_id uuid;
  v_title text;
begin
  -- contribution_amount is the original contribution; amount is the current
  -- principal after any verified redemption. Synchronise only on INSERT.
  if tg_op = 'INSERT' then
    if new.amount is null then new.amount := new.contribution_amount; end if;
    if new.contribution_amount is null then new.contribution_amount := new.amount; end if;
  end if;

  if tg_op = 'INSERT' and new.opportunity_id is null then
    select o.id, o.title into v_opportunity_id, v_title
    from public.investment_opportunities o
    where o.division = new.project_name or o.title = new.project_name
    order by case when o.division = new.project_name then 0 else 1 end
    limit 1;
    if v_opportunity_id is null then
      raise exception 'Allocation must reference one of the eight approved investment divisions';
    end if;
    new.opportunity_id := v_opportunity_id;
    new.project_name := v_title;
  elsif tg_op = 'INSERT' and (new.project_name is null or btrim(new.project_name) = '') then
    select o.title into new.project_name
    from public.investment_opportunities o where o.id = new.opportunity_id;
  elsif tg_op = 'UPDATE' and new.opportunity_id is distinct from old.opportunity_id then
    select o.title into new.project_name
    from public.investment_opportunities o where o.id = new.opportunity_id;
  elsif tg_op = 'UPDATE' and new.project_name is distinct from old.project_name then
    select o.id, o.title into v_opportunity_id, v_title
    from public.investment_opportunities o
    where o.division = new.project_name or o.title = new.project_name
    order by case when o.division = new.project_name then 0 else 1 end
    limit 1;
    if v_opportunity_id is null then
      raise exception 'Allocation must reference one of the eight approved investment divisions';
    end if;
    new.opportunity_id := v_opportunity_id;
    new.project_name := v_title;
  end if;

  if new.amount is null or new.amount <= 0 then
    raise exception 'Allocation amount must be positive';
  end if;
  if new.contribution_amount is null then
    new.contribution_amount := new.amount;
  end if;
  if new.project_name is null or btrim(new.project_name) = '' then
    raise exception 'Allocation division is required';
  end if;
  return new;
end;
$$;


commit;
