-- Ensure the distribution list RPC returns text values matching its declared
-- table contract when joining auth.users.email (varchar).
CREATE OR REPLACE FUNCTION public.admin_list_investment_distributions()
RETURNS TABLE(
  id uuid, investor_name text, investor_email text, project_name text,
  amount numeric, currency text, distribution_date date, status text, description text
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
BEGIN
  IF NOT public.crystal_admin_has_permission('distributions') THEN
    RAISE EXCEPTION 'Distribution permission required';
  END IF;
  RETURN QUERY
  SELECT d.id,
    coalesce(p.full_name, 'Investor')::text,
    coalesce(u.email::text, ''),
    coalesce(a.project_name, 'Investment')::text,
    d.amount, d.currency, d.distribution_date, d.status, d.description
  FROM public.investment_distributions d
  LEFT JOIN public.investment_allocations a ON a.id=d.allocation_id
  LEFT JOIN public.investor_profiles p ON p.id=d.investor_id
  LEFT JOIN auth.users u ON u.id=d.investor_id
  ORDER BY d.distribution_date DESC, d.created_at DESC;
END;
$function$;
REVOKE ALL ON FUNCTION public.admin_list_investment_distributions() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_investment_distributions() TO authenticated;
