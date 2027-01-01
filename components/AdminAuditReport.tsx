"use client";
import { useCallback, useEffect, useMemo, useState } from "react";
import { Download, RefreshCw } from "lucide-react";
import { getSupabaseBrowserClient } from "@/lib/supabase";
import { useAdminRealtimeRefresh } from "@/lib/useAdminRealtimeRefresh";

type AuditRow = { id: string; sequence_number?: number; action: string; administrator_name?: string; administrator_email?: string; administrator_phone?: string; category?: string; affected_record?: string; status?: string; created_at: string };
export default function AdminAuditReport() {
  const [rows, setRows] = useState<AuditRow[]>([]);
  const [search, setSearch] = useState("");
  const [category, setCategory] = useState("all");
  const [from, setFrom] = useState("");
  const [to, setTo] = useState("");
  const [status, setStatus] = useState("");
  const [loading, setLoading] = useState(true);
  const [viewCleared, setViewCleared] = useState(false);
  const load = useCallback(async () => {
    const db = getSupabaseBrowserClient(); if (!db) { setStatus("Audit records could not be loaded. Please check administrator PIN access and report permissions."); setLoading(false); return; }
    const { data, error } = await db.rpc("admin_list_audit_log_v2", { p_limit: 1000 });
    setLoading(false);
    if (error) { setRows([]); setStatus(`Audit records could not be loaded: ${error.message}`); return; }
    setRows((data || []) as AuditRow[]); setStatus("");
  }, []);
    useAdminRealtimeRefresh(["crystal_admin_audit_log"], () => { void load(); });
useEffect(() => { void load(); }, [load]);
  const categories = useMemo(() => [...new Set(rows.map(r => r.category || "Other"))].sort(), [rows]);
  const filtered = useMemo(() => rows.filter(r => {
    const text = [r.action,r.administrator_name,r.administrator_email,r.administrator_phone,r.category,r.affected_record,r.status].join(" ").toLowerCase();
    const date = String(r.created_at).slice(0,10);
    return (!search || text.includes(search.toLowerCase())) && (category === "all" || r.category === category) && (!from || date >= from) && (!to || date <= to);
  }), [rows,search,category,from,to]);
  function exportCsv() {
    const cols = ["sequence_number","action","administrator_name","administrator_email","administrator_phone","category","affected_record","status","created_at"] as const;
    const quote = (v: unknown) => `"${String(v ?? "").replaceAll('"','""')}"`;
    const csv = [cols.join(","), ...filtered.map(r => cols.map(k => quote(r[k])).join(","))].join("\r\n");
    const url = URL.createObjectURL(new Blob([csv], { type: "text/csv;charset=utf-8" })); const a = document.createElement("a"); a.href = url; a.download = "crystal-investments-audit.csv"; a.click(); URL.revokeObjectURL(url);
  }
  return <section className="admin-panel"><div className="admin-panel-head"><div><h3>Reports & audit</h3><p>Immutable administrator activity records.</p></div><div className="admin-row-actions"><button className="admin-secondary" type="button" onClick={() => void load()} disabled={loading}><RefreshCw size={14}/> Refresh</button><button className="admin-secondary" type="button" onClick={() => setViewCleared(true)} disabled={!filtered.length}>Clear view</button><button className="admin-secondary" type="button" onClick={exportCsv} disabled={!filtered.length}><Download size={14}/> Export CSV</button></div></div>
    {status && <p className={`action-result ${status === "Success" ? "success" : "failed"}`}>{status}</p>}
    <div className="audit-filter-grid"><input aria-label="Search audit records" placeholder="Search administrator, action or record" value={search} onChange={e=>setSearch(e.target.value)}/><select aria-label="Filter audit category" value={category} onChange={e=>setCategory(e.target.value)}><option value="all">All categories</option>{categories.map(c=><option key={c}>{c}</option>)}</select><label>From<input type="date" value={from} onChange={e=>setFrom(e.target.value)}/></label><label>To<input type="date" value={to} onChange={e=>setTo(e.target.value)}/></label></div>
    {viewCleared?<div className="admin-empty">Audit view cleared.</div>:loading?<div className="admin-empty">Loading…</div>:filtered.length===0?<div className="admin-empty">No audit records.</div>:<div className="admin-table-wrap"><table className="admin-table"><thead><tr><th>#</th><th>Action</th><th>Administrator</th><th>Phone</th><th>Category</th><th>Affected record</th><th>Status</th><th>Date/time</th></tr></thead><tbody>{filtered.map((r,i)=><tr key={r.id}><td>{r.sequence_number??i+1}</td><td>{r.action}</td><td><b>{r.administrator_name||"—"}</b><small>{r.administrator_email||"—"}</small></td><td>{r.administrator_phone||"—"}</td><td>{r.category||"—"}</td><td>{r.affected_record||"—"}</td><td>{r.status||"—"}</td><td>{new Date(r.created_at).toLocaleString()}</td></tr>)}</tbody></table></div>}{viewCleared&&<button className="admin-secondary" type="button" onClick={()=>setViewCleared(false)}>Show latest</button>}
  </section>;
}
