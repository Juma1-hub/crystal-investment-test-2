# CRYSTAL INVESTMENTS — requirements traceability and frontend handoff
Date: 30 November 2026

This document records the requested product behavior against the active Next.js application and Supabase integration source. “Source wired” means the UI is connected to the intended Supabase table/RPC/Storage/Edge Function contract; it does not mean the remote SQL or Edge Function has already been deployed.

## Investor experience

| Requirement | Active source / contract | Handoff status |
|---|---|---|
| Investor registration, login, forgot password and reset password | `app/register`, `app/login`, `app/forgot-password`, `app/reset-password`; Supabase Auth | Source wired; Auth configuration and end-to-end test required |
| Referral code at registration | `app/register`; referral capture SQL migration | Source wired; DB function installation required |
| Investor dashboard with balances, capital, interest and daily income | `components/InvestorPortal`, `InvestorLiveOverview`, reservation-aware balance and daily-income RPCs | Source wired; RPC deployment required |
| Show zero when a genuinely empty account has no balance | `InvestorLiveOverview`; balance RPC | Source implemented; verify against deployed RPC |
| My investments and investment/division records | `InvestorInvestmentList`; investment allocation RPCs | Source wired |
| Deposits and deposit history | `InvestorPortal`; idempotent KES deposit RPC | Source wired; payment provider setup required for live STK prompt |
| M-Pesa prompt, manual reference and bank transfer options | Deposit UI and `mpesa-stk-push` / callback source | Manual-reference/bank review paths wired; Daraja credentials, callback deployment and sandbox verification remain |
| Withdrawal request reserves balance immediately | Withdrawal UI; `investor_submit_withdrawal_v2` contract | UI wired; reservation RPC must be installed and tested before enabling |
| Rejected/cancelled withdrawal releases reservation; payout only posts after independent verification | Financial workflow migrations and admin financial UI | SQL supplied; staging verification required |
| Statements, documentation and KYC | `InvestorStatement`, `InvestorKycUpload`; private Storage policies and KYC RPCs | Source wired; Storage policies/bucket must be installed and tested |
| Investor support inbox prominent with two-way chat/unread counts | `InvestorSupportInbox`; support RPCs and Realtime | Source wired; migration required |
| Device notifications and push registration | `InvestorNotificationSettings`, service worker, push RPCs | Source wired; VAPID keys and Edge Function deployment required; user permission is required by browser |
| PWA install prompt labelled DOWNLOAD APP and hidden in standalone mode | `PWAInstaller`, manifest and service worker | Source implemented; browser/device verification required |
| KES only for new transactions; preserve historic USD/GBP rows | Registration/deposit/withdrawal forms and KES enforcement migrations | Source and SQL supplied; staged database verification required |

## Administrator experience

The admin console source includes the requested sections: analytics, investors, Supa Admin controls, Junior Admins, KYC/compliance, opportunities, portfolio/investments, deposit approvals, withdrawal approvals, distributions, team/branches, reports/audit, website content, market conditions, platform settings, system health, interest rates, support inbox, admin conversations, referral programs and public-site controls. Visibility and authorization must still be enforced by the Supabase membership/permission functions and RLS, not only by the frontend.


| Requirement | Active source / contract | Handoff status |
|---|---|---|
| Supa Admin and Junior Admin membership management | `AdminRolesManager`, membership RPCs | Source wired; server-side RLS/MFA verification required |
| Junior Admin permission editor expands on selection and closes after save | `AdminRolesManager` | Source implemented; deployed RPC test required |
| Enforce permissions server-side, not only by hiding UI | Supabase membership/permission helpers and RLS migrations | SQL supplied; table-by-table staging audit required |
| Investor directory search by name/email and show name/email/phone | `AdminConsole` | Source implemented |
| Analytics: visits, unique visitors, signups, signins, transactions and platform balance | `AdminAnalyticsDashboard`, `AdminPlatformSnapshot`; secure analytics RPCs | Source wired; migration required |
| Daily transaction history and financial totals from posted ledger evidence | Analytics/financial summary RPCs | Source wired; DB verification required |
| Deposit review, reconciliation and eight equal division allocations | `AdminFinancialRequests`; deposit review/reconciliation RPCs | Source wired; staged idempotency test required |
| Withdrawal approvals, reservations, verified payout and cancellation | `AdminFinancialRequests`; financial workflow RPCs | Source wired; staged lifecycle test required |
| Distribution list, approval and separately verified payout | `AdminDistributionsManager`; distribution RPCs | Source wired; migration required |
| Support inbox and admin conversations with normal chat bubbles | `AdminSupportInbox`, `AdminSupportChat`, `AdminConversations` | Source wired; migration required |
| Support staff may edit/soft-delete own messages; audit retained | Admin support RPCs | SQL supplied; staging permission/audit tests required |
| Site content, branches, team, opportunities, KYC, referrals and market conditions | Corresponding admin components and RPCs | Source wired; SQL/RLS deployment and testing required |
| Processing controls and system health | `AdminProcessingControls`, `AdminSystemHealth` | Source wired; migration required |
| Admin password recovery | Recovery routes and Supabase Auth | Source implemented; end-to-end verification required |
| Clear activity view without deleting audit history | Frontend-only clear view; migration revokes dangerous clear/TRUNCATE access | Source/SQL supplied; verify grants in staging |

