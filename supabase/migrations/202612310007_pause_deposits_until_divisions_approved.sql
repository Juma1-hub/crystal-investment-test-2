-- Do not accept investor deposit requests while the eight investment
-- divisions are Draft or carry unapproved REVIEW_REQUIRED disclosures.
-- This protects investors from sending funds before the platform is authorised
-- to allocate them. Existing historical requests are not changed.
CREATE OR REPLACE FUNCTION public.crystal_guard_deposit_request_divisions()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_ready_count integer;
BEGIN
  SELECT count(*) INTO v_ready_count
  FROM public.investment_opportunities o
  WHERE o.status='Active'
    AND o.currency='KES'
    AND coalesce(trim(o.terms_version),'')<>''
    AND coalesce(trim(o.risk_disclosure),'')<>''
    AND o.risk_disclosure NOT LIKE 'REVIEW_REQUIRED:%';

  IF v_ready_count<>8 THEN
    RAISE EXCEPTION 'Deposit requests are paused until all eight investment divisions and their transaction-specific risk disclosures are approved';
  END IF;
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.crystal_guard_deposit_request_divisions() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS crystal_guard_deposit_request_divisions ON public.deposit_requests;
CREATE TRIGGER crystal_guard_deposit_request_divisions
BEFORE INSERT ON public.deposit_requests
FOR EACH ROW
EXECUTE FUNCTION public.crystal_guard_deposit_request_divisions();
