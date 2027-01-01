# CRYSTAL INVESTMENTS — project rules checklist

- [x] Separate from SUPA AI.
- [x] Latest 23 November 2026 archive used as the source tree.
- [x] Supabase remains the sole backend in the active app.
- [x] No browser-local financial storage introduced.
- [x] KES-only new-account and transaction UI.
- [x] Kenya default country and Kenyan phone validation.
- [x] Zero-balance investor overview displays KES 0.00 values.
- [x] Existing historical USD/GBP financial records are preserved and displayed in their original currency where available.
- [x] Referral calculation restricted to verified interest earnings only.
- [x] Annual rate save is effective at the exact server save timestamp; daily accrual function supports intraday rate splits and Kenya-local completed days.
- [x] Investor dashboard displays latest recorded daily income and cumulative recorded daily income.
- [x] Eight agreed investment divisions are seeded as Draft, KES-only, with `REVIEW_REQUIRED:` disclosures; activation and public visibility remain blocked pending legal/regulatory approval.
- [x] Admin opportunity status changes use a permission-checked, PIN-protected, audited RPC.
- [x] Clear view controls for admin activity, audit, inbox and conversations affect only frontend display; they do not delete database records.
- [x] Manual deposit approval atomically creates one ledger credit and eight equal division allocations.
- [x] New deposit requests are blocked until all eight divisions are Active with approved transaction-specific risk disclosures; the Draft legal hold cannot be bypassed through the deposit RPC.
- [x] Admin membership RLS limits direct reads to own membership or Supa Admin; legacy broad-admin activity/conversation RPCs are revoked from authenticated clients.
- [x] KES deposit and withdrawal submissions use idempotency keys; withdrawal submissions use ledger-backed available balance and reservation checks.
- [x] Withdrawal approval reserves funds; payout confirmation separately posts a debit after provider reference and independent evidence are recorded.
- [x] Admin role model uses `crystal_admin_memberships`; legacy helpers are compatibility wrappers in the migration.
- [x] Junior Admin access remains permission-based and enforced by database functions/RLS.
- [x] A database-verified 8-digit Admin PIN is required for sensitive admin actions.
- [x] Direct authenticated financial table writes are revoked by the incremental migration.
- [x] Manual and automatic modes are represented independently; manual is always enabled, eight-division allocation is automatic, and external payment automation is provider-gated.
- [x] Distribution approval is separated from payout confirmation.
- [x] Payout confirmation is idempotent and writes ledger/audit records in the same transaction.
- [x] No financial records are changed outside a reviewed migration/rebuild plan. The user has authorised disposable application test data to be discarded for a clean rebuild, but Supabase-managed Auth, Storage and platform infrastructure are not implicitly included.
- [x] The full 35-migration chain has been applied to the isolated `CRYSTAL INVESTMENTS - TEST` project (`ecujdvkpgzefdhvknwrx`); all 39 public tables have RLS enabled. Production remains untouched and has zero recorded migrations.
- [x] The connected Supabase project returned zero rows across its 24 public tables in the 27 December 2026 read-only inspection. Older notes about a KES 7 trillion deposit and KES 7 withdrawal are historical and must not be assumed to exist in this project.
- [x] Daraja STK Push initiation and callback verification Edge Function source is included; callback verification does not automatically approve or credit deposits.
- [ ] Daraja credentials, public callback URL and Edge Function deployment still need to be configured and sandbox-tested.
- [x] Daily investment accrual scheduler is active in the isolated test project at 22:05 UTC (01:05 EAT); first scheduled run must be checked after its scheduled time.
- [ ] Bank payout provider integration still requires approved provider details and deployment.
- [ ] Full production build/test must pass after dependencies are installed.

## Frontend repair pass — 28 November 2026

- [x] Investor withdrawal success copy updated; reservation-aware v2 RPC capability gate added.
- [x] Deposit UI accepts two-decimal amounts; fractional M-Pesa STK prompt requests are explained and never rounded.
- [x] Junior Admin permission matrix collapsed by default and after successful save.
- [x] Distribution screen distinguishes a missing RPC from a genuinely empty distribution list.
- [x] Investor/admin two-way support-chat UI added against documented future database RPCs; admin message edit and soft-delete controls included.
- [x] Investor device-notification settings, admin announcement composer and service-worker push handlers are connected; VAPID private keys are stored in Supabase Vault, the public key is set on protected Preview, and the push delivery Edge Function is deployed.
- [x] Analytics dashboard and Supa Admin overview request secure traffic, auth, transaction and platform-balance aggregates from documented database RPCs.
- [x] Admin overview refreshes on database change events where enabled, with a 30-second fallback.
- [x] Support-chat tables/RPCs, push subscription storage, protected push delivery, traffic tracking and consolidated platform analytics RPCs are installed on the isolated test project.
- [ ] No live SQL migration or deployment was performed during this frontend repair pass.


## Backend/security repair pass — 27 December 2026

- [x] Saved interest-rate changes use the exact server-side save timestamp; the previous next-day behavior has been corrected on the repair branch.
- [x] Added read-only verification for immediate rate activation and rate-history timestamps.
- [x] Added a fail-closed administrator correction migration that points legacy role helpers to `crystal_admin_memberships`, restricts administrator-conversation reads to the explicit permission, and revokes browser-role EXECUTE on the internal RLS event-trigger handler.
- [x] The administrator correction requires the permission-based financial security baseline to be installed first.
- [x] M-Pesa callback success now requires the Daraja query transaction ResultCode to match the callback result and verifies checkout/merchant references, amount, phone, KES currency and pending request state.
- [x] M-Pesa STK Push fails closed if the exact `APP_ORIGIN` is not configured or the request origin does not match.
- [x] Added regression checks for the administrator and M-Pesa security rules.
- [x] Database migrations were applied only to the isolated test project. Production received no database writes or migration deployments.
- [x] `mpesa-stk-push`, `mpesa-callback` and `crystal-daily-accrual` are deployed to the isolated test project only.
- [x] Daily accrual scheduler is installed and active; the daily accrual calculation and automatic eight-division allocation were validated in rollback-only tests. The first scheduled cron run and a real device push delivery still need end-to-end confirmation.
- [ ] Critical security-alert email delivery still requires an approved email provider and credentials; do not put provider secrets in chat or source control.
- [x] A separate Supabase test project has been created and is the only database used for migration testing.
- [x] Test database has no investor profiles, deposit/withdrawal requests, allocations, accruals, ledger entries, earnings, referral commissions, admin memberships or interest-rate history.
- [x] Financial operations are disabled; external payment automation is disabled; mandatory automatic allocation remains enabled for the future authorised approval workflow.
- [x] Private KYC Storage bucket exists on the test project; Production Storage remains unchanged.
