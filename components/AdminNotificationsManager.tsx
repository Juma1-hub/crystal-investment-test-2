"use client";
import { useCallback, useEffect, useState } from "react";
import { BellRing, RefreshCw, Send } from "lucide-react";
import { getSupabaseBrowserClient } from "@/lib/supabase";

type Investor = { id: string; full_name?: string | null; email?: string | null };
type Delivery = { id: string; title: string; audience: string; recipient_count: number; status: string; created_at: string };
export default function AdminNotificationsManager() {
  const [title, setTitle] = useState("");
  const [body, setBody] = useState("");
  const [audience, setAudience] = useState("all_investors");
  const [investors, setInvestors] = useState<Investor[]>([]);
  const [selected, setSelected] = useState<string[]>([]);
  const [history, setHistory] = useState<Delivery[]>([]);
  const [notice, setNotice] = useState<"" | "Success" | "Failed">("");
  const [busy, setBusy] = useState(false);
  const load = useCallback(async () => {
    const db = getSupabaseBrowserClient(); if (!db) { setNotice("Failed"); return; }
    const [people, deliveries] = await Promise.all([
      db.rpc("admin_list_investor_profiles"),
      db.rpc("admin_list_notification_deliveries", { p_limit: 50 }),
    ]);
    if (!people.error) setInvestors((people.data || []) as Investor[]);
    if (!deliveries.error) setHistory((deliveries.data || []) as Delivery[]);
  }, []);
  useEffect(() => { void load(); }, [load]);
  function toggle(id: string) { setSelected(current => current.includes(id) ? current.filter(x => x !== id) : audience === "individual_investor" ? [id] : [...current, id]); }
  async function send(event: React.FormEvent) {
    event.preventDefault();
    const db = getSupabaseBrowserClient();
    if (!db || title.trim().length < 3 || body.trim().length < 3 || ((audience === "selected_investors" && !selected.length) || (audience === "individual_investor" && selected.length !== 1))) { setNotice("Failed"); return; }
    if (!window.confirm("Send this notification?")) return;
    setBusy(true); setNotice("");
    const { error } = await db.rpc("admin_queue_notifications", {
      p_title: title.trim(), p_body: body.trim(), p_audience: audience,
      p_recipient_ids: ["selected_investors","individual_investor"].includes(audience) ? selected : [],
    });
    setBusy(false); setNotice(error ? "Failed" : "Success");
    if (!error) { setTitle(""); setBody(""); setSelected([]); await load(); }
  }
  return <section className="admin-panel">
    <div className="admin-panel-head"><div><h3>Investor notifications</h3><p>Compose announcements and review delivery records.</p></div><BellRing size={22}/></div>
    {notice && <p className={`action-result ${notice === "Success" ? "success" : "failed"}`} role="status">{notice}</p>}
    <form className="portal-form admin-notification-form" onSubmit={send}>
      <label>Notification title<input value={title} onChange={e => setTitle(e.target.value)} maxLength={120} required /></label>
      <label>Message<textarea value={body} onChange={e => setBody(e.target.value)} maxLength={1000} required /></label>
      <label>Recipients<select value={audience} onChange={e => setAudience(e.target.value)}><option value="all_investors">All investors</option><option value="selected_investors">Selected investors</option><option value="individual_investor">One investor</option><option value="active_investors">Active investors</option><option value="pending_kyc">Pending KYC group</option></select></label>
      {["selected_investors","individual_investor"].includes(audience) && <div className="notification-recipient-list" aria-label="Select investors">{investors.map(person => <label key={person.id}><input type="checkbox" checked={selected.includes(person.id)} onChange={() => toggle(person.id)}/><span>{person.full_name || "Investor"} · {person.email || person.id}</span></label>)}</div>}
      <button className="admin-primary" type="submit" disabled={busy}><Send size={15}/>{busy ? "Sending…" : "Send notification"}</button>
    </form>
    <div className="admin-panel-head" style={{marginTop:24}}><div><h3>Delivery history</h3></div><button className="admin-secondary" type="button" onClick={() => void load()}><RefreshCw size={14}/> Refresh</button></div>
    {history.length === 0 ? <div className="admin-empty">No notification history.</div> : <div className="admin-table-wrap"><table className="admin-table"><thead><tr><th>Title</th><th>Audience</th><th>Recipients</th><th>Status</th><th>Date</th></tr></thead><tbody>{history.map(item => <tr key={item.id}><td>{item.title}</td><td>{item.audience}</td><td>{item.recipient_count}</td><td>{item.status}</td><td>{new Date(item.created_at).toLocaleString()}</td></tr>)}</tbody></table></div>}
  </section>;
}
