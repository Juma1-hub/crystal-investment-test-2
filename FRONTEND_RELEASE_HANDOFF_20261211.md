# CRYSTAL INVESTMENTS — Frontend GitHub handoff

**Release candidate:** 11 December 2026  
**Starting source:** Full testing project ZIP uploaded 9 December 2026  
**Design direction:** Option B — distinct executive Admin Panel and investor-friendly dashboard  
**Database safety:** No database changes, migrations, production writes, or deployments were performed while preparing this frontend package.

## What is included

- Complete Next.js application source, public routes, investor routes, admin routes, components, Supabase migration/source files, Cloudflare worker files, PWA assets, and operational documentation.
- The December 10 investor support unread-count/inbox polling repair is retained. The investor inbox does not attach the problematic `postgres_changes` callbacks; it refreshes on a 30-second interval.
- Distinct Admin and Investor workspace styling, while preserving the shared forest-green, sage and champagne identity.
- Public-site corporate palette refinements, skip-to-content link, accessible navigation toggle labels, reduced-motion handling, responsive touch targets, page-level loading UI, and friendly error/not-found pages.
- The agreed investor and admin frontend modules, including support, referrals, income summaries, notifications, financial approvals, distributions, roles, analytics, security alerts, system health, reports/audit, investor management and configurable site settings.
- A requirement/dependency matrix is provided below. Existing UI is not a claim that the required backend RPC, Edge Function, provider integration, or security policy is already installed.

## GitHub upload

1. Download and extract this ZIP.
2. Open the extracted `crystal-investment-test-2-main` folder.
3. Upload the **contents of that folder** to the root of the testing GitHub repository (not an extra nested folder).
4. Keep `.env.example`; do not upload `.env.local`, service-role keys, provider secrets, or any real environment file.
5. In the testing Vercel project, configure only the testing Supabase URL and publishable/anon key. Never paste secrets into GitHub or this chat.
6. Deploy to a protected Preview environment first. Do not point this frontend at Production while backend testing is in progress.

## Local setup

```bash
npm install
cp .env.example .env.local
# Set NEXT_PUBLIC_SUPABASE_URL and NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY in .env.local
npm run check:project-rules
npm run test:cloudflare-rate-limit
npm run build
```

The full Next.js build was **not verified in the preparation environment** because dependency installation could not complete (registry access timed out and the required Supabase package was not available in the offline npm cache). Run the commands above after GitHub/Vercel has a normal dependency-install environment.

## Agreed 24-feature frontend coverage

| # | Requirement | Frontend coverage in this package | Still required before it is operational |
|---|---|---|---|
| 1 | Investor support inbox | WhatsApp-style thread/message UI, unread badge and polling refresh | Support tables/RPCs, RLS and cross-account isolation in test DB |
| 2 | Referral programme | Referral code/link, referral records and commission history presentation | Verified 20% commission on referred investor interest only |
| 3 | Daily/monthly/annual interest | Period income presentation with referral commission separated | Authoritative daily/monthly/annual interest RPCs and historical accruals |
| 4 | Investor dashboard sections | Overview, investments, deposits, records, withdrawals, requests, documents, profile, transactions, referrals, support and notifications | Verify each page against deployed test contracts |
| 5 | Eight investment divisions | Public division cards and division detail content | Dynamic admin-managed content only if desired; no fake performance claims |
| 6 | Company contact settings | Admin settings form and public footer display | Secure settings table/RPCs and authorized write policy |
| 7 | Live platform snapshot | Admin snapshot component and loading/error states | Privileged aggregate RPCs returning verified metrics |
| 8 | Platform analytics | Traffic, activity, KES balance, financial summary and 7/30/90-day selector | Analytics RPCs, correct Kenya-local dates and ledger/request distinction |
| 9 | Security warning centre | Severity filters, event detail, acknowledge/investigate actions | Detection rules, persistent alerts, status RPCs and critical-email delivery |
| 10 | Investor management | Search, status filter, sorting, pagination and profile detail | Secure investor list and balance summary RPCs; permission tests |
| 11 | Deposit/withdrawal approvals | Request tables, approval/rejection/reversal and payout UI | Idempotent RPCs, reservation logic, evidence and audit tests |
| 12 | Notifications | Admin composer and investor notification centre/settings | Edge Function, push subscriptions, delivery history and RLS |
| 13 | Reports & audit | Audit list, filters/export and display-only Clear View | Complete immutable audit metadata and permission-checked read API |
| 14 | System health | Processing controls and health status interface | Health/processing RPCs, provider probes and job diagnostics |
| 15 | Global UX and service errors | Corporate responsive design, loading/empty/error states and friendly copy | Browser/device QA and service-specific error mapping |
| 16 | Eight-way automatic allocations | Allocation information/management interface | Atomic idempotent 12.5% allocation after verified deposit approval |
| 17 | Immediate interest-rate changes | Admin interest-rate controls and rate display | Immediate effective timestamp, segmented accrual and audit record |
| 18 | Automatic interest calculations | Investor income and earnings-history presentation | Daily accrual worker, scheduler, retry/idempotency and summary RPCs |
| 19 | Deposits and withdrawals | KES deposit methods and withdrawal request/reservation UI | M-Pesa/bank verification, reservation/release and independently verified payout |
| 20 | Ledger integrity | UI avoids browser-side balance fabrication and irreversible ledger actions | Append-only ledger, reconciliation, duplicate prevention and audit verification |
| 21 | Supa Admin/Junior Admin roles | Role management and permission-aware navigation | Server-side permission enforcement and RLS tests for every RPC/table |
| 22 | Existing platform functions | Existing auth, KYC, opportunities, portfolio, team/branches, market and content modules retained | Regression tests against test DB and provider configuration |
| 23 | Supabase source of truth | No localStorage/sessionStorage/IndexedDB financial/account source of truth | Verify all writes/reads and RLS in test project |
| 24 | Production-ready experience | Full source, design consistency, error/loading handling and responsive refinements | Successful dependency install, Next build, E2E, backend, security and deployment tests |

## Visual and accessibility notes

- Public site: modern corporate green/neutral/champagne palette.
- Investor: light, calm, account-focused layout.
- Admin: deeper forest navigation and denser operations workspace.
- Keyboard-visible focus, skip link, semantic navigation labels, 44px mobile navigation targets, and reduced-motion support have been included as frontend improvements.
- External photography/fonts currently use remote URLs. For final production optimization, consider moving approved image assets local and using `next/font` once the exact font package/build environment is confirmed.

## Validation actually performed

- Project rules script: **60/60 passed**.
- Cloudflare rate-limit tests: **5/5 passed**.
- TypeScript/TSX transpile syntax: **65 active `app/` and `components/` files checked; zero syntax diagnostics**.
- ZIP archive integrity: verified after packaging.
- Full `npm install`: attempted; registry request timed out.
- Offline install: not possible because `@supabase/supabase-js` is not cached.
- Full semantic typecheck, Next.js production build, browser/device E2E, live backend and payment-provider tests: **not run**.

## Non-negotiable next stage safeguards

- Confirm the Vercel Preview deployment points to the separate testing Supabase project before any backend testing.
- Never run experimental SQL, migrations, temporary writes, or integration tests against the production Supabase project.
- Do not add any secret to `NEXT_PUBLIC_` variables or GitHub.
- Keep the live production database unchanged until a separately reviewed, backed-up, approved release plan exists.
