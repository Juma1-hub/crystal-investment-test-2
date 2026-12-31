-- Fix admin support thread list type compatibility and guarantee zero-valued KES
-- balances for investors who have not yet made a deposit. Also provide
-- database-calculated investment-interest totals for daily, monthly and annual
-- periods. Referral commissions are not included in these interest totals.

CREATE OR REPLACE FUNCTION public.admin_list_support_threads()
RETURNS TABLE(
  id uuid, subject text, investor_name text, investor_email text, status text,
  unread_count bigint, last_message text, updated_at timestamptz
)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
BEGIN
  IF NOT public.crystal_admin_has_permission('support') THEN
    RAISE EXCEPTION 'Support permission required';
  END IF;
  RETURN QUERY
  SELECT t.id, t.subject,
    coalesce(nullif(p.full_name, ''), 'Investor')::text,
    coalesce(u.email::text, ''),
    t.status,
    (SELECT count(*) FROM public.crystal_support_thread_messages m
      WHERE m.thread_id=t.id AND m.sender_role='investor'
        AND m.read_by_admin_at IS NULL AND m.deleted_at IS NULL),
    (SELECT left(m.message,180) FROM public.crystal_support_thread_messages m
      WHERE m.thread_id=t.id AND m.deleted_at IS NULL
      ORDER BY m.created_at DESC LIMIT 1),
    t.updated_at
  FROM public.crystal_support_threads t
  LEFT JOIN public.investor_profiles p ON p.id=t.investor_id
  LEFT JOIN auth.users u ON u.id=t.investor_id
  ORDER BY t.updated_at DESC;
END;
$function$;
REVOKE ALL ON FUNCTION public.admin_list_support_threads() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_support_threads() TO authenticated;

CREATE OR REPLACE FUNCTION public.investor_get_account_balances_v2()
RETURNS TABLE(
  currency text, available_balance numeric, invested_capital numeric,
  accumulated_interest numeric, total_account_value numeric
)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  WITH currencies AS (
    SELECT 'KES'::text AS currency
    UNION SELECT l.currency FROM public.investor_ledger_entries l WHERE l.investor_id=(SELECT auth.uid())
    UNION SELECT a.currency FROM public.investment_allocations a WHERE a.investor_id=(SELECT auth.uid())
    UNION SELECT d.currency FROM public.investment_daily_accruals d WHERE d.investor_id=(SELECT auth.uid())
    UNION SELECT w.currency FROM public.withdrawal_requests w WHERE w.investor_id=(SELECT auth.uid())
  ), balances AS (
    SELECT c.currency,
      coalesce((SELECT sum(CASE WHEN l.entry_type='Credit' THEN l.amount ELSE -l.amount END)
        FROM public.investor_ledger_entries l
        WHERE l.investor_id=(SELECT auth.uid()) AND l.currency=c.currency),0)::numeric AS ledger_cash,
      coalesce((SELECT sum(a.amount) FROM public.investment_allocations a
        WHERE a.investor_id=(SELECT auth.uid()) AND a.currency=c.currency AND lower(a.status)='active'),0)::numeric AS principal,
      coalesce((SELECT sum(a.amount) FROM public.investment_allocations a
        WHERE a.investor_id=(SELECT auth.uid()) AND a.currency=c.currency
          AND lower(a.status) IN ('pending','approved','active')),0)::numeric AS reserved_allocations,
      coalesce((SELECT sum(greatest(d.amount-coalesce(d.redeemed_amount,0),0))
        FROM public.investment_daily_accruals d
        WHERE d.investor_id=(SELECT auth.uid()) AND d.currency=c.currency),0)::numeric AS interest,
      coalesce((SELECT sum(w.amount) FROM public.withdrawal_requests w
        WHERE w.investor_id=(SELECT auth.uid()) AND w.currency=c.currency
          AND lower(w.status) IN ('pending','submitted','under review','under_review','approved','processing')),0)::numeric AS reserved_withdrawals
    FROM currencies c
  )
  SELECT b.currency,
    b.ledger_cash-b.reserved_allocations-b.reserved_withdrawals+b.interest,
    b.principal,b.interest,b.ledger_cash+b.interest
  FROM balances b ORDER BY b.currency;
$function$;
REVOKE ALL ON FUNCTION public.investor_get_account_balances_v2() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.investor_get_account_balances_v2() TO authenticated;

CREATE OR REPLACE FUNCTION public.investor_get_income_period_summary()
RETURNS TABLE(
  currency text, daily_interest numeric, monthly_interest numeric,
  annual_interest numeric, latest_accrual_date date
)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_user_id uuid := (SELECT auth.uid());
  v_today date := (now() AT TIME ZONE 'Africa/Nairobi')::date;
  v_month_start date := date_trunc('month',(now() AT TIME ZONE 'Africa/Nairobi'))::date;
  v_year_start date := date_trunc('year',(now() AT TIME ZONE 'Africa/Nairobi'))::date;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  RETURN QUERY
  WITH currencies AS (
    SELECT 'KES'::text AS currency
    UNION SELECT d.currency FROM public.investment_daily_accruals d WHERE d.investor_id=v_user_id
  )
  SELECT c.currency,
    coalesce(sum(d.amount) FILTER (WHERE d.accrual_date=v_today),0)::numeric,
    coalesce(sum(d.amount) FILTER (WHERE d.accrual_date>=v_month_start AND d.accrual_date<=v_today),0)::numeric,
    coalesce(sum(d.amount) FILTER (WHERE d.accrual_date>=v_year_start AND d.accrual_date<=v_today),0)::numeric,
    max(d.accrual_date)
  FROM currencies c
  LEFT JOIN public.investment_daily_accruals d
    ON d.investor_id=v_user_id AND d.currency=c.currency
  GROUP BY c.currency ORDER BY c.currency;
END;
$function$;
REVOKE ALL ON FUNCTION public.investor_get_income_period_summary() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.investor_get_income_period_summary() TO authenticated;
