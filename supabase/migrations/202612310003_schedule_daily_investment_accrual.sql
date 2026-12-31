-- Schedule the daily accrual engine in the isolated test project.
-- Runs at 22:05 UTC (01:05 Africa/Nairobi), processing the previous
-- completed Kenya-local day. The service-role claim is set only inside the
-- postgres-owned cron job; no service key or cron secret is exposed to clients.

CREATE EXTENSION IF NOT EXISTS pg_cron;

SELECT cron.schedule(
  'crystal-daily-investment-accrual',
  '5 22 * * *',
  $cron$
  DO $job$
  BEGIN
    PERFORM set_config('request.jwt.claim.role', 'service_role', true);
    PERFORM public.crystal_accrue_all_daily_earnings();
  END;
  $job$;
  $cron$
);
