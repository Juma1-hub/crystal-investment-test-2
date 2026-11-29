# CRYSTAL INVESTMENTS — Frontend/backend integration contracts

Date: 28 November 2026

This document records database services expected by the updated frontend. **No SQL in this document has been applied to Supabase.** These contracts must be implemented in reviewed incremental migrations, tested against a staging clone, and explicitly approved before touching the existing database.

## Financial safety: withdrawal reservations

The investor withdrawal page calls:

- `investor_get_account_balances_v2()` — authenticated investor's currency, available balance, invested capital, accumulated interest and total account value. `available_balance` must subtract pending/approved/processing investment allocations and pending/submitted/under-review/approved/processing withdrawal reservations from ledger-backed unallocated cash plus unredeemed recorded interest.
- `investor_submit_withdrawal_v2(p_amount numeric, p_currency text, p_destination jsonb)` — validates KES, two-decimal precision, ownership, destination details, request-id idempotency, and sufficient available funds under a transaction/advisory lock; inserts a pending withdrawal request, which reserves the amount immediately.

Reservation lifecycle:
- pending / submitted / under-review / approved / processing: reserved;
- rejected / cancelled: reservation released automatically because these statuses are excluded from the reservation aggregate;
- paid: the payout-confirmation workflow posts the ledger debit exactly once after independent provider verification.

The existing migration `202611250001_complete_financial_review_and_payout_workflows.sql` was reviewed and its withdrawal calculation was corrected in the source archive to subtract active/pending allocations as well as withdrawal reservations. This correction and the versioned `investor_submit_withdrawal_v2` / `investor_get_account_balances_v2` wrappers are now present in the source migration. They have **not** been applied to the live database. The UI remains safely unavailable until the reviewed prerequisite migrations are applied and the v2 RPCs are verified in the target environment.

## Deposit amounts and M-Pesa STK Push

The deposit input accepts up to two decimal places for manual M-Pesa reference and bank-transfer requests. The Daraja STK Push Edge Function in this source package explicitly accepts positive whole-number KES amounts only. The frontend therefore rejects a fractional amount for the live STK prompt path with a clear explanation; it never rounds or silently changes the requested amount. On a confirmed successful prompt response, the investor sees: “Please enter your M-Pesa PIN on the prompt sent to your phone.”

## Analytics and site traffic

Frontend RPC contracts:

- `track_public_site_visit(p_path text, p_session_id text)` — records public page visits only; must validate/normalise paths and avoid collecting personal or financial data.
- `track_authenticated_sign_in()` — records an authenticated sign-in event for `auth.uid()`.
- Signup analytics must be recorded by a database-side `auth.users` trigger. Supabase `onAuthStateChange` does not emit a `SIGNED_UP` event, so the frontend does not attempt to infer registrations from auth-state events or submit client-forged signup counts.
- `admin_get_platform_analytics()` — Supa Admin / analytics-permission guarded aggregate returning: `site_traffic_today`, `unique_visitors_today`, `signups_today`, `signins_today`, `transactions_today`, `total_platform_balance_kes`, and optional `total_investor_account_value_kes`, `net_ledger_cash_kes`, `generated_at`.

The platform-balance definition must be agreed and audited in SQL. It must not be computed by downloading investor-level ledger rows into the browser. Do not label provider-held funds as reconciled cash unless provider statements have been reconciled.

Existing `admin_get_analytics_summary()` and `admin_get_daily_transaction_history(integer)` are retained as separate ledger-based views. The UI does not invent values when these or the new platform RPC are absent.

## Investor support chat

New tables expected:

- `crystal_support_threads`: one row per investor conversation, linked to `auth.users`, subject/status/timestamps.
- `crystal_support_thread_messages`: thread id, sender id, sender role, message body, created/edited/deleted timestamps, read metadata. Deletion must be soft-delete only.

Expected RPCs:
- `investor_list_support_threads()`
- `investor_create_support_thread(p_subject text, p_message text)`
- `investor_list_support_thread_messages(p_thread_id uuid)`
- `investor_send_support_message(p_thread_id uuid, p_message text)`
- `investor_mark_support_thread_read(p_thread_id uuid)`
- `investor_get_support_unread_count()`
- `admin_list_support_threads()`
- `admin_list_support_thread_messages(p_thread_id uuid)`
- `admin_send_support_reply(p_thread_id uuid, p_message text)`
- `admin_mark_support_thread_read(p_thread_id uuid)`
- `admin_update_support_thread_message(p_message_id uuid, p_message text)`
- `admin_soft_delete_support_thread_message(p_message_id uuid)`

Security requirements: investor functions may access only the caller's own threads; admin functions require `support` permission and enforce MFA for sensitive actions where appropriate; admin edit/delete must only affect messages sent by the current admin; delete is soft and audited; no client direct table writes. Enable Realtime for the message table only after RLS policies are verified. Both inboxes poll as a fallback and use Realtime events when available.

The existing `crystal_support_messages` table is retained as a legacy enquiry inbox and is not repurposed or overwritten.

## Web push notifications

Frontend configuration:
- `NEXT_PUBLIC_VAPID_PUBLIC_KEY` is the public VAPID key only.
- `VAPID_PRIVATE_KEY` and contact/subject details remain server-side only.

Expected RPCs:
- `investor_register_push_subscription(p_subscription jsonb)`
- `investor_remove_push_subscription(p_endpoint text)`
- `admin_send_general_notification(p_title text, p_body text, p_audience text)`

Expected backend components: a private push-subscription table with per-user ownership and RLS; a server-side/Edge Function sender using private VAPID credentials; an audited notification queue with delivery status and retry handling. Admin broadcast must be permission-checked and rate-limited. Only users with a saved, valid subscription receive pushes. The service worker displays push payloads and opens a safe same-origin path on click.

## Distribution workflow

Existing UI calls `admin_list_investment_distributions`, `admin_update_distribution_status`, and `admin_confirm_distribution_payout_manual`. The live investigation found these functions missing. The UI now distinguishes a missing backend service from an empty distribution list. The database functions must be installed and verified before approval or payout actions are enabled.

## Audit log

Do not use `admin_clear_activity_feed()` to clear the visible feed. The live function archives every unarchived row in `crystal_admin_audit_log`. The website's current Clear view action remains frontend-only. A reviewed database correction must revoke authenticated execution and preserve the audit table as immutable historical evidence. Do not archive or delete the existing 18 records as part of this work.
