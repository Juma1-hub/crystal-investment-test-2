# CRYSTAL INVESTMENTS — database deployment and safety plan

## Source of truth

The active application is the Next.js project under `app/`, `components/` and `lib/`. Supabase is the only application backend. Do not deploy the older root-level prototype components.

The GitHub repair branch `audit/repair-crystal-backend` contains the current proposed fixes. Review its pull request before merging. It is not yet merged into `main`.

## Current deployment rules

- CRYSTAL INVESTMENTS remains separate from SUPA AI and TwinLink.
- The connected Supabase project is the intended CRYSTAL INVESTMENTS backend. Do not assume that an unlinked test project is available; only one Supabase project is currently visible through the connected account.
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
- Junior Admin permissions must be enforced by database functions and RLS, not only by hidden UI sections. Supa Admin-only sensitive actions require AAL2.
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

A read-only comparison was performed against the repository migrations.

1. The initial preflight in `202611240001_live_security_and_processing_controls.sql` has its required application tables and named columns present in the connected schema. Its references to several older helper functions later in the file are optional cleanup checks, not preflight blockers.
2. That security baseline creates the canonical provider-capability and transaction-processing tables, creates the MFA enforcement helper, and seeds the eight canonical investment divisions as Draft.
3. `202611250001_complete_financial_review_and_payout_workflows.sql` expects the eight divisions to exist before it runs. It can meet that prerequisite only after the preceding security baseline has seeded them.
4. `202611250002_approved_deposit_reconciliation_and_provider_gates.sql` depends on the provider-control schema and financial workflow introduced by the earlier migrations.
5. `202611290001_support_analytics_and_notifications.sql` expects both administrator membership tables to exist; this dual-table dependency must be understood before consolidation.
6. `202611300001_next_day_interest_rate_effective.sql` has been corrected on the repair branch so a saved rate is effective immediately at the server-side save timestamp. The legacy filename is retained to preserve migration ordering.
7. `202612270001_administrator_security_correction.sql` is a follow-on correction. It deliberately fails closed unless the permission-based financial security policies from migration 24 are already installed.

The repository migration chain is not recorded in Supabase migration history. Do not treat any migration as applied merely because its tables or functions exist. Do not run the entire historical chain from the beginning against the existing schema without a reconciled baseline plan.

## Required database rebuild workflow

1. Confirm the exact Supabase project ID and environment intended for this repository.
2. Produce and review a complete read-only inventory of schemas, tables, columns, constraints, indexes, RLS policies, function definitions/grants, Auth users, Storage buckets/policies, extensions, Vault secrets metadata and scheduled jobs. Never reveal secret values.
3. Preserve Supabase-managed Auth, Storage and platform infrastructure unless a separate explicit plan authorizes a particular change.
4. Build a migration baseline that matches the current frontend and the latest approved CRYSTAL business rules. Clearly distinguish application data from Supabase-managed infrastructure.
5. Test the complete migration sequence on a separate test Supabase project or an explicitly approved temporary database branch. Do not use the production project as the experimental environment.
6. Validate the eight-division allocation, KES-only transactions, immediate rate changes, intraday accrual segmentation, referral commission, withdrawal reservations, independent payout confirmation, administrator permissions, MFA, audit records, RLS isolation and idempotency.
7. Review all SECURITY DEFINER functions, grants and RLS policies. Resolve critical security findings and document intentional public functions such as the public contact enquiry endpoint.
8. Deploy Edge Functions only after the database schema they depend on is installed and verified. Keep M-Pesa in sandbox until provider credentials and callback tests are approved.
9. Configure and verify the protected daily accrual scheduler. The current schedule is 22:05 UTC (01:05 East Africa Time), after the Kenya-local day has closed.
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
- No separate test project is visible through the current Supabase connection. The temporary branch option was not created because it carries an estimated recurring charge and approval was not received.
- No Edge Functions are deployed.
- No Storage buckets are configured for private KYC documents.
- No daily accrual scheduler is configured.
- The current live legacy admin helpers/policies and SECURITY DEFINER grants need the reviewed security baseline and follow-on correction.
- The M-Pesa code has not yet been deployed or sandbox-tested.
- The latest GitHub repair branch has not been merged. Vercel's deployment status remains pending, and no successful production build has been confirmed.

Until the database migration sequence, security controls, provider setup and staging tests are complete, do not enable real-money financial operations or publish the site.
