# CRYSTAL INVESTMENTS — Phase 2.2 correction

Date: 30 November 2026

## User-confirmed business-rule correction
- New annual interest rates take effect at 12:00 a.m. Kenya time on the following calendar day.
- The Admin Interest Rate screen now computes the next Kenya-local midnight for its request and reports the effective timestamp returned by Supabase.
- New migration `202611300001_next_day_interest_rate_effective.sql` makes the database clock authoritative. It ignores client-supplied effective timestamps, requires active Supa Admin membership and MFA, validates the rate/day-count basis, writes an audit event, and preserves all existing rate-history/accrual rows.
- Read-only verification: `supabase/verification/VERIFY_NEXT_DAY_INTEREST_RATE_20261130.sql`.

## Retained Phase 2.1 security correction
- The push Edge Function uses an atomic queued-to-sending claim, preventing concurrent/repeated invocations from sending the same queued announcement twice. A delivery interrupted after claim may remain in `sending`; it is intentionally not automatically retried because partial delivery cannot be safely replayed without per-device idempotency evidence.

## Supabase integration boundary
- Active application RPC calls were compared against all source migration function definitions: 70 frontend RPC names were found and every one has a matching SQL function definition somewhere in the migration set.
- Browser client uses the Supabase project URL and publishable/anon key only. No service-role key is referenced by active frontend source.
- Active app/components/lib contain no `localStorage`, `sessionStorage`, or `indexedDB` usage.
- The new support, analytics, notification and distribution RPCs are defined in `202611290001_support_analytics_and_notifications.sql`; the interest-rate correction follows them in migration order.
- The frontend is wired to Supabase RPC/table/Storage operations. Remaining work after this package is to validate and install the reviewed SQL migrations/functions and deploy the required Supabase Edge Functions/secrets/schedules, not to build another frontend.

## Not claimed complete
- Full Next.js production build and browser end-to-end tests still need to pass in the Vercel Preview environment.
- SQL must be tested in a staging clone of the current live database, in order, with preflight checks and backup. No migration has been applied to live Supabase.
- M-Pesa Daraja credentials/callback deployment, Web Push VAPID secrets, and daily accrual scheduler configuration remain external setup tasks.
- This is a prepared testing package; no production deployment or live data modification occurred.
