-- Deposit approval must not treat a non-empty REVIEW_REQUIRED marker as an
-- approved transaction-specific risk disclosure. Keep the allocation workflow
-- fail-closed even if an opportunity's status is changed outside the normal UI.
DO $migration$
DECLARE
  v_definition text;
  v_old text := 'coalesce(trim(o.risk_disclosure),'''')<>''''';
  v_new text := 'coalesce(trim(o.risk_disclosure),'''')<>'''' and o.risk_disclosure not like ''REVIEW_REQUIRED:%''';
BEGIN
  SELECT pg_get_functiondef('public.admin_review_financial_request_v2(text,uuid,text,text)'::regprocedure)
  INTO v_definition;
  IF position(v_old IN v_definition)=0 THEN
    RAISE EXCEPTION 'Expected risk-disclosure guard was not found; aborting safe migration';
  END IF;
  v_definition := replace(v_definition,v_old,v_new);
  EXECUTE v_definition;
END;
$migration$;
