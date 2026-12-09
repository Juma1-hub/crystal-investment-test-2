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

The callback function is public because Safaricom must reach it. It does not trust callback payload alone: it queries Daraja for the CheckoutRequestID, compares the query result with callback metadata and the pending request, then records a provider verification event. It deliberately leaves the deposit pending; the current live financial approval workflow remains paused until the unresolved historical ledger records are reconciled and the complete eight-division workflow is installed. A verified payment is not automatically an approved deposit.

## Daily interest accrual

Deploy:

```bash
supabase functions deploy crystal-daily-accrual --no-verify-jwt
```

Set a long, random `CRON_SECRET` as a Supabase Edge Function secret. Schedule a POST request once daily at 21:05 UTC (00:05 in Kenya) to:

`https://<project-ref>.supabase.co/functions/v1/crystal-daily-accrual`

Send header `x-cron-secret: <your-secret>`. The function calls the service-role-only `crystal_accrue_all_daily_earnings()` RPC for the last completed Kenya-local day. Do not put the service-role key or cron secret in the frontend. Do not call the accrual RPC from an investor page.

## Not included / not activated

- No bank payout provider adapter is included.
- No automated deposit approval/ledger posting is enabled.
- Automatic distribution payout requires a separately deployed trusted payout adapter and a verified provider capability record.
- Manual distribution payout confirmation requires an administrator with the distribution permission and AAL2, plus independent provider-side verification.


## Web push notifications

The investor dashboard requests notification permission only after the investor presses **Enable notifications**. Browsers do not permit websites to silently grant notification permission. Once permission is granted, the browser push subscription is saved through the investor-authenticated `investor_register_push_subscription` RPC.

Deploy the delivery function after applying the reviewed support/analytics/notifications migration to a staging database:

```bash
supabase functions deploy crystal-send-push
```

Configure the following as Supabase Edge Function secrets (not as `NEXT_PUBLIC_` values):

- `VAPID_PUBLIC_KEY` — public key matching the key configured in the website.
- `VAPID_PRIVATE_KEY` — private VAPID key; keep it secret.
- `VAPID_SUBJECT` — a `mailto:` contact or HTTPS origin.

Set `NEXT_PUBLIC_VAPID_PUBLIC_KEY` in the Vercel Preview environment to the matching public key. The notification sender requires an authenticated Supa Admin session with AAL2 MFA. It sends only to active subscriptions and disables expired subscriptions after provider 404/410 responses.

The function does not use browser storage for subscriptions or notification records.
