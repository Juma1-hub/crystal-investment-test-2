# Daily accrual scheduler setup

The daily earnings function is `supabase/functions/crystal-daily-accrual/index.ts`. It accepts only POST requests carrying the private `x-cron-secret` and calls the service-role-only `crystal_accrue_all_daily_earnings()` RPC.

## Configure secrets privately

1. Deploy the `crystal-daily-accrual` Edge Function.
2. In Supabase **Edge Functions → Secrets**, set `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` and a long random `CRON_SECRET`. Never put these values in frontend variables, Git or chat.
3. In Supabase Vault, create two secrets:
   - `crystal_supabase_url` = the project URL.
   - `crystal_cron_secret` = exactly the same random value used for the Edge Function `CRON_SECRET`.
4. Confirm `pg_cron` and `pg_net` are available and `cron.timezone` is UTC.
5. Review `202611250001_schedule_daily_accrual.sql` and run it once in the staging database. It creates one job at 22:05 UTC (01:05 East Africa Time), after the Kenya-local day has closed.
6. Run `supabase/verification/VERIFY_DAILY_ACCRUAL_SCHEDULE.sql` and inspect `cron.job` and recent `net._http_response` results.

The script does not replace or overwrite an existing job with the same name. Inspect any existing job before changing it. Apply to the live database only after the staging schedule and accrual results are verified and the user approves.
