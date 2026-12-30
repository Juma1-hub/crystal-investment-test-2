"use client";
import { useCallback, useEffect, useState } from "react";
import { BellRing, RefreshCw, Send } from "lucide-react";
import { getSupabaseBrowserClient } from "@/lib/supabase";
import { useAdminRealtimeRefresh } from "@/lib/useAdminRealtimeRefresh";

type Delivery = { id: string; title: string; audience: string; recipient_count: number; status: string; created_at: string };
export default function AdminNotificationsManager() {
  const [title, setTitle] = useState("");
  const [body, setBody] = useState("");
  const [history, setHistory] = useState<Delivery[]>([]);
  const [notice, setNotice] = useState("");
  const [busy, setBusy] = useState(false);
  const [loading, setLoading] = useState(true);

  const load = useCallback(async () => {
    const db = getSupabaseBrowserClient();
    if (!db) { setNotice("Supabase connection is unavailable."); setLoading(false); return; }
    const { data, error } = await db.rpc("admin_list_general_notifications", { p_limit: 50 });
    if (error) setNotice(`Notification history could not be loaded: ${error.message}`);
    else { setHistory((data || []) as Delivery[]); setNotice(""); }
    setLoading(false);
  }, []);

    useAdminRealtimeRefresh(["crystal_general_notifications","crystal_push_subscriptions"], () => { void load(); });
useEffect(() => { void load(); }, [load]);

  async function queue(event: React.FormEvent) {
    event.preventDefault();
    const db = getSupabaseBrowserClient();
    if (!db) { setNotice("Supabase connection is unavailable."); return; }
    if (title.trim().length < 3 || body.trim().length < 3) {
      setNotice("Enter a title and message with at least three characters."); return;
    }
    if (!window.confirm("Queue this announcement for all investors with active notification subscriptions?")) return;
    setBusy(true); setNotice("");
    const { data, error } = await db.rpc("admin_send_general_notification", {
      p_title: title.trim(), p_body: body.trim(), p_audience: "all_investors",
    });
    setBusy(false);
    if (error) { setNotice(`Announcement could not be queued: ${error.message}`); return; }
    const queued = Number((data as any)?.queued_count ?? 0);
    setNotice(`Announcement queued successfully for ${queued} subscribed recipient(s). Delivery is pending the notification worker.`);
    setTitle(""); setBody(""); await load(); setNotice(`Announcement queued successfully for ${queued} subscribed recipient(s). Delivery is pending the notification worker.`);
  }

  return <section className="admin-panel">
    <div className="admin-panel-head"><div><h3>Investor notifications</h3><p>Queue announcements for all investors with active notification subscriptions. Delivery status is read from the database.</p></div><BellRing size={22}/></div>
    {notice && <p className="action-result" role="status">{notice}</p>}
    <form className="portal-form admin-notification-form" onSubmit={queue}>
      <label>Notification title<input value={title} onChange={e => setTitle(e.target.value)} maxLength={120} required /></label>
      <label>Message<textarea value={body} onChange={e => setBody(e.target.value)} maxLength={1000} required /></label>
      <label>Recipients<input value="All investors with active notification subscriptions" readOnly /></label>
      <button className="admin-primary" type="submit" disabled={busy}>{busy ? "Queueing…" : <><Send size={15}/> Queue announcement</>}</button>
    </form>
    <div className="admin-panel-head" style={{marginTop:24}}><div><h3>Notification queue history</h3></div><button className="admin-secondary" type="button" onClick={() => { setLoading(true); void load(); }} disabled={loading}><RefreshCw size={14}/> Refresh</button></div>
    {loading ? <div className="admin-empty">Loading notification history…</div> : history.length === 0 ? <div className="admin-empty">No announcements have been queued.</div> : <div className="admin-table-wrap"><table className="admin-table"><thead><tr><th>Title</th><th>Audience</th><th>Queued recipients</th><th>Status</th><th>Date</th></tr></thead><tbody>{history.map(item => <tr key={item.id}><td>{item.title}</td><td>{item.audience}</td><td>{item.recipient_count}</td><td>{item.status}</td><td>{new Date(item.created_at).toLocaleString()}</td></tr>)}</tbody></table></div>}
    <p className="admin-help">This screen queues announcements only. It does not claim that a push notification was delivered; delivery requires the separate notification worker and provider configuration.</p>
  </section>;
}
