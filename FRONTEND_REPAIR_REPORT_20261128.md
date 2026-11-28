# CRYSTAL INVESTMENTS — Frontend repair report

Date: 28 November 2026
Source: `CRYSTAL_INVESTMENTS_FULL_PROJECT_REPAIRED_20261126.zip`

## Changes made in this source copy

1. **Withdrawals**
   - Replaced the old success text with “Your withdrawal request is being processed.”
   - Investor withdrawal submission and balance displays now use versioned reservation-aware RPCs (`investor_submit_withdrawal_v2` and `investor_get_account_balances_v2`).
   - The submit button stays unavailable if the reservation-aware balance RPC is missing; the old live RPC must not be used as a fallback because it does not reserve funds.
   - Corrected the source migration's available-balance calculation to subtract pending/approved/active allocations and pending/under-review/approved/processing withdrawal reservations. Rejected/cancelled requests release the reservation; ledger debit remains separate until verified payout.

2. **Deposits / M-Pesa**
   - Deposit input now accepts up to two decimal places.
   - Manual M-Pesa reference and bank-transfer requests can use decimal amounts.
   - The Daraja STK Push integration accepts whole-number KES only. Fractional amounts are not rounded; the UI explains that a whole-number amount is required for an STK prompt.
   - On a confirmed successful prompt response, the investor sees the requested PIN instruction. Edge Function failures are translated into a useful message rather than exposing the generic invocation error.

3. **Junior Admin permissions**
   - Permissions editor is collapsed on initial load.
   - It opens only when the Supa Admin selects a Junior Admin and closes after successful save.
   - Duplicate permission rows were removed.

4. **Distributions**
   - Missing database RPC is now shown as a backend-not-installed state, not as an empty distribution list.

5. **Support messaging**
   - Added investor inbox and admin two-way chat interfaces.
   - Sent messages align right; received messages align left.
   - Admin can edit or soft-delete their own sent messages through protected RPCs; soft-deleted messages remain auditable.
   - Added unread-count badges, Realtime listeners and a 30-second fallback refresh.
   - Existing legacy enquiry inbox remains intact.

6. **Notifications**
   - Added investor device-notification settings.
   - Added Supa Admin general-notification composer.
   - Added service-worker push display and click handling.
   - Push delivery remains unavailable until VAPID configuration, subscription storage and server-side delivery functions are installed.

7. **Analytics / Supa Admin overview**
   - Added a secure analytics dashboard for traffic, unique visitors, sign-ups, sign-ins, daily transaction count and total platform balance.
   - Added the platform snapshot to the Supa Admin overview.
   - Added public page-visit and authenticated sign-in/signup tracking calls, ready for database RPCs.
   - Admin workspace refreshes on relevant Realtime table events when enabled, with a 30-second fallback.
   - Values are never fabricated; missing database services display explicit unavailable states.

## Database work still required

The live Supabase project has not been modified. The following new services are not yet present in the inspected live schema and must be designed, reviewed and installed later:

- `admin_get_platform_analytics`, `track_public_site_visit`, `track_authenticated_sign_in`, and authoritative signup tracking.
- Support thread/message tables and the investor/admin support RPCs listed in `FRONTEND_BACKEND_CONTRACTS_20261128.md`.
- Push subscription storage, VAPID server configuration, delivery queue/Edge Function, and the notification RPCs.
- Distribution RPCs already present in source migrations but missing from the inspected live database.
- Reservation-aware withdrawal v2 RPCs are present in source migration `202611250001`; they are not installed in live Supabase. The migration's prerequisite checks and financial reconciliation requirements still apply.
- The live audit-log function `admin_clear_activity_feed()` still requires a controlled database correction; frontend Clear view remains local-only.

## Validation performed

- 60/60 project-rule checks passed.
- 5/5 Cloudflare Worker tests passed.
- 109 TypeScript/TSX files passed TypeScript transpilation syntax parsing with zero syntax diagnostics.
- Service worker syntax check passed; project-rule script and Cloudflare tests passed.
- `npm install --no-audit --no-fund` timed out. A direct `tsc --noEmit` attempt could not resolve Next.js, React and Supabase types because dependencies were not installed. Therefore a dependency-backed `next build` and full type-check could not be completed in this environment. See `FRONTEND_BUILD_STATUS_20261128.md` for the exact validation record.
- No Supabase SQL was executed, no financial or audit records were changed, and no Vercel deployment was performed.

## Release instruction

Use a separate testing branch and protected Vercel Preview only. Do not deploy to Production. Do not apply the migrations to the existing live database until schema/history, backups, staging-clone testing and explicit approval are complete.
