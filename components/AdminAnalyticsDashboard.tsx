"use client";

import { useCallback, useEffect, useState } from "react";
import { getSupabaseBrowserClient } from "@/lib/supabase";

type PlatformMetrics = {
  site_traffic_today?: number;
  unique_visitors_today?: number;
  signups_today?: number;
  signins_today?: number;
  transactions_today?: number;
  total_platform_balance_kes?: number;
  total_investor_account_value_kes?: number;
  net_ledger_cash_kes?: number;
  generated_at?: string;
};

const formatKes = (value: unknown) => `KES ${Number(value || 0).toLocaleString(undefined, { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
const isMissingRpc = (error: any) => error?.code === "PGRST202" || error?.code === "42883" || /schema cache|function .* does not exist/i.test(String(error?.message || ""));

export default function AdminAnalyticsDashboard() {
  const [metrics, setMetrics] = useState<PlatformMetrics | null>(null);
  const [summary, setSummary] = useState<any[]>([]);
  const [history, setHistory] = useState<any[]>([]);
  const [platformError, setPlatformError] = useState("");
  const [financialError, setFinancialError] = useState("");
  const [loading, setLoading] = useState(true);
  const [updatedAt, setUpdatedAt] = useState("");
  const [periodDays, setPeriodDays] = useState(30);

  const load = useCallback(async () => {
    const db = getSupabaseBrowserClient();
    if (!db) { setPlatformError("Administrator database connection is unavailable."); setLoading(false); return; }
    const [platform, financial, daily] = await Promise.all([
      db.rpc("admin_get_platform_analytics"),
      db.rpc("admin_get_analytics_summary"),
      db.rpc("admin_get_daily_transaction_history", { p_days: periodDays }),
    ]);
    if (platform.error) {
      setMetrics(null);
      setPlatformError(isMissingRpc(platform.error)
        ? "Traffic, registration, sign-in and consolidated platform-balance reporting are not installed in the database yet. This dashboard is connected to the planned secure RPC and will display live values when it is added."
        : `Platform analytics unavailable: ${platform.error.message}`);
    } else {
      const value = Array.isArray(platform.data) ? platform.data[0] : platform.data;
      setMetrics((value || {}) as PlatformMetrics);
      setPlatformError("");
    }
    if (financial.error) {
      setSummary([]); setHistory([]);
      setFinancialError(isMissingRpc(financial.error)
        ? "The financial analytics functions are not installed in this database environment yet. No estimated totals are displayed."
        : `Financial analytics unavailable: ${financial.error.message}`);
    } else {
      setSummary((financial.data || []) as any[]);
      if (daily.error) { setHistory([]); setFinancialError(`Daily transaction history unavailable: ${daily.error.message}`); }
      else { setHistory((daily.data || []) as any[]); setFinancialError(""); }
    }
    setUpdatedAt(new Date().toLocaleTimeString());
    setLoading(false);
  }, [periodDays]);

  useEffect(() => {
    let active = true;
    const db = getSupabaseBrowserClient();
    void load();
    if (!db) return () => { active = false; };
    const refresh = () => { if (active) void load(); };
    const channel = db.channel("crystal-admin-analytics-live")
      .on("postgres_changes", { event: "*", schema: "public", table: "investor_profiles" }, refresh)
      .on("postgres_changes", { event: "*", schema: "public", table: "deposit_requests" }, refresh)
      .on("postgres_changes", { event: "*", schema: "public", table: "withdrawal_requests" }, refresh)
      .on("postgres_changes", { event: "*", schema: "public", table: "investor_ledger_entries" }, refresh)
      .on("postgres_changes", { event: "*", schema: "public", table: "investment_allocations" }, refresh)
      .on("postgres_changes", { event: "*", schema: "public", table: "crystal_site_traffic_events" }, refresh)
      .subscribe();
    const timer = window.setInterval(refresh, 30000);
    return () => { active = false; window.clearInterval(timer); void db.removeChannel(channel); };
  }, [load]);

  const cards: { label: string; value: string; ready: boolean }[] = [
    { label: "Site visits today", value: Number.isFinite(Number(metrics?.site_traffic_today)) ? Number(metrics?.site_traffic_today).toLocaleString() : "Not connected", ready: metrics?.site_traffic_today != null },
    { label: "Unique visitors today", value: Number.isFinite(Number(metrics?.unique_visitors_today)) ? Number(metrics?.unique_visitors_today).toLocaleString() : "Not connected", ready: metrics?.unique_visitors_today != null },
    { label: "Daily sign-ups", value: metrics?.signups_today != null ? Number(metrics.signups_today).toLocaleString() : "Not connected", ready: metrics?.signups_today != null },
    { label: "Daily sign-ins", value: metrics?.signins_today != null ? Number(metrics.signins_today).toLocaleString() : "Not connected", ready: metrics?.signins_today != null },
    { label: "Transactions today", value: metrics?.transactions_today != null ? Number(metrics.transactions_today).toLocaleString() : "Not connected", ready: metrics?.transactions_today != null },
    { label: "Total platform balance", value: metrics?.total_platform_balance_kes != null ? formatKes(metrics.total_platform_balance_kes) : "Not connected", ready: metrics?.total_platform_balance_kes != null },
  ];

  return <div className="admin-analytics-dashboard">
    <section className="admin-panel"><div className="admin-panel-head"><div><h3>Platform analytics</h3><p>Website traffic, investor activity, transactions and the consolidated KES platform balance.</p></div><div className="admin-analytics-refresh"><label className="analytics-period">History<select value={periodDays} onChange={event => { setPeriodDays(Number(event.target.value)); setLoading(true); }}><option value={7}>7 days</option><option value={30}>30 days</option><option value={90}>90 days</option></select></label><span>{updatedAt ? `Updated ${updatedAt}` : "Waiting for data"}</span><button className="admin-secondary" type="button" onClick={() => { setLoading(true); void load(); }} disabled={loading}>Refresh</button></div></div>
      {platformError && <p className="admin-help" role="status">{platformError}</p>}
      <div className="admin-stat-grid">{cards.map(card => <article className="admin-stat" key={card.label}><span>{card.label}</span><strong>{loading && !card.ready ? "Loading…" : card.value}</strong></article>)}</div>
      {metrics?.total_investor_account_value_kes != null && <div className="admin-metric-row"><span>Total investor account value (including recorded earnings)</span><b>{formatKes(metrics.total_investor_account_value_kes)}</b></div>}
      {metrics?.net_ledger_cash_kes != null && <div className="admin-metric-row"><span>Net ledger cash balance</span><b>{formatKes(metrics.net_ledger_cash_kes)}</b></div>}
      <p className="admin-help">Platform balance is supplied by a privileged database aggregate; the browser does not calculate totals from private investor records. Live refresh uses database change events where enabled, with a 30-second fallback refresh.</p>
    </section>

    <section className="admin-panel"><div className="admin-panel-head"><div><h3>Financial analytics</h3><p>Ledger-posted deposits and withdrawals are distinct from pending requests.</p></div></div>
      {financialError && <p className="admin-help" role="status">{financialError}</p>}
      {!financialError && summary.length === 0 ? <div className="admin-empty">No financial analytics rows are available yet.</div> : summary.length > 0 && <div className="admin-table-wrap"><table className="admin-table"><thead><tr><th>Currency</th><th>Posted deposits</th><th>Posted withdrawals</th><th>Pending deposits</th><th>Pending withdrawals</th></tr></thead><tbody>{summary.map(row => <tr key={row.currency}><td>{row.currency}</td><td>{Number(row.approved_deposits || 0).toLocaleString(undefined, { minimumFractionDigits: 2 })}</td><td>{Number(row.approved_withdrawals || 0).toLocaleString(undefined, { minimumFractionDigits: 2 })}</td><td>{Number(row.pending_deposits || 0)}</td><td>{Number(row.pending_withdrawals || 0)}</td></tr>)}</tbody></table></div>}
    </section>

    <section className="admin-panel"><div className="admin-panel-head"><div><h3>Daily transaction history</h3><p>Verified ledger transaction counts and values by Kenya-local date · last {periodDays} days.</p></div></div>
      {financialError ? <div className="admin-empty">Daily history will appear when the secure financial analytics functions are installed.</div> : history.length === 0 ? <div className="admin-empty">No posted transaction history is available for this period.</div> : <div className="admin-table-wrap"><table className="admin-table"><thead><tr><th>Date</th><th>Currency</th><th>Transactions</th><th>Deposit total</th><th>Withdrawal total</th></tr></thead><tbody>{history.map((row, index) => <tr key={`${row.transaction_date}-${row.currency}-${index}`}><td>{new Date(`${String(row.transaction_date).slice(0, 10)}T00:00:00`).toLocaleDateString()}</td><td>{row.currency}</td><td>{Number(row.transaction_count || 0)}</td><td>{formatKes(row.deposit_total).replace("KES", row.currency)}</td><td>{formatKes(row.withdrawal_total).replace("KES", row.currency)}</td></tr>)}</tbody></table></div>}
    </section>
  </div>;
}
