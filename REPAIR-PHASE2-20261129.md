# CRYSTAL INVESTMENTS — Repair Phase 2

Date: 29 November 2026
Source: `CRYSTAL_INVESTMENTS_COMPLETE_FRONTEND_REPAIR_20261129_BUILD_FIX.zip`

## Frontend corrections

- Investor balances now prefer a reservation-aware Supabase RPC, with a conservative legacy-RPC fallback that subtracts the investor's pending allocations and outstanding withdrawal reservations. A successfully empty account displays KES 0.00 rather than a fabricated estimate.
- Investor support inbox is surfaced near the top of the dashboard and in the dashboard navigation. It uses thread/message RPCs, unread counts, live refresh, and normal sent/received chat bubbles.
- Investor device notification settings request browser permission only after the investor chooses Enable notifications. If permission was already granted, the dashboard attempts to register the existing device subscription automatically.
- PWA installation banner uses the label `DOWNLOAD APP`, opens the native install prompt where supported, and is hidden when the website is running as an installed standalone app. Unsupported browsers receive browser-specific installation guidance.
- Admin support inbox and administrator conversations use chat-style sent/received alignment. Support staff can edit or soft-delete their own sent messages; actions are audited.
- Junior Admin permission editor remains collapsed until a Junior Admin is selected and closes after a successful save. The save path falls back to the existing audited `admin_set_membership` RPC only when the dedicated permission RPC is absent.
- Investor directory now supports search by full name or email and displays a row number, full name, email and phone number.
- Admin analytics and platform snapshot use Supabase RPCs for site visits, unique browser sessions, sign-ups, sign-ins, daily transactions and the consolidated KES platform balance. The snapshot refreshes from Realtime events and a 30-second fallback.
- Admin system-health and processing-control screens use the current active administrator membership model and refresh periodically.
- Administrator password recovery preserves the admin recovery route and returns the user to `/admin/login` after a successful password reset.
- User-facing failures are generic and actionable; raw database/provider error details are not displayed.
- Obsolete root-level duplicate TSX/CSS files were removed. Active app source contains no `localStorage`, `sessionStorage` or `indexedDB` use for site/account data. The service worker caches only public static assets and the offline page, never authenticated pages, API responses or financial data.

## New Supabase migration and Edge Function

Added `supabase/migrations/202611290001_support_analytics_and_notifications.sql`.

It prepares:

- Investor support threads/messages, RLS, RPCs, unread counters and Realtime publication.
- Administrator conversation-history RPC with sender IDs for chat alignment.
- Privacy-minimised site-traffic events, sign-up trigger events and sign-in events.
- Reservation-aware investor account-balance RPC using unredeemed earnings.
- Secure analytics RPCs for traffic, registrations, sign-ins, transaction counts, daily history and KES platform totals.
- Distribution listing, approval/cancellation and separately verified manual payout RPCs.
- Supa Admin processing settings and system-health RPCs.
- Push-subscription and general-announcement tables/RPCs.
- Revocation of application-role execution on the dangerous `admin_clear_activity_feed()` function, and revocation of authenticated `TRUNCATE` on the two legacy admin tables. The visible Clear view remains frontend-only.

Added `supabase/functions/crystal-send-push/index.ts` for Web Push delivery. It verifies the caller's Supa Admin membership and AAL2, uses the service role only inside the Edge Function, and disables expired subscriptions.

## Important platform constraints

- Browsers do not permit a website to silently grant notification permission. An investor must press **Enable notifications** and accept the browser prompt. Devices with permission already granted can be registered automatically.
- Native PWA installation is directly prompted on browsers that support `beforeinstallprompt`. iOS and unsupported browsers require the browser's Add to Home Screen/Install menu; a website cannot force a silent install.
- Web Push requires matching VAPID keys. Set `NEXT_PUBLIC_VAPID_PUBLIC_KEY` in Vercel Preview, and set `VAPID_PUBLIC_KEY`, `VAPID_PRIVATE_KEY` and `VAPID_SUBJECT` as Supabase Edge Function secrets. Never put the private key in frontend environment variables.
- The investor withdrawal submission button remains disabled until the complete reservation/review/verified-payout workflow is present. The existing `202611250001_complete_financial_review_and_payout_workflows.sql` migration is a separate dependency with strict preconditions and side effects that must be reviewed on a staging clone before it is applied. This phase does not bypass those safeguards.
- The M-Pesa STK Push route continues to reject fractional KES values rather than rounding them. Decimal deposits remain available through the supported manual-reference/bank routes.

## Validation

- Project-rule checks: 67/67 passed.
- Cloudflare rate-limit tests: 5/5 passed.
- TypeScript/TSX transpile syntax checks: 65 files checked; 0 syntax errors.
- SQL lexical check: dollar-quoted blocks and parentheses balanced.
- Full `next build` was not verified in this environment because `npm install` timed out. A Vercel Preview build is still required.

## Change-control status

- No Supabase migration was executed.
- No live database records, financial balances, allocations, withdrawals, deposits, ledger entries or audit records were modified.
- No Vercel environment variables or deployments were changed.
- This archive is a testing/source package, not a production-ready release.
