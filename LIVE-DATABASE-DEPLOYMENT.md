# CRYSTAL INVESTMENTS — database deployment and safety plan

## Source of truth

The active application is the Next.js project under `app/`, `components/` and `lib/`. Supabase is the only application backend. Do not deploy the older root-level prototype components.

The GitHub repair branch `audit/repair-crystal-backend` contains the current proposed fixes. Review its pull request before merging. It is not yet merged into `main`.

## Current deployment rules

- CRYSTAL INVESTMENTS remains separate from SUPA AI and TwinLink.
- Production remains the intended live CRYSTAL INVESTMENTS backend. A separate isolated test project has now been created in the same Supabase organization: `CRYSTAL INVESTMENTS - TEST`, project ID `ecujdvkpgzefdhvknwrx`, region EU North. All migration writes described below were applied only to this test project.
- The user has confirmed that current application test data may be discarded for a clean rebuild. This is permission to design a clean application-data rebuild, not permission to drop Supabase-managed Auth, Storage, extension, network, or other platform infrastructure.
- Do not reset schemas, drop tables, truncate data, delete Auth users, or replace storage configuration until a precise rebuild plan has been reviewed and explicitly approved.
- Do not apply the legacy initial-install migrations blindly. The connected database already contains a partially populated public schema and has no recorded migration history.
- Supabase is the sole authoritative backend. Do not use browser `localStorage` or `sessionStorage` for investor, financial, admin, market or settings records.
- New investor accounts and new financial transactions use KES only. Historical currencies, if any are found in another project or backup, must not be silently converted.
- The eight agreed divisions receive equal 12.5% allocations after the required controls and opportunities are active.
- Supa Admin controls the annual interest rate. A saved rate takes effect immediately at the server-side save timestamp. Daily accrual must split a completed Kenya-local day across rate changes using time-weighted segments; historical accruals are not rewritten.
- Referral commission is 20% of verified interest earnings only.
- Withdrawals reserve available funds on request. Approval retains the reservation; rejection/cancellation releases it. Ledger debit and capital/earnings reduction occur only after independently verified payout confirmation.
- Manual verification remains enabled for every transaction category. External automatic payment processing stays disabled until a trusted provider adapter, callback verification and idempotent posting have been deployed and tested.
- Junior Admin permissions must be enforced by database functions and RLS, not only by hidden UI sections. Supa Admin-only sensitive actions require a verified, session-bound 8-digit PIN.
- Never expose service-role keys, provider secrets, database passwords or credentials in browser code, Git or chat.
- Do not publish or open the site for live investment operations before the user's regulatory/legal confirmations.

## Read-only inspection of the connected Supabase project — 27 December 2026

The connected project was inspected without making database changes.

- Project name: `CRYSTAL INVESTMENTS`.
- PostgreSQL 17; project status reported healthy.
- Supabase migration history contains **zero recorded migrations**.
- There are **24 public application tables**; all 24 have RLS enabled.
- All 24 public tables returned zero rows at the time of inspection.
- Supabase Auth contained 3 users.
- No Edge Functions were deployed.
- No Storage buckets were configured.
- No scheduled `pg_cron` jobs were present; `pg_cron` was available but not installed.
- The schema contains both `admin_memberships` and `crystal_admin_memberships`, and legacy administrator helper functions still reference the former.
- Legacy financial RPCs are present. The current live `admin_review_financial_request()` does not implement the newer eight-division deposit approval and separately verified withdrawal payout workflow.
- The live schema accepts USD/GBP in several legacy currency constraints even though the current product rules are KES-only for new accounts and transactions.
- The live administrator-conversation SELECT policy uses broad `is_crystal_admin()` access instead of the explicit `admin_conversations` permission.
- The internal `rls_auto_enable()` event-trigger handler had EXECUTE grants to browser roles; the security advisor reported this as a public SECURITY DEFINER execution finding.
- The live Supa Admin helpers `crystal_is_admin()` and `crystal_is_supa_admin()` still query the legacy `admin_memberships` table.

These are observations from this connected project only. They do not prove that a separate project, backup or older environment contains no data. Confirm the target project and any required backup before a rebuild.

## Migration compatibility findings

The repository migrations were compared with the Production schema read-only, then the full chain was executed against the isolated test project. Several compatibility defects were found and corrected on the repair branch before the successful test application.

