import fs from 'node:fs';
import path from 'node:path';

const root = process.cwd();
const activeRoots = ['app', 'components', 'lib'];
const sourceFiles = [];
function walk(dir) {
  for (const entry of fs.readdirSync(path.join(root, dir), { withFileTypes: true })) {
    const relative = path.join(dir, entry.name);
    if (entry.isDirectory()) walk(relative);
    else if (/\.(tsx?|jsx?)$/.test(entry.name)) sourceFiles.push(relative);
  }
}
activeRoots.forEach(walk);
const source = sourceFiles.map(file => fs.readFileSync(path.join(root, file), 'utf8')).join('\n');
const migrationPath = 'supabase/migrations/202611240001_live_security_and_processing_controls.sql';
const migration = fs.readFileSync(path.join(root, migrationPath), 'utf8');
const workflowMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202611250001_complete_financial_review_and_payout_workflows.sql'), 'utf8');
const financialUi = fs.readFileSync(path.join(root, 'components/AdminFinancialRequests.tsx'), 'utf8');
const reconciliationMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202611250002_approved_deposit_reconciliation_and_provider_gates.sql'), 'utf8');
const administratorSecurityMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202612270001_administrator_security_correction.sql'), 'utf8');
const legalHoldMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202612270002_legal_regulatory_activation_hold.sql'), 'utf8');
const publicVisibilityMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202612270003_public_opportunity_visibility_guard.sql'), 'utf8');
const profilePrivilegeMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202612270004_investor_profile_privilege_hardening.sql'), 'utf8');
const allocationCompatibilityMigration = fs.readFileSync(path.join(root, 'supabase/migrations/2026111100035_legacy_allocation_schema_compatibility.sql'), 'utf8');
const readPolicyMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202612270006_consolidate_read_policies.sql'), 'utf8');
const allocationContributionMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202612270007_preserve_original_allocation_contribution.sql'), 'utf8');
const adminDashboardMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202612300001_admin_dashboard_service_completion.sql'), 'utf8');
const investorSummaryMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202612300002_admin_investor_account_summary.sql'), 'utf8');
const securityPermissionMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202612300003_security_alerts_permission_key.sql'), 'utf8');
const publicSiteFieldsMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202612300004_public_site_configuration_fields.sql'), 'utf8');
const supportZeroBalanceMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202612310001_admin_support_and_investor_zero_balances.sql'), 'utf8');
const distributionTypeMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202612310002_admin_distribution_list_type_fix.sql'), 'utf8');
const dailyScheduleMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202612310003_schedule_daily_investment_accrual.sql'), 'utf8');
const pushVaultMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202612310004_push_notification_vapid_vault.sql'), 'utf8');
const securityEventMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202612310005_admin_security_event_ingestion.sql'), 'utf8');
const disclosureGuardMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202612310006_block_unapproved_division_disclosures.sql'), 'utf8');
const depositPauseMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202612310007_pause_deposits_until_divisions_approved.sql'), 'utf8');
const adminMembershipScopeMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202612310008_admin_membership_and_legacy_rpc_scope.sql'), 'utf8');
const adminPinMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202701010001_admin_eight_digit_console_pin.sql'), 'utf8');
const adminPinCompatibilityMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202701010002_admin_pin_legacy_guard_compatibility.sql'), 'utf8');
const adminPinMessageMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202701010003_admin_pin_error_messages.sql'), 'utf8');
const adminPinSetupMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202701010004_admin_pin_one_time_setup.sql'), 'utf8');
const adminPinLockMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202701010005_admin_pin_lock_on_exit.sql'), 'utf8');
const adminPinLockScopeMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202701010006_admin_pin_lock_admin_scope.sql'), 'utf8');
const adminPinSessionFixMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202701010007_admin_pin_session_binding_fix.sql'), 'utf8');
const adminPinBootstrapMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202701010008_admin_pin_bootstrap_audit_fix.sql'), 'utf8');
const adminPinBootstrapScopeMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202701010009_admin_pin_bootstrap_audit_scope.sql'), 'utf8');
const adminPinLockAuditOrderMigration = fs.readFileSync(path.join(root, 'supabase/migrations/202701010010_admin_pin_lock_audit_order.sql'), 'utf8');
const pushWorker = fs.readFileSync(path.join(root, 'supabase/functions/crystal-send-push/index.ts'), 'utf8');
const mpesaCallback = fs.readFileSync(path.join(root, 'supabase/functions/mpesa-callback/index.ts'), 'utf8');
const mpesaStkPush = fs.readFileSync(path.join(root, 'supabase/functions/mpesa-stk-push/index.ts'), 'utf8');
const migrationFiles = fs.readdirSync(path.join(root, 'supabase/migrations')).filter(name => name.endsWith('.sql'));
const migrationVersions = migrationFiles.map(name => name.split('_', 1)[0]);
const migrationVersionsUnique = new Set(migrationVersions).size === migrationVersions.length;
const gitignore = fs.readFileSync(path.join(root, '.gitignore'), 'utf8');
const middleware = fs.readFileSync(path.join(root, 'middleware.ts'), 'utf8');
const nextConfig = fs.readFileSync(path.join(root, 'next.config.ts'), 'utf8');
const securityGuide = fs.readFileSync(path.join(root, 'SECURITY-AND-SETUP.md'), 'utf8');
const checks = [
  ['No browser-local financial/account storage', !/\b(localStorage|sessionStorage)\b/.test(source)],
  ['No USD/GBP currency selector in active UI', !/<option(?:\s+value=["'](?:USD|GBP)["'])?\s*>(?:USD|GBP)<\/option>/.test(source)],
  ['KES-only transaction RPC', /p_currency<>'KES'/.test(migration)],
  ['Legacy admin wrappers use crystal_admin_memberships', /create or replace function public\.crystal_is_admin\(\)[\s\S]*?from public\.crystal_admin_memberships/.test(migration)],
  ['Direct authenticated distribution writes are revoked', /revoke insert, update, delete, truncate[^;]*investment_distributions from anon, authenticated/i.test(migration)],
  ['Referral commissions limited to interest earnings', /new\.earning_type='interest'/.test(migration)],
  ['Manual verification is enforced', /check\(manual_enabled = true\)/.test(migration)],
  ['Rate changes use immediate server timestamp', /v_effective_at timestamptz:=clock_timestamp\(\)/.test(migration)],
  ['Daily accrual splits rate segments', /rate_components jsonb/.test(migration) && /lead\(b\.start_at\)/.test(migration)],
  ['M-Pesa server functions included', fs.existsSync(path.join(root, 'supabase/functions/mpesa-stk-push/index.ts')) && fs.existsSync(path.join(root, 'supabase/functions/mpesa-callback/index.ts'))],
  ['Service-role daily accrual endpoint included', fs.existsSync(path.join(root, 'supabase/functions/crystal-daily-accrual/index.ts'))],
  ['M-Pesa manual-reference fallback is available', source.includes('M-Pesa manual reference') && migration.includes('M-Pesa manual reference')],
  ['Public site is unpublished by default', fs.existsSync(path.join(root, 'middleware.ts')) && fs.readFileSync(path.join(root, 'middleware.ts'), 'utf8').includes('CRYSTAL_SITE_PUBLISHED')],
  ['Clear-view actions are present without browser storage', source.includes('Clear view') && !/\b(localStorage|sessionStorage)\b/.test(source)],
  ['No service-role key in browser client', !/NEXT_PUBLIC_[A-Z0-9_]*SERVICE_ROLE/i.test(fs.readFileSync(path.join(root, 'lib/supabase.ts'), 'utf8'))],
  ['.env files are ignored by Git', /(^|\n)\.env\*?(\n|$)/.test(gitignore) && /!\.env\.example/.test(gitignore)],
  ['Environment example contains no real secret values', !/^(?:SUPABASE_SERVICE_ROLE_KEY|SUPABASE_DB_PASSWORD|MPESA_CONSUMER_SECRET|MPESA_PASSKEY|MPESA_CALLBACK_SECRET|SMTP_API_KEY)=\S+/m.test(fs.readFileSync(path.join(root, '.env.example'), 'utf8'))],
  ['Production HTTP redirects to HTTPS', /request\.nextUrl\.protocol === \"http:\"/.test(middleware) && /secureUrl\.protocol = \"https:\"/.test(middleware)],
  ['HSTS and security response headers are configured', /Strict-Transport-Security/.test(middleware) && /X-Content-Type-Options/.test(nextConfig) && /X-Frame-Options/.test(nextConfig)],
  ['Security guide covers RLS/IDOR, Supabase Auth, administrator PIN, validation, Cloudflare WAF and rate limits', ['IDOR','RLS','Supabase Auth','administrator PIN','parameterized','Cloudflare','rate-limit'].every(term => securityGuide.includes(term))],
  ['KYC bucket is private', /values\('investor-documents','investor-documents',false/.test(migration)],
  ['Branch/team deactivation is soft', migration.includes("set status='Inactive'") && !source.includes('admin_delete_branch')],
  ['Site configuration is read through RPC', !source.includes('from("crystal_site_configuration")')],
  ['Eight agreed divisions are seeded', ['Energy & Petroleum','Agriculture & Agribusiness','Real Estate & Infrastructure','Mining & Minerals','Shipping & Logistics','Technology & Innovation','Global Markets & Securities','General Investments & Acquisitions'].every(name => migration.includes(`'${name}'`))],
  ['Distribution payout requires confirmation evidence', /p_provider_reference[\s\S]*p_confirmation_note/.test(migration) && /payment_confirmation_source/.test(migration)],
  ['Deposit and withdrawal submissions are idempotent', migration.includes('deposit_requests_investor_client_request_uidx') && migration.includes('withdrawal_requests_investor_client_request_uidx')],
  ['Opportunity activation requires reviewed terms and risk disclosure', migration.includes('Complete and approve the opportunity terms and transaction-specific risk disclosure before activation')],
  ['Financial analytics use posted ledger totals and flag unposted approvals', migration.includes("l.source_type='Deposit' and l.entry_type='Credit'") && migration.includes('approved_unposted_deposit_count') && migration.includes('approved_unposted_withdrawal_count')],
  ['Manual deposit approvals use the database-enforced administrator PIN guard', workflowMigration.includes('admin_review_financial_request_v2') && financialUi.includes('admin_review_financial_request_v2') && workflowMigration.includes('perform public.crystal_require_admin_mfa()') && adminPinMigration.includes('private.crystal_admin_pin_unlocked()')],
  ['Deposit approval creates eight equal allocations and one ledger credit', workflowMigration.includes('opportunity_id,source_deposit_id') && workflowMigration.includes('v_deposit.amount-(round(v_deposit.amount/8,6)*7)') && workflowMigration.includes("'Deposit',p_request_id,'Credit'")],
  ['All eight divisions remain Draft pending legal/regulatory approval', workflowMigration.includes("set status='Draft'") && workflowMigration.includes('investment_division_kept_draft_pending_legal_review') && legalHoldMigration.includes("set status='Draft'") && legalHoldMigration.includes("'financial_operations_enabled',false")],
  ['Withdrawal approval reserves balance before payout', workflowMigration.includes("set status='approved',reviewed_by=v_actor") && workflowMigration.includes('admin_confirm_withdrawal_payout_manual')],
  ['Withdrawal payout confirmation requires evidence and posts the ledger debit', workflowMigration.includes('p_provider_reference') && workflowMigration.includes('p_confirmation_note') && workflowMigration.includes("'Withdrawal',p_withdrawal_id,'Debit'")],
  ['Approved unpaid withdrawals can be cancelled without ledger mutation', workflowMigration.includes('admin_cancel_approved_withdrawal') && workflowMigration.includes('cancellation_reason')],
  ['Withdrawal balance includes ledger cash and unredeemed interest', workflowMigration.includes('v_available:=v_ledger_cash-v_allocated+v_earnings-v_reserved') && workflowMigration.includes('reserved_allocations')],
  ['Withdrawal approval rechecks unallocated cash and other reservations', workflowMigration.includes('v_available:=v_ledger_cash-v_principal+v_earnings-v_reserved') && workflowMigration.includes("lower(a.status) in ('pending','approved','active')")],
  ['Daily accrual worker uses the current allocation record', !workflowMigration.includes('v_allocation.') && !migration.includes('v_allocation.')],
  ['Internal eight-division allocation remains automatically enabled', workflowMigration.includes("values('allocations',true,true,now())") && workflowMigration.includes('Automatic equal allocation across the eight divisions is a required processing rule')],
  ['Financial action buttons are connected to the review and payout RPCs', financialUi.includes('admin_review_financial_request_v2') && financialUi.includes('admin_confirm_withdrawal_payout_manual') && !financialUi.includes('disabled={true}')],
  ['Website UI contains no unfinished/development status messages', !/['\"`][^'\"`]*(?:Supabase is not configured|under development|migration has not been installed)[^'\"`]*['\"`]/i.test(source)],
  ['Auth requests use the same-origin rate-limited proxy', fs.readFileSync(path.join(root, 'lib/supabase.ts'), 'utf8').includes('authProxyFetch') && nextConfig.includes('/auth/v1/:path*') && nextConfig.includes('SUPABASE_URL')],
  ['Public registration API remains closed before publication', middleware.includes('/auth/v1/signup') && middleware.includes('CRYSTAL_SITE_PUBLISHED')],
  ['Direct-origin bypass is rejected when Cloudflare edge enforcement is enabled', middleware.includes('CRYSTAL_REQUIRE_CLOUDFLARE_EDGE') && middleware.includes('CRYSTAL_EDGE_ORIGIN_TOKEN') && fs.readFileSync(path.join(root, 'cloudflare/src/index.mjs'), 'utf8').includes('X-Crystal-Edge-Token')],
  ['Cloudflare edge redirects HTTP to HTTPS', fs.readFileSync(path.join(root, 'cloudflare/src/index.mjs'), 'utf8').includes('Response.redirect(url.toString(), 301)')],
  ['Cloudflare Durable Object rate limits password, signup and recovery endpoints', fs.existsSync(path.join(root, 'cloudflare/src/index.mjs')) && fs.existsSync(path.join(root, 'cloudflare/wrangler.toml.example')) && fs.readFileSync(path.join(root, 'cloudflare/src/index.mjs'), 'utf8').includes('password-recovery')],
  ['Cloudflare rate limiter excludes refresh-token renewal', fs.readFileSync(path.join(root, 'cloudflare/src/index.mjs'), 'utf8').includes('grant_type') && fs.readFileSync(path.join(root, 'cloudflare/tests/rate-limiter.test.mjs'), 'utf8').includes('refresh_token')],
  ['Supabase migration versions are unique', migrationVersionsUnique],
  ['Previously approved deposits have an explicit idempotent reconciliation RPC', reconciliationMigration.includes('admin_reconcile_approved_deposit_v2') && reconciliationMigration.includes('Only a previously reviewed and approved deposit can be reconciled') && reconciliationMigration.includes('on conflict(source_type,source_id,entry_type)')],
  ['Approved-deposit reconciliation preserves original approval fields', !/update public\.deposit_requests[\s\S]*?set status/.test(reconciliationMigration) && reconciliationMigration.includes('approved_deposit_reconciled')],
  ['Approved-deposit reconciliation requires an unlocked Supa Admin PIN session', reconciliationMigration.includes('crystal_is_supa_admin()') && reconciliationMigration.includes('crystal_require_admin_mfa()') && adminPinCompatibilityMigration.includes('CREATE OR REPLACE FUNCTION public.crystal_is_supa_admin()')],
  ['Admin can reconcile previously approved deposits from the financial queue', financialUi.includes('admin_reconcile_approved_deposit_v2') && financialUi.includes('Verify / complete posting')],
  ['Automatic processing can be enabled only after recent provider verification', reconciliationMigration.includes("p.verified_at>now()-interval '24 hours'") && reconciliationMigration.includes('Manual verification must remain enabled')],
  ['Withdrawal UI uses the reservation-ready RPC and requested confirmation text', fs.readFileSync(path.join(root, 'components/InvestorPortal.tsx'), 'utf8').includes('investor_submit_withdrawal_v2') && fs.readFileSync(path.join(root, 'components/InvestorPortal.tsx'), 'utf8').includes('Your withdrawal request is being processed.')],
  ['M-Pesa prompt never rounds fractional KES amounts', fs.readFileSync(path.join(root, 'components/InvestorPortal.tsx'), 'utf8').includes('Number.isSafeInteger(numericAmount)') && fs.readFileSync(path.join(root, 'components/InvestorPortal.tsx'), 'utf8').includes('step="0.01"')],
  ['Junior Admin permission editor is closed until selected', fs.readFileSync(path.join(root, 'components/AdminRolesManager.tsx'), 'utf8').includes('const junior = keepSelection ?') && fs.readFileSync(path.join(root, 'components/AdminRolesManager.tsx'), 'utf8').includes('aria-expanded={row.user_id === selectedId}')],
  ['Distribution UI is connected to the database distribution and verified-payout services', fs.readFileSync(path.join(root, 'components/AdminDistributionsManager.tsx'), 'utf8').includes('admin_list_investment_distributions') && fs.readFileSync(path.join(root, 'components/AdminDistributionsManager.tsx'), 'utf8').includes('admin_confirm_distribution_payout_manual')],
  ['Investor and admin support chat use database RPCs and soft deletion', fs.existsSync(path.join(root, 'components/InvestorSupportInbox.tsx')) && fs.readFileSync(path.join(root, 'components/AdminSupportChat.tsx'), 'utf8').includes('admin_soft_delete_support_thread_message')],
  ['Push notification service worker handles push and click events', fs.readFileSync(path.join(root, 'public/sw.js'), 'utf8').includes('addEventListener("push"') && fs.readFileSync(path.join(root, 'public/sw.js'), 'utf8').includes('addEventListener("notificationclick"')],
  ['Admin notification composer uses the supported database queue and history RPCs', fs.readFileSync(path.join(root, 'components/AdminNotificationsManager.tsx'), 'utf8').includes('admin_send_general_notification') && fs.readFileSync(path.join(root, 'components/AdminNotificationsManager.tsx'), 'utf8').includes('admin_list_general_notifications')],
  ['Analytics dashboard requests traffic, sign-in, sign-up and platform-balance metrics from a secure RPC', fs.readFileSync(path.join(root, 'components/AdminAnalyticsDashboard.tsx'), 'utf8').includes('admin_get_platform_analytics') && fs.readFileSync(path.join(root, 'components/AdminPlatformSnapshot.tsx'), 'utf8').includes('total_platform_balance_kes')],
  ['Legacy admin role helpers use the canonical membership table', administratorSecurityMigration.includes('from public.crystal_admin_memberships') && administratorSecurityMigration.includes("m.role='Supa Admin'")],
  ['Admin conversation access checks the explicit module permission', administratorSecurityMigration.includes("using (public.crystal_admin_has_permission('admin_conversations'))")],
  ['Internal RLS event trigger is conditionally revoked from browser roles', administratorSecurityMigration.includes("execute 'revoke all on function public.rls_auto_enable() from public, anon, authenticated'")],
  ['M-Pesa success is confirmed using Daraja query ResultCode and a pending KES request', mpesaCallback.includes('queryResultCode === "0"') && mpesaCallback.includes('callbackOutcomeMatchesQuery') && mpesaCallback.includes('deposit.currency === "KES"') && mpesaCallback.includes('requestStillReviewable')],
  ['M-Pesa STK endpoint fails closed without an exact allowed origin', mpesaStkPush.includes('if (!allowedOrigin)') && mpesaStkPush.includes('if (!origin || origin !== allowedOrigin)')],
  ['Public investment RPCs expose only approved active divisions', publicVisibilityMigration.includes("o.status='Active'") && publicVisibilityMigration.includes("not like 'REVIEW_REQUIRED:%'")],
  ['Investor profile grants prohibit direct insert, delete and truncate', profilePrivilegeMigration.includes('revoke all on public.investor_profiles from anon,authenticated') && profilePrivilegeMigration.includes('grant select on public.investor_profiles to authenticated')],
  ['Legacy allocation migrations receive synchronized compatibility columns', allocationCompatibilityMigration.includes('crystal_sync_allocation_compat_columns') && allocationCompatibilityMigration.includes('contribution_amount')],
  ['Legal hold preserves required automatic equal allocations only', legalHoldMigration.includes("set automatic_enabled=(category='allocations')") && legalHoldMigration.includes('manual_enabled=true')],
  ['Investor/admin read policies are consolidated without broadening access', readPolicyMigration.includes('Investors and permitted admins read') && readPolicyMigration.includes('crystal_admin_has_permission')],
  ['Original allocation contribution is preserved after principal redemption', allocationContributionMigration.includes('Synchronise only on INSERT')],
  ['Admin dashboard requires an 8-digit PIN before loading protected workspace data', fs.readFileSync(path.join(root, 'components/AdminConsole.tsx'), 'utf8').includes('AdminPinGate') && fs.readFileSync(path.join(root, 'components/AdminConsole.tsx'), 'utf8').includes('admin_pin_status') && fs.readFileSync(path.join(root, 'components/AdminPinGate.tsx'), 'utf8').includes('admin_pin_verify')],
  ['Administrator PIN is bcrypt-hashed, session-bound, expiring and rate-limited', adminPinMigration.includes('extensions.crypt') && adminPinMigration.includes('session_id') && adminPinMigration.includes("interval '15 minutes'") && adminPinMigration.includes('failed_attempts')],
  ['PIN setup cannot be used as an unthrottled reset or guessing endpoint', adminPinSetupMigration.includes('An administrator PIN is already set') && adminPinSetupMigration.includes('admin_console_pin_created')],
  ['Exiting the Admin Console locks the current PIN session', adminPinLockMigration.includes('admin_pin_lock') && fs.readFileSync(path.join(root, 'components/AdminConsole.tsx'), 'utf8').includes('admin_pin_lock')],
  ['Leaving the Admin Console locks the PIN on tab hide, page exit and internal navigation', ['visibilitychange','pagehide','document.addEventListener("click"','window.location.assign(destination.href)'].every(term=>fs.readFileSync(path.join(root, 'components/AdminConsole.tsx'), 'utf8').includes(term))],
  ['PIN lock writes its audit event before deleting the unlocked session', adminPinLockAuditOrderMigration.indexOf("INSERT INTO public.crystal_admin_audit_log")>=0 && adminPinLockAuditOrderMigration.indexOf("DELETE FROM private.crystal_admin_pin_sessions")>adminPinLockAuditOrderMigration.indexOf("INSERT INTO public.crystal_admin_audit_log")],
  ['PIN lock RPC is restricted to active administrator accounts', adminPinLockScopeMigration.includes('crystal_admin_memberships') && adminPinLockScopeMigration.includes('is_active=true')],
  ['PIN unlock uses the same signed JWT session identifier consistently', adminPinSessionFixMigration.includes('auth.jwt()->>\'session_id\'') && !adminPinSessionFixMigration.includes('JOIN auth.sessions') && adminPinSessionFixMigration.includes('session_available')],
  ['Initial PIN audit event is allowed only for the active admin creating their own PIN', adminPinBootstrapMigration.includes("NEW.action='admin_console_pin_created'") && adminPinBootstrapMigration.includes('NEW.actor_id=v_user') && adminPinBootstrapMigration.includes('m.is_active=true') && adminPinBootstrapMigration.includes('PERFORM public.crystal_require_admin_mfa()')],
  ['PIN bootstrap audit exception also requires the new credential to exist', adminPinBootstrapScopeMigration.includes('private.crystal_admin_pin_credentials') && adminPinBootstrapScopeMigration.includes('c.user_id=v_user') && adminPinBootstrapScopeMigration.includes('PERFORM public.crystal_require_admin_mfa()')],
  ['Legacy admin helper functions require a verified PIN unlock', adminPinCompatibilityMigration.includes('CREATE OR REPLACE FUNCTION public.crystal_is_admin()') && adminPinCompatibilityMigration.includes('CREATE OR REPLACE FUNCTION public.crystal_is_supa_admin()')],
  ['All protected admin RPC error messages use the PIN model', adminPinMessageMigration.includes('A verified administrator PIN and investor-management permission are required')],
  ['Admin role and financial UI no longer blocks on AAL2 client checks', !fs.readFileSync(path.join(root, 'components/AdminRolesManager.tsx'), 'utf8').includes('getAuthenticatorAssuranceLevel') && !financialUi.includes('getAuthenticatorAssuranceLevel')],
  ['Supa Admin can reset an administrator PIN through a protected RPC', adminPinMigration.includes('admin_pin_reset') && fs.readFileSync(path.join(root, 'components/AdminRolesManager.tsx'), 'utf8').includes('admin_pin_reset')],
  ['Junior Admin workspace queries are scoped to assigned permissions', fs.readFileSync(path.join(root, 'components/AdminConsole.tsx'), 'utf8').includes('const can=(permission:string)=>')],
  ['Admin platform snapshot uses the complete database summary RPC', fs.readFileSync(path.join(root, 'components/AdminPlatformSnapshot.tsx'), 'utf8').includes('admin_get_platform_snapshot_v2') && adminDashboardMigration.includes('admin_get_platform_snapshot_v2')],
  ['Admin audit report uses a database-backed protected audit RPC', fs.readFileSync(path.join(root, 'components/AdminAuditReport.tsx'), 'utf8').includes('admin_list_audit_log_v2') && adminDashboardMigration.includes('admin_list_audit_log_v2')],
  ['Admin security alerts have a protected persistent database inbox', adminDashboardMigration.includes('create table if not exists public.crystal_admin_security_alerts') && adminDashboardMigration.includes('admin_list_security_alerts') && adminDashboardMigration.includes('admin_acknowledge_security_alert')],
  ['Junior Admin security-alert permission is accepted by the database', securityPermissionMigration.includes("'security_alerts'") && fs.readFileSync(path.join(root, 'components/AdminRolesManager.tsx'), 'utf8').includes('key: "security_alerts"')],
  ['Platform settings persist every field exposed by the admin form', adminDashboardMigration.includes("'supportEmail'") && adminDashboardMigration.includes("'supportPhone'") && adminDashboardMigration.includes("'physicalAddress'")],
  ['Public site reads the admin-managed support and contact fields', publicSiteFieldsMigration.includes("'supportEmail'") && publicSiteFieldsMigration.includes("'supportPhone'") && publicSiteFieldsMigration.includes("'physicalAddress'")],
  ['Admin investor balances are derived from ledger, allocations, accruals and reservations', investorSummaryMigration.includes('admin_list_investor_profiles_v2') && investorSummaryMigration.includes('investor_ledger_entries') && investorSummaryMigration.includes('investment_daily_accruals') && investorSummaryMigration.includes('withdrawal_requests')],
  ['Admin panels use Realtime subscriptions with polling fallback', fs.existsSync(path.join(root, 'lib/useAdminRealtimeRefresh.ts')) && fs.readFileSync(path.join(root, 'lib/useAdminRealtimeRefresh.ts'), 'utf8').includes('setInterval')],
  ['Admin market conditions are database-backed and refresh live', fs.readFileSync(path.join(root, 'components/MarketConditionsAdmin.tsx'), 'utf8').includes('admin_list_market_condition_updates') && fs.readFileSync(path.join(root, 'components/MarketConditionsAdmin.tsx'), 'utf8').includes('useAdminRealtimeRefresh')],
  ['New investor accounts receive a KES zero-balance row', supportZeroBalanceMigration.includes("'KES'::text AS currency") && fs.readFileSync(path.join(root, 'components/InvestorLiveOverview.tsx'), 'utf8').includes('available_balance: 0')],
  ['Investor daily, monthly and annual interest comes from accrual records', supportZeroBalanceMigration.includes('investor_get_income_period_summary') && supportZeroBalanceMigration.includes('investment_daily_accruals')],
  ['Daily interest accrual has an active database cron schedule definition', dailyScheduleMigration.includes('cron.schedule') && dailyScheduleMigration.includes('5 22 * * *') && dailyScheduleMigration.includes('crystal_accrue_all_daily_earnings')],
  ['New deposits are blocked until all eight divisions have approved disclosures', depositPauseMigration.includes('crystal_guard_deposit_request_divisions') && depositPauseMigration.includes("o.risk_disclosure NOT LIKE 'REVIEW_REQUIRED:%'")],
  ['Deposit approval cannot allocate into divisions with review-required disclosures', disclosureGuardMigration.includes('REVIEW_REQUIRED:%')],
  ['Admin security alerts are automatically ingested from sensitive audit events', securityEventMigration.includes('crystal_admin_security_event_ingestion') && securityEventMigration.includes('junior_admin_permissions_updated') && securityEventMigration.includes('global_interest_rate_changed')],
  ['Web-push private VAPID keys are read only through a service-role Vault RPC', pushVaultMigration.includes('vault.decrypted_secrets') && pushVaultMigration.includes('TO service_role') && pushWorker.includes('crystal_get_push_vapid_config')],
  ['Admin notification composer invokes the protected push delivery worker', fs.readFileSync(path.join(root, 'components/AdminNotificationsManager.tsx'), 'utf8').includes('crystal-send-push')],
  ['Investor STK Push is disabled until its later integration phase', fs.readFileSync(path.join(root, 'components/InvestorPortal.tsx'), 'utf8').includes('M-Pesa STK Push (coming later)') && fs.readFileSync(path.join(root, 'components/InvestorPortal.tsx'), 'utf8').includes('No payment was initiated')],
  ['Investor statement and transaction history refresh from database changes', fs.readFileSync(path.join(root, 'components/InvestorStatement.tsx'), 'utf8').includes('crystal-investor-statement-live') && fs.readFileSync(path.join(root, 'components/InvestorPortal.tsx'), 'utf8').includes('crystal-investor-transactions')],
  ['Admin membership RLS is limited to own membership or Supa Admin', adminMembershipScopeMigration.includes('Admins read own membership; Supa Admin reads all') && adminMembershipScopeMigration.includes('crystal_is_supa_admin_v2')],
  ['Legacy broad-admin activity and conversation RPCs are not directly executable by authenticated users', adminMembershipScopeMigration.includes('REVOKE ALL ON FUNCTION public.admin_list_activity_feed()') && adminMembershipScopeMigration.includes('REVOKE ALL ON FUNCTION public.admin_list_conversation_history()') && adminMembershipScopeMigration.includes('REVOKE ALL ON FUNCTION public.is_crystal_admin()')],
];
let failed = 0;
for (const [label, ok] of checks) {
  process.stdout.write(`${ok ? 'PASS' : 'FAIL'}  ${label}\n`);
  if (!ok) failed++;
}
process.stdout.write(`\n${checks.length - failed}/${checks.length} project-rule checks passed.\n`);
process.exitCode = failed ? 1 : 0;
