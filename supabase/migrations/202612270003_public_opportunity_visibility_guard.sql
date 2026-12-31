-- CRYSTAL INVESTMENTS — expose only explicitly approved investment divisions publicly.
-- Draft and review-required opportunities must never be returned by anonymous RPCs.

begin;

create or replace function public.crystal_get_public_investment_divisions()
returns table(id uuid,title text,division text,summary text)
language sql stable security definer set search_path=''
as $$
  select o.id,o.title,o.division,o.summary
  from public.investment_opportunities o
  where o.status='Active'
    and coalesce(o.risk_disclosure,'') not like 'REVIEW_REQUIRED:%'
  order by case o.division
    when 'Energy & Petroleum' then 1 when 'Agriculture & Agribusiness' then 2
    when 'Real Estate & Infrastructure' then 3 when 'Mining & Minerals' then 4
    when 'Shipping & Logistics' then 5 when 'Technology & Innovation' then 6
    when 'Global Markets & Securities' then 7 when 'General Investments & Acquisitions' then 8 else 99 end;
$$;
revoke all on function public.crystal_get_public_investment_divisions() from public,anon,authenticated;
grant execute on function public.crystal_get_public_investment_divisions() to anon,authenticated;

create or replace function public.public_get_investment_divisions()
returns table(id uuid,title text,division text,summary text,description text,risk_disclosure text)
language sql stable security definer set search_path=''
as $$
  select o.id,o.title,o.division,o.summary,o.description,o.risk_disclosure
  from public.investment_opportunities o
  where o.division in (
    'Energy & Petroleum','Agriculture & Agribusiness','Real Estate & Infrastructure',
    'Mining & Minerals','Shipping & Logistics','Technology & Innovation',
    'Global Markets & Securities','General Investments & Acquisitions'
  )
    and o.status='Active'
    and coalesce(o.risk_disclosure,'') not like 'REVIEW_REQUIRED:%'
  order by array_position(array[
    'Energy & Petroleum','Agriculture & Agribusiness','Real Estate & Infrastructure',
    'Mining & Minerals','Shipping & Logistics','Technology & Innovation',
    'Global Markets & Securities','General Investments & Acquisitions'
  ]::text[],o.division);
$$;
revoke all on function public.public_get_investment_divisions() from public,anon,authenticated;
grant execute on function public.public_get_investment_divisions() to anon,authenticated;

commit;