1. The original financial foundation created `investment_allocations` with `contribution_amount`, while later legacy RPC migrations expected `amount`, `project_name`, `annual_rate`, `day_count_basis` and `terms_reference`. A new additive compatibility migration `2026111100035_legacy_allocation_schema_compatibility.sql` synchronizes the fields and resolves legacy allocation inserts to one of the eight division records.
2. `202611130008_integrated_financial_controls.sql` originally collided with an interest-rate policy created by an earlier migration. The repair branch now drops the exact prior policy before recreating it.
3. `202611240001_live_security_and_processing_controls.sql` no longer attempts to alter the Supabase-managed `storage.objects` table's RLS setting. Supabase owns that table; the migration still creates the private KYC bucket and its object policies. The interest-rate function retains its optional timestamp default for RPC compatibility.
4. `202611250001_complete_financial_review_and_payout_workflows.sql` now keeps all eight divisions Draft and preserves the `REVIEW_REQUIRED:` disclosure marker. It no longer assumes that the user approved test-site activation. The later legal-hold migration also forces financial operations off and payment automation off.
5. `202611300001_next_day_interest_rate_effective.sql` has been corrected so a saved rate is effective immediately at the server-side save timestamp. The legacy filename is retained to preserve migration ordering.
6. `202612270001_administrator_security_correction.sql` fixes its DO block syntax, repoints legacy role helpers to `crystal_admin_memberships`, restricts admin-conversation reads to the explicit permission, and conditionally revokes browser EXECUTE on `rls_auto_enable()` when that legacy function exists.
7. Follow-on migrations `202612270003` and `202612270004` prevent public RPCs from exposing Draft divisions and revoke unsafe authenticated INSERT/DELETE/TRUNCATE grants on `investor_profiles`. `202612270005` preserves mandatory automatic equal allocations while external payment automation remains disabled. `202612270006` consolidates investor/admin read policies; `202612270007` preserves original allocation contributions after principal reductions.
8. Admin Dashboard migrations `202612300001` through `202612300004` add the protected snapshot, audit and notification history APIs, the private security-alert inbox, full platform-settings persistence, ledger-derived investor summaries, Junior Admin security-alert permissions, and public delivery of approved support/contact fields saved in the admin settings form.

The repository migration chain is recorded in Supabase migration history. Do not treat any migration as applied merely because its tables or functions exist. Do not run the entire historical chain from the beginning against the existing schema without a reconciled baseline plan.

## Isolated test project — 27 December 2026

- Project: `CRYSTAL INVESTMENTS - TEST`.
- Project ID: `ecujdvkpgzefdhvknwrx`; region EU North; status Active/healthy.
- The full migration chain has been applied and recorded: 35 migrations.
- 39 public application tables exist and all 39 have RLS enabled.
- The private `investor-documents` Storage bucket exists.
- All eight canonical divisions are `Draft` and retain `REVIEW_REQUIRED:` disclosures; both public investment-division RPCs currently return zero rows.
- `financial_operations_enabled=false`; external payment automation is disabled. Automatic eight-division allocation is enabled and was validated in a rollback-only approval test; real approvals remain blocked while the eight divisions are Draft and their disclosures are awaiting legal/regulatory approval.
- One test Auth user has an investor profile and active Supa Admin membership, one support conversation exists, and one test interest-rate history row exists. Deposit, withdrawal, allocation, accrual, ledger, earnings and referral commission transaction tables remain empty. New deposit requests are blocked until all eight divisions have approved terms and risk disclosures.
- One test Supa Admin/Auth identity has verified TOTP. Four Edge Functions (`mpesa-stk-push`, `mpesa-callback`, `crystal-daily-accrual`, `crystal-send-push`) are deployed. The active database-native daily accrual job is scheduled for 22:05 UTC (01:05 EAT); its first scheduled run is pending. Web-push VAPID private keys are stored in Vault, with the public key set only on protected Preview. M-Pesa provider secrets and exact `APP_ORIGIN` remain intentionally unconfigured.
- Admin Dashboard service migrations add the protected platform snapshot, audit history, notification queue history, security-alert inbox, expanded platform settings and ledger-derived investor account summary. Sensitive administrator audit events now automatically create protected security alerts. Critical-alert email delivery is not yet configured because no approved email provider credentials are available.
- Production was not modified.

## Required database rebuild workflow

