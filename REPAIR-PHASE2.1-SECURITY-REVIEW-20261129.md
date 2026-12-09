# CRYSTAL INVESTMENTS — Phase 2.1 Security Review

Date: 29 November 2026
Base package: `CRYSTAL_INVESTMENTS_COMPLETE_FRONTEND_REPAIR_20261129.zip`

## Change made

- Push delivery now atomically changes a notification from `queued` to `sending` before reading subscriptions or sending messages.
- A repeated invocation for the same notification ID cannot claim a row already marked `sending`, `sent`, `partial`, or `failed`; it receives a conflict response instead of sending duplicate pushes.
- If the subscription query fails after the claim, the notification is marked `failed` and the function returns a temporary-unavailability response.
- Added a project-rule regression check for the atomic claim.

## Validation performed

- Project-rule checks: 68/68 passed.
- Cloudflare rate-limit tests: 5/5 passed.
- TypeScript/TSX transpile syntax check: 61 active app files, 0 syntax errors.
- Push Edge Function TypeScript syntax check: passed.
- Full Next.js production build: not run; project dependencies are not installed in this review environment. A successful Preview build is still required.
- SQL migration execution: not run. SQL was reviewed statically only.

## Remaining items before production

1. **Public analytics integrity:** `track_public_site_visit(text,uuid)` is executable by anonymous callers and trusts a caller-supplied session UUID. Its 15-second duplicate check can be bypassed by generating new UUIDs. Traffic figures are therefore indicative only until event collection is moved behind a rate-limited server endpoint or otherwise hardened. Do not use these figures for financial, compliance, or security decisions.
2. **Notification recovery:** the atomic claim prevents replay duplicates. If the Edge Function process terminates unexpectedly after claiming a notification, its status may remain `sending`; an audited recovery/retry workflow should be added before relying on push delivery for critical notices.
3. **Migration staging:** apply/test the dependency chain on a disposable staging clone only, beginning with the live-security/processing prerequisites, then financial review/payout, approved-deposit reconciliation, and finally this support/analytics/notifications migration. Confirm each migration's exact preconditions and resulting schema before considering production.
4. **Live database history:** the existing project does not have the expected `supabase_migrations.schema_migrations` relation. Do not create a replacement history table or infer which migrations ran from filenames. Continue using read-only schema and function verification until the deployment history is established safely.
5. **Financial data protection:** no migration was executed and no live financial, investor, allocation, withdrawal, deposit, ledger, or audit records were changed.

## Change-control status

- Source-only change in this review package.
- No live Supabase changes.
- No Vercel settings or deployments changed.
- Not a production-ready release.
