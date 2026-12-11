"use client";
import { useCallback, useEffect, useState } from "react";
import { AlertTriangle, RefreshCw, ShieldCheck } from "lucide-react";
import { getSupabaseBrowserClient } from "@/lib/supabase";

type AlertRow = { id: string; severity: "Low" | "Medium" | "High" | "Critical" | string; title: string; description?: string; event_type?: string; affected_account?: string; created_at: string; status?: string; acknowledged_by?: string | null; investigated_at?: string | null };
const severityClass = (value: string) => `security-severity security-${String(value).toLowerCase()}`;
export default function AdminSecurityAlerts() {
  const [rows, setRows] = useState<AlertRow[]>([]);
  const [filter, setFilter] = useState("All");
  const [loading, setLoading] = useState(true);
  const [unavailable, setUnavailable] = useState(false);
  const [notice, setNotice] = useState("");
  const load = useCallback(async () => {
    setLoading(true); setNotice("");
    const db = getSupabaseBrowserClient();
    if (!db) { setUnavailable(true); setLoading(false); return; }
    const { data, error } = await db.rpc("admin_list_security_alerts", { p_severity: filter === "All" ? null : filter, p_limit: 200 });
    if (error) { setUnavailable(true); setRows([]); setNotice("Security alerts are temporarily unavailable. Please retry later."); }
    else { setUnavailable(false); setRows((data || []) as AlertRow[]); }
    setLoading(false);
  }, [filter]);
  useEffect(() => { void load(); }, [load]);
  async function update(id: string, action: "acknowledge" | "investigate") {
    const db = getSupabaseBrowserClient(); if (!db) return;
    const { error } = await db.rpc("admin_update_security_alert_status", { p_alert_id: id, p_action: action });
    if (error) { setNotice("We could not update this alert. Your changes have not been confirmed."); return; }
    setNotice(action === "acknowledge" ? "Alert acknowledged." : "Alert marked as under investigation.");
    await load();
  }
  const critical = rows.filter(row => row.severity.toLowerCase() === "critical" && !["resolved", "closed"].includes(String(row.status || "").toLowerCase())).length;
  return <section className="admin-panel admin-security-alerts">
    <div className="admin-panel-head"><div><h3><AlertTriangle size={18}/> Security warning centre</h3><p>Review detected security and account-risk events. Alert delivery and classification are confirmed by the secure monitoring service.</p></div><button className="admin-secondary" type="button" onClick={() => void load()} disabled={loading}><RefreshCw size={14}/> Refresh</button></div>
    <div className="security-alert-summary"><span><b>{rows.length}</b> alerts in this view</span><span className={critical ? "critical-count" : ""}><b>{critical}</b> unresolved critical</span></div>
    <label className="security-filter">Severity <select value={filter} onChange={event => setFilter(event.target.value)}><option>All</option><option>Low</option><option>Medium</option><option>High</option><option>Critical</option></select></label>
    {notice && <p className="admin-help" role="status">{notice}</p>}
    {loading ? <div className="admin-empty">Loading security alerts…</div> : unavailable ? <div className="admin-empty"><ShieldCheck size={20}/> No alert status can be confirmed while the monitoring service is unavailable.</div> : rows.length === 0 ? <div className="admin-empty">No security alerts were returned for this filter.</div> : <div className="security-alert-list">{rows.map(row => <article className="security-alert-row" key={row.id}><div className="security-alert-top"><span className={severityClass(row.severity)}>{row.severity}</span><small>{new Date(row.created_at).toLocaleString()}</small></div><h4>{row.title}</h4><p>{row.description || row.event_type || "Security event"}</p>{row.affected_account && <small>Affected account: {row.affected_account}</small>}<div className="security-alert-actions"><span className="admin-pill">{row.status || "Open"}</span><button type="button" className="admin-secondary" onClick={() => void update(row.id, "acknowledge")}>Acknowledge</button><button type="button" className="admin-secondary" onClick={() => void update(row.id, "investigate")}>Investigate</button></div></article>)}</div>}
    <p className="admin-help">Critical alert email delivery to the Supa Admin must be verified in the backend notification workflow; this screen does not claim email delivery unless the service confirms it.</p>
  </section>;
}
