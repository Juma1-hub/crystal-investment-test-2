# Supabase Edge Functions

## M-Pesa STK Push

Set `APP_ORIGIN` to the exact deployed frontend origin (for example, `https://your-domain.example`) to restrict browser CORS. The function manually validates the investor JWT through Supabase Auth.

Deploy:

```bash
supabase functions deploy mpesa-stk-push
supabase functions deploy mpesa-callback --no-verify-jwt
```

Configure secrets in the Supabase project (never in the browser or repository):

- `MPESA_ENV` — `sandbox` first; use `production` only after successful sandbox and live-provider approval.
- `MPESA_CONSUMER_KEY`
- `MPESA_CONSUMER_SECRET`
- `MPESA_SHORTCODE`
- `MPESA_PASSKEY`
- `MPESA_TRANSACTION_TYPE` — normally `CustomerPayBillOnline`; use the provider-approved type for the shortcode.
- `MPESA_CALLBACK_URL` — public HTTPS URL `https://<project-ref>.supabase.co/functions/v1/mpesa-callback`.

The STK function authenticates the investor's Supabase JWT, creates a pending KES deposit request through the authenticated RPC, and asks Daraja to send a prompt. It never credits an account.

The callback function is public because Safaricom must reach it. It does not trust callback payload alone: it queries Daraja for the CheckoutRequestID, compares the query result with callback metadata and the pending request, then records a provider verification event. It deliberately leaves the deposit pending; a verified payment is not automatically an approved deposit. The isolated test project has the complete financial workflow installed, but financial operations remain disabled and all eight divisions remain Draft pending legal/regulatory approval. Production has not received these migrations.

## Daily interest accrual

Deploy:

```bash
supabase functions deploy crystal-daily-accrual --no-verify-jwt
```

Set a long, random `CRON_SECRET` as a Supabase Edge Function secret. Schedule a POST request once daily at 22:05 UTC (01:05 in Kenya) to:

`https://<project-ref>.supabase.co/functions/v1/crystal-daily-accrual`

Send header `x-cron-secret: <your-secret>`. The function calls the service-role-only `crystal_accrue_all_daily_earnings()` RPC for the last completed Kenya-local day. Do not put the service-role key or cron secret in the frontend. Do not call the accrual RPC from an investor page.

## Deployment status — 27 December 2026

- The isolated test project `ecujdvkpgzefdhvknwrx` has the database migrations and private KYC bucket installed. `mpesa-stk-push`, `mpesa-callback` and `crystal-daily-accrual` are deployed there; required secrets and the exact `APP_ORIGIN` are not configured yet, and no daily accrual scheduler exists.
- Production Edge Functions, secrets, Storage and database configuration remain untouched.
- Deploy and sandbox-test functions only in the isolated test project first. Use test provider credentials; do not configure production payment secrets before legal/provider approvals.

## Not included / not activated

- No bank payout provider adapter is included.
- No automated deposit approval/ledger posting is enabled.
- Automatic distribution payout requires a separately deployed trusted payout adapter and a verified provider capability record.
- Manual distribution payout confirmation requires an administrator with the distribution permission and AAL2, plus independent provider-side verification.
