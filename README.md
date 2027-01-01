# CRYSTAL INVESTMENTS — Supabase-backed web application

This repository contains the active Next.js 15 / React 19 application, Supabase migrations, security controls, verification SQL, PWA assets and operational documentation. Older root-level prototype components are retained for traceability only; deploy the Next.js `app/` application, not those prototype files.

## Important

The source includes manual deposit approval with idempotent eight-division allocation, withdrawal approval/reservation, separately verified payout confirmation and cancellation. The full migration chain and Admin Dashboard service migrations are being validated on the isolated test project before any Production deployment. The second financial workflow migration adds a Supa Admin-only, Admin-PIN-protected, idempotent reconciliation action for deposits already marked approved, without changing their original approval fields. All eight divisions remain Draft with review-required disclosures until legal/regulatory approval is confirmed. Financial operations remain disabled; external payment automation remains gated. Do not use fresh-install SQL against an existing live database.

## Financial workflow additions in the continuation release

- New deposit requests can be manually approved with a verified Admin PIN; approval posts one KES ledger credit and creates eight equal active allocations in one transaction.
- New pending deposit approval atomically posts one KES ledger credit and creates eight equal active allocations in the same transaction. The separate reconciliation action is reserved for legacy approved deposits with missing or inconsistent posting records.
- Withdrawals are approved as reservations, then marked paid only by a separate manually verified payout action. Cancellation releases an unpaid reservation without posting a debit.
- Automatic internal allocation across the eight divisions is mandatory. External automatic deposits/withdrawals remain disabled until a trusted provider adapter is deployed and recently verified; manual review remains enabled.
- Apply the complete migration chain in timestamp order only to the isolated test project or a fresh staging database: 202611110001, 20261111000230, 202611110002, 202611110003, 2026111100035, 202611120004, 202611120005, 202611130006, 202611130008, 202611150001, 202611150002, 202611240001, 202611250001, 202611250002, 202611290001, 202611300001, 202612270001, 202612270002, 202612270003, 202612270004 and 202612270005, then 202612270006, 202612270007, 202612300001, 202612300002, 202612300003, 202612300004, 202612310001, 202612310002, 202612310003, 202612310004 and 202612310005, and 202612310006, and 202612310007, and 202612310008. The connected Production project still has zero recorded migrations and must not receive this chain until a separately reviewed deployment plan is approved.

## Main application

- `app/` — public website, registration, login, investor and admin routes.
- `components/` — investor portal and admin modules.
- `lib/supabase.ts` — browser Supabase client using only the publishable/anon key.
- `supabase/migrations/` — ordered migration history and the live security baseline. Migration versions are unique; the referral migration has a distinct timestamp so the Supabase CLI can order the chain.
- `supabase/verification/` — read-only post-deployment verification.
- `supabase/schedules/` — protected daily accrual scheduler setup and verification guide.
- `public/` — PWA manifest assets, service worker and offline page.
- `cloudflare/` — Auth rate-limit Worker, origin protection and executable tests.
- `STAGING-TEST-PLAN.md` — end-to-end acceptance plan for the protected test deployment.

## Setup

1. Install dependencies with `npm install`.
2. Configure `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` in the deployment environment.
3. Do not place a Supabase service-role key or payment-provider secret in any `NEXT_PUBLIC_` variable.
4. Configure Supabase Auth redirect URLs for the production domain.
5. Keep `CRYSTAL_SITE_PUBLISHED=false` in Production. For controlled testing, set it to `true` only in a Vercel Preview environment protected by Deployment Protection; do not expose the Preview URL publicly.
6. Configure the Cloudflare Worker and the same-origin Auth proxy using `cloudflare/README.md` before relying on edge rate limits.
7. Follow `LIVE-DATABASE-DEPLOYMENT.md` before applying any migration to the existing live database.
8. Use `STAGING-TEST-PLAN.md` to validate all investor/admin workflows on a database clone.
9. Run `npm run check:project-rules`, `npm run test:cloudflare-rate-limit` and `npm run build` before deploying the frontend.

## Current safeguards

- KES is the only currency offered for new accounts and transactions.
- Historical foreign-currency financial rows are not converted or deleted.
- Referral commission is limited to 20% of verified interest earnings.
- Manual and automatic processing settings are separate; manual review is always enabled and external payment automation remains provider-gated.
- Supabase Auth requests can be routed through the included Cloudflare edge rate-limit gateway; deploy and attach it to the domain before relying on the limits.
- Distribution payout completion requires verified payment confirmation and an idempotent ledger/audit post.
- KYC documents use a private Supabase Storage bucket; reviewers receive short-lived signed links.
- Team and branch records use PIN-protected RPCs and soft deactivation.
- Manual financial actions require administrator permissions and an unlocked Admin PIN; withdrawal payout is not marked paid until independently verified.
- The Production Supabase project was read-only inspected on 27 December 2026: its 24 public tables had RLS enabled and returned zero rows, with zero recorded migrations. A separate `CRYSTAL INVESTMENTS - TEST` project (`ecujdvkpgzefdhvknwrx`) has since been created; 35 migrations have been applied there and all 39 public tables have RLS enabled. One test Supa Admin/investor profile, a support conversation and a test interest-rate history row exist; deposit, withdrawal, allocation, accrual, ledger, earnings and referral transaction tables remain empty. All eight divisions remain Draft. Older notes about a KES 7 trillion deposit and KES 7 withdrawal are historical and must not be assumed to exist in Production; verify the exact target project and any backup before a rebuild.

See `LIVE-DATABASE-DEPLOYMENT.md` for the current read-only database findings, migration compatibility notes and safe rebuild workflow. See `PROJECT-RULES-CHECKLIST.md` for the project decision checklist and outstanding blockers.