## Public website, branding and responsive UI

| Requirement | Active source / contract | Handoff status |
|---|---|---|
| Corporate website with the eight agreed business divisions | `app/page`, `app/divisions`, `HomeDivisionGrid`, `PublicInvestmentDivisions` | Source included; content/settings read through Supabase where managed |
| Category-specific imagery and scroll reveal behavior | `HomeDivisionGrid`, `ScrollReveal`, public page components and styles | Source included; visual review on desktop/mobile required |
| Colorful CRYSTAL identity and avoid the previously rejected dark-blue look | `BrandMark`, site styles and public layout | Source included; final visual approval remains yours |
| Responsive navigation, Home access and no duplicate sign-in/sign-up buttons after login | `SiteHeader`, `SiteFooter`, responsive styles | Source included; browser viewport test required |
| Remove “under development” and backend/setup messages from public/investor UI | Active page/components copy and project-rule check | Source check passes |
| Keep public publication gated until you approve | `middleware.ts`, `CRYSTAL_SITE_PUBLISHED` | Source included; keep production flag disabled until approval |

## Global project rules

- CRYSTAL INVESTMENTS remains separate from SUPA AI.
- Supabase is the authoritative store for investor, financial, admin, audit, operational and site-managed data. Active app source does not use browser storage for account/site data.
- Frontend browser client uses only the Supabase publishable/anon key. Service-role and provider secrets stay server-side.
- KES is the only currency for new transactions. Historical foreign-currency records are not rewritten.
- Approved deposits are internally allocated equally across the eight agreed divisions; shared project returns/losses remain contribution-proportionate.
- Referral commission is 20% of verified KES interest earnings only.
- New annual interest rates take effect at 00:00 Africa/Nairobi on the following calendar day. Database time is authoritative. Historical earnings are not rewritten.
- Withdrawal requests reserve available funds on submission; rejected/cancelled requests release the reservation; ledger debit and reduction of capital/earnings occur only after independently verified payout.
- No live migration, financial data modification or deployment has been performed as part of this package.

## Supabase handoff — what remains

The active frontend has 70 statically referenced RPC names; each has a matching SQL function definition in the included migration set. No frontend RPC name was unmatched during the source audit. The remaining work is database-side:

1. Review the live schema and migration history again; the existing project has no `supabase_migrations.schema_migrations` table, so do not create one or assume migration status.
2. Take a backup and use a staging clone of the existing database. Do not run `supabase/fresh-install/FRESH_DATABASE_INSTALL.sql` against the existing project.
3. Apply only the compatible incremental migrations in dependency order after preflight review. The 24/25/29/30 November migrations have strict schema/function prerequisites and must not be pasted blindly into the live SQL Editor.
4. Run the read-only verification SQL in `supabase/verification/` and the diagnostics. Check RLS, grants, `SECURITY DEFINER` functions, migration prerequisites and preservation of every existing financial/audit row.
5. Deploy and configure Supabase Edge Functions and secrets for M-Pesa, daily accrual and Web Push; configure the protected daily schedule and test providers in sandbox.
6. Run investor/admin end-to-end tests on staging, then the Vercel Preview production build. Production deployment requires separate approval.

## Validation performed in this source workspace

- Project rule checks: 67/67 passed.
- Cloudflare rate-limit tests: 5/5 passed.
- TypeScript/TSX syntax transpilation: 61 active app/component/lib files, zero syntax errors.
- Active frontend RPC-to-SQL function mapping: 70/70 matched.
- Active app browser-storage scan: no localStorage/sessionStorage/indexedDB references.
- Full Next.js production build and full semantic TypeScript check: not verified; dependency installation timed out in this environment.
- PostgreSQL parser/execution and staging migration tests: not run.
- No Supabase migrations or Edge Functions deployed; no live data changed.
