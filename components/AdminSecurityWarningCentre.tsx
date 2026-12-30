"use client";
import { useCallback, useEffect, useState } from "react";
import { AlertTriangle, CheckCircle2, RefreshCw } from "lucide-react";
import { getSupabaseBrowserClient } from "@/lib/supabase";

type AlertRow = { id: string; severity: "low" | "medium" | "high" | "critical"; category: string; title: string; description?: string; affected_user_id?: string | null; created_at: string; status: string; acknowledged_at?: string | null };
export default function AdminSecurityWarningCentre() {
  const [rows, setRows] = useState<AlertRow[]>([]);
  const [loading, setLoading] = useState(true);
  const [status, setStatus] = useState("");
  const [filter, setFilter] = useState("all");
  const load = useCallback(async () => {
    const db = getSupabaseBrowserClient();
    if (!db) { setRows([]); setLoading(false); setStatus("Security alerts are temporarily unavailable."); return; }
    const { data, error } = await db.rpc("admin_list_security_alerts", { p_status: filter === "all" ? null : filter });
    setLoading(false);
    if (error) { setRows([]); setStatus("Failed"); return; }
    setRows((data || []) as AlertRow[]); setStatus("");
  }, [filter]);
  useEffect(() => { void load(); }, [load]);
  async function updateStatus(id: string, nextStatus: "acknowledged" | "investigating" | "resolved") {
    const db = getSupabaseBrowserClient(); if (!db) { setStatus("Failed"); return; }
    const rpc = nextStatus === "acknowledged" ? "admin_acknowledge_security_alert" : "admin_update_security_alert_status";
    const args = nextStatus === "acknowledged" ? { p_alert_id: id } : { p_alert_id: id, p_status: nextStatus };
    const { error } = await db.rpc(rpc, args);
    setStatus(error ? `Security alert could not be updated: ${error.message}` : "Security alert updated."); if (!error) await load();
  }
  const critical = rows.filter(r => r.severity === "critical" && r.status !== "resolved").length;
  const high = rows.filter(r => r.severity === "high" && r.status !== "resolved").length;
  return <section className="admin-panel security-warning-centre">
    <div className="admin-panel-head"><div><h3>Security warning centre</h3><p>Security events returned by the protected monitoring service.</p></div><button className="admin-secondary" type="button" onClick={() => void load()} disabled={loading}><RefreshCw size={15}/> Refresh</button></div>
    {status && <p className="action-result" role="status">{status}</p>}
    <div className="admin-stat-grid"><article className="admin-stat"><span>Critical open alerts</span><strong>{critical}</strong></article><article className="admin-stat"><span>High open alerts</span><strong>{high}</strong></article><article className="admin-stat"><span>Alerts returned</span><strong>{rows.length}</strong></article></div>
    <div className="admin-toolbar"><label>Alert status<select value={filter} onChange={e => setFilter(e.target.value)}><option value="all">All statuses</option><option value="open">Open</option><option value="acknowledged">Acknowledged</option><option value="investigating">Investigating</option><option value="resolved">Resolved</option></select></label></div>
    {loading ? <div className="admin-empty">Loading…</div> : rows.length === 0 ? <div className="admin-empty">No alerts to display.</div> : <div className="admin-table-wrap"><table className="admin-table"><thead><tr><th>Severity</th><th>Alert</th><th>Category</th><th>Affected account</th><th>Detected</th><th>Status</th><th>Action</th></tr></thead><tbody>{rows.map(row => <tr key={row.id}><td><span className={`admin-pill severity-${row.severity}`}>{row.severity.toUpperCase()}</span></td><td><b>{row.title}</b>{row.description && <small>{row.description}</small>}</td><td>{row.category}</td><td>{row.affected_user_id || "—"}</td><td>{new Date(row.created_at).toLocaleString()}</td><td>{row.status}</td><td className="admin-row-actions">{row.status === "open" && <button className="admin-secondary" type="button" onClick={() => void updateStatus(row.id,"acknowledged")}><CheckCircle2 size={14}/> Acknowledge</button>}{["open","acknowledged"].includes(row.status) && <button className="admin-secondary" type="button" onClick={() => void updateStatus(row.id,"investigating")}>Investigate</button>}{row.status !== "resolved" && <button className="admin-secondary" type="button" onClick={() => void updateStatus(row.id,"resolved")}>Resolve</button>}</td></tr>)}</tbody></table></div>}
    <p className="admin-help"><AlertTriangle size={14}/> Critical alerts must also be emailed to the Supa Admin by the backend alert-delivery service.</p>
  </section>;
}