1. Confirm the exact Supabase project ID and environment intended for this repository.
2. Produce and review a complete read-only inventory of schemas, tables, columns, constraints, indexes, RLS policies, function definitions/grants, Auth users, Storage buckets/policies, extensions, Vault secrets metadata and scheduled jobs. Never reveal secret values.
3. Preserve Supabase-managed Auth, Storage and platform infrastructure unless a separate explicit plan authorizes a particular change.
4. Build a migration baseline that matches the current frontend and the latest approved CRYSTAL business rules. Clearly distinguish application data from Supabase-managed infrastructure.
5. Test the complete migration sequence on `CRYSTAL INVESTMENTS - TEST` or a fresh isolated staging database. Do not use the Production project as the experimental environment.
6. Validate the eight-division allocation, KES-only transactions, immediate rate changes, intraday accrual segmentation, referral commission, withdrawal reservations, independent payout confirmation, administrator permissions, Admin PIN verification, audit records, RLS isolation and idempotency.
7. Review all SECURITY DEFINER functions, grants and RLS policies. Resolve critical security findings and document intentional public functions such as the public contact enquiry endpoint.
8. Deploy Edge Functions only after the database schema they depend on is installed and verified. Keep M-Pesa in sandbox until provider credentials and callback tests are approved.
9. Verify the active test-project daily accrual scheduler after its first 22:05 UTC (01:05 East Africa Time) run; do not copy it to Production without a reviewed deployment.
10. Run the frontend project-rule checks, Cloudflare rate-limit tests, TypeScript/build checks and end-to-end staging acceptance tests.
11. Present the exact production migration/rebuild plan and its effects for approval before any production database writes or resets.
12. Keep the public site unpublished until legal/regulatory confirmations and the user's separate publication approval.

## Edge Functions and provider setup

### M-Pesa STK Push

The STK Push Edge Function authenticates the investor JWT, creates a pending KES deposit request through the authenticated RPC, and asks Daraja to send the phone prompt. It does not credit an account.

Set `APP_ORIGIN` to the exact deployed frontend origin. The function now fails closed if that setting is absent or the request origin does not match.

### M-Pesa callback

The callback endpoint is public so Safaricom can reach it. It queries Daraja for the checkout transaction and requires the query transaction `ResultCode` to match the callback outcome before marking a pending KES request as provider-verified. It also checks checkout/merchant references, amount, receipt and phone against the pending request. A successful query request (`ResponseCode=0`) by itself is not proof of a successful payment.

Provider verification does not itself approve a deposit or post a ledger credit. The authorised financial approval workflow remains a separate step. No real provider secrets should be committed or pasted into chat.

### Daily accrual

Deploy `supabase/functions/crystal-daily-accrual` only after the database RPC exists. Store a long random `CRON_SECRET` and service-role key as private Edge Function secrets. The protected job runs at 22:05 UTC (01:05 Kenya time) and accrues the last completed Kenya-local day. Do not call the service-role accrual RPC from an investor browser.

### Withdrawals

No bank payout adapter is included. An approved withdrawal remains reserved and unpaid until an administrator independently verifies the external payout and records the provider reference and confirmation note. Only then should the database post the ledger debit.

## Current blockers

- No recorded Supabase migration history; a reconciled baseline is required.
- A separate test project now exists and contains the 35-migration baseline. Auth/MFA, admin RPC reads, support workflows, automatic allocation and daily accrual calculations have been checked; real investor financial workflows remain gated by Draft divisions, and device push delivery awaits a subscribed test device.
- The M-Pesa STK Push Edge Function is intentionally not configured: no MPESA provider secrets or exact allowed origin have been added. Web-push credentials are stored in Vault and the push delivery function is deployed only to the test project.
- The private `investor-documents` bucket is configured on the test project; Production Storage remains unchanged.
- The test-project daily accrual scheduler is active; the first scheduled run should be checked after 22:05 UTC.
- Production's legacy admin helpers/policies and SECURITY DEFINER grants still need the reviewed security baseline and follow-on correction.
- M-Pesa STK Push remains the deliberately deferred payment-provider integration; it has not been configured or sandbox-tested.
- The latest GitHub repair branch has not been merged. Vercel's deployment status remains pending, and no successful production build has been confirmed.

Until the database migration sequence, security controls, provider setup and staging tests are complete, do not enable real-money financial operations or publish the site.
