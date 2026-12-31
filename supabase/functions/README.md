# Supabase Edge Functions

## M-Pesa STK Push — deliberately deferred

The `mpesa-stk-push` function remains in the isolated test project but is not configured for use in this phase. The investor deposit form disables STK Push and clearly explains that it will be integrated later. No `MPESA_*` credentials or live provider calls are configured.

When the next phase is approved, configure the exact `APP_ORIGIN`, sandbox Daraja credentials and public callback URL in the Supabase Edge Function Secrets panel. Never put provider credentials in browser variables, Git or chat. Sandbox callback tests must verify Daraja query results, amount, phone, currency, checkout/merchant references and idempotency before any live use. A verified callback must not automatically approve or credit a deposit.

## Daily investment interest accrual

The active scheduler is database-native `pg_cron`, not an HTTP Edge Function call.

- Job: `crystal-daily-investment-accrual`
- Schedule: `5 22 * * *` (22:05 UTC / 01:05 Africa/Nairobi)
- Runs as the trusted `postgres` cron role and sets the service-role JWT claim only within the scheduled command before calling `public.crystal_accrue_all_daily_earnings()`.
- Processes the previous completed Kenya-local day and is idempotent per allocation/day.
- The job is active in the isolated test project only. Production has not been modified.

See `supabase/schedules/README.md` for read-only verification queries. The first scheduled run should be checked after its next scheduled time.

The legacy `crystal-daily-accrual` Edge Function remains deployed as a protected fallback and is not the active scheduler. Do not expose service-role credentials or cron secrets in the frontend.

## Investor web-push notifications

The `crystal-send-push` Edge Function is deployed to the isolated test project with JWT verification enabled. It requires a verified Supa Admin session with AAL2, atomically claims a queued notification, sends to active device subscriptions, disables expired endpoints and writes delivered/failed counts back to the database.

- The VAPID public key is configured only as `NEXT_PUBLIC_VAPID_PUBLIC_KEY` on the protected Vercel Preview branch.
- VAPID private material and subject are stored in Supabase Vault.
- The service-role-only RPC `crystal_get_push_vapid_config()` exposes those values only to the trusted Edge Function.
- No push subscription has yet been registered from a test device, so a real device delivery has not been confirmed.

## Security-alert email

Sensitive administrator audit events now create protected security alerts automatically. Email delivery to the Supa Admin still requires an approved email provider (for example, a configured transactional email service) and its private credentials. Do not claim an alert email was sent until provider delivery is verified.

## Deployment scope

The isolated test project has 33 recorded migrations, 39 public tables with RLS enabled, and four deployed Edge Functions: `mpesa-stk-push`, `mpesa-callback`, `crystal-daily-accrual` and `crystal-send-push`. Production database, functions, secrets and Storage remain untouched.
