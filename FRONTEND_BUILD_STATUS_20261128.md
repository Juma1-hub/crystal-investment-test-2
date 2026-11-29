# CRYSTAL INVESTMENTS — Frontend repair build status

Date: 28 November 2026

## Scope of this package

This package is a frontend/source integration update based on `CRYSTAL_INVESTMENTS_FULL_PROJECT_REPAIRED_20261126.zip`. It preserves the existing application and Supabase migration history. It does not modify a connected Supabase project and does not deploy to Vercel.

## Included frontend work

- Investor withdrawal success copy and reservation-aware RPC capability gate.
- Withdrawal balance display through `investor_get_account_balances_v2`; the UI does not fall back to the legacy non-reservation RPC.
- Deposit amount input supports integer and two-decimal values. Daraja STK Push is still whole-KES only; fractional amounts are not rounded. Manual-reference and bank-transfer routes retain two-decimal input.
- Junior Admin permissions editor starts collapsed, opens for a selected Junior Admin and closes after a successful save.
- Distribution UI reports missing backend functions distinctly from an empty result.
- Investor/admin support-chat interfaces, message alignment, unread indicators, edit and soft-delete RPC integration.
- Investor push-notification settings, Supa Admin announcement composer and service-worker push display/click handling.
- Analytics dashboard and Supa Admin platform snapshot wired to secure database RPC contracts.
- Public page-visit and authenticated sign-in tracking calls.

## Database integration still pending

The live Supabase project was inspected read-only. The new support-chat tables/RPCs, push-subscription storage and delivery service, site-traffic event tracking, platform analytics aggregate, and the missing live distribution/analytics functions are not installed in the inspected database. The frontend handles missing services without inventing values. The exact RPC/table contracts are in `FRONTEND_BACKEND_CONTRACTS_20261128.md`.

The live withdrawal functions are also not the reservation-aware v2 functions. The source migration contains the reservation-aware implementation, but it has preconditions and financial workflow changes. Do not apply it to the existing database until its migration prerequisites, backups, staging clone, and live schema are reviewed and the user explicitly approves.

The audit-log investigation found that the live `admin_clear_activity_feed()` function archives all unarchived rows in `crystal_admin_audit_log`. The frontend Clear view action is local-only. Do not execute the live function. Do not archive or delete the existing audit records.

## Validation actually completed in this environment

- `npm run check:project-rules`: **60/60 passed**.
- `npm run test:cloudflare-rate-limit`: **5/5 passed**.
- Node syntax check of `public/sw.js`: passed.
- TypeScript compiler `transpileModule` syntax parsing: **109 TypeScript/TSX source files parsed with zero syntax diagnostics**.
- A full `tsc --noEmit` could not complete because the project dependencies and React/Next type declarations were not installed.
- `npm install --no-audit --no-fund` timed out in this environment. Consequently, a dependency-backed Next.js production build and complete type-check have **not** been verified.

## Release status

**Not deployment-ready.** Use only a separate testing branch and protected Vercel Preview after a local dependency installation and successful production build. Do not deploy to Production. Do not apply database migrations from this package to the live project without the required review, staging, backup and explicit approval.

## Follow-up Vercel build-log correction — 29 November 2026

The user's Vercel log for commit `53a1032` reported a TypeScript error in `components/SiteTrafficTracker.tsx`: `AuthChangeEvent` has no `SIGNED_UP` member. Supabase Auth state-change events do not include `SIGNED_UP`. Removed the invalid comparison. Authenticated sign-in tracking remains on `SIGNED_IN`; authoritative registration counts must be captured by the database-side `auth.users` trigger described in `FRONTEND_BACKEND_CONTRACTS_20261128.md`, not inferred from a browser auth-state event.

Validation after this correction: project-rule checks **60/60 passed**; Cloudflare tests **5/5 passed**. A dependency-backed Next.js build could not be rerun because dependency installation timed out in this environment. Do not treat this follow-up ZIP as a verified production build until Vercel Preview completes successfully.
