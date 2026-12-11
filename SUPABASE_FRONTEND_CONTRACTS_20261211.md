# Supabase Frontend Contracts — CRYSTAL INVESTMENTS

All client calls use the authenticated Supabase browser client. No service-role key may be shipped to the browser. Financial writes must go through permission-checked RPCs or Edge Functions. RLS remains mandatory even when the frontend hides a control.

## Investor RPC contracts

- `investor_get_account_balances_v2()` → rows: `currency`, `available_balance`, `invested_capital`, `accumulated_interest`, `total_account_value`. Must subtract active withdrawal reservations from available balance.
- `investor_get_income_period_summary()` → rows: `currency`, `daily_interest`, `monthly_interest`, `annual_interest`, `latest_accrual_date`. Interest only; referral commission excluded.
- `investor_get_daily_income_summary()` and `investor_get_daily_income_history()` → immutable recorded accruals.
- `investor_get_support_unread_count()` → unread count.
- `investor_list_support_threads()` → investor-owned threads only.
- `investor_list_support_thread_messages(p_thread_id uuid)` → messages in an investor-owned thread only.
- `investor_mark_support_thread_read(p_thread_id uuid)`.
- `investor_create_support_thread(p_subject text, p_message text)`.
- `investor_send_support_message(p_thread_id uuid, p_message text)`.
- `investor_submit_deposit(...)` and `mpesa-stk-push` Edge Function → idempotent request/prompt initiation; no ledger credit until provider verification and review.
- `investor_submit_withdrawal_v2(p_amount numeric, p_currency text, p_destination jsonb)` → creates request and reserves funds atomically.

## Admin RPC contracts

- `crystal_admin_access()` → verified role and permission context.
- `admin_list_investor_profiles()` → permission-checked investor list; account financial details must be from secure aggregate RPC.
- `admin_get_platform_analytics()` → privileged platform snapshot aggregates.
- `admin_get_analytics_summary()` and `admin_get_daily_transaction_history(p_days integer)` → posted ledger totals separate from pending requests; dates in Kenya local time.
- `admin_list_security_alerts(p_status text)`, `admin_acknowledge_security_alert(p_alert_id uuid)`, and `admin_update_security_alert_status(p_alert_id uuid,p_status text)` → alert review; critical alerts also trigger Supa Admin email through backend delivery.
- `admin_review_financial_request_v2(p_request_type text,p_request_id uuid,p_status text,p_review_note text)`.
- `admin_reconcile_approved_deposit_v2(p_request_id uuid,p_reconciliation_note text)` → duplicate-safe ledger posting and 8 x 12.5% allocations.
- `admin_confirm_withdrawal_payout_manual(p_withdrawal_id uuid,p_provider_reference text,p_confirmation_note text)` → only after independently verified provider payout.
- `admin_cancel_approved_withdrawal(p_withdrawal_id uuid,p_reason text)` → only unpaid payout; release reservation.
- `admin_get_site_configuration(p_key text)`, `admin_save_site_configuration(p_key text,p_value jsonb)`, `crystal_get_public_site_configuration()`.
- `admin_get_transaction_processing_settings()`, `admin_set_transaction_processing_modes(...)`, `admin_get_system_health()`.
- `admin_set_global_interest_rate(p_annual_rate numeric,p_day_count_basis integer,p_effective_at timestamptz)` → Supa Admin only; immediate effective timestamp; no retroactive recalculation.
- `admin_list_memberships()`, `admin_set_membership(...)`, `admin_update_junior_permissions(...)`, `admin_remove_membership(...)` → server-side permission enforcement and audit.
- `admin_queue_notifications(p_title text,p_body text,p_audience text,p_recipient_ids uuid[])` → enqueue only; Edge Function handles provider delivery.
- `admin_list_notification_deliveries(p_limit integer)` → notification delivery history.
- `admin_list_audit_log_v2(p_limit integer)` → immutable audit events with sequence number, action, verified actor full name/email/phone, category, affected record, status and timestamp.

## Shared tables referenced by the frontend

`investor_profiles`, `deposit_requests`, `withdrawal_requests`, `investor_ledger_entries`, `investment_allocations`, `investment_daily_accruals`, `referral_relationships`, `referral_commissions`, `investor_documents`, `investment_opportunities`, `investment_distributions`, `crystal_branches`, `crystal_team_members`, `crystal_admin_audit_log`, `crystal_site_traffic_events`, `crystal_support_threads`, `crystal_support_thread_messages`, `crystal_admin_conversations`.

Table access must be constrained by RLS. The frontend must not select unrestricted financial rows across investors to calculate platform totals.
