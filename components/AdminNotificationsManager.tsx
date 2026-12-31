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
    if (error) { setBusy(false); setNotice(`Announcement could not be queued: ${error.message}`); return; }
    const notificationId = String((data as any)?.notification_id || "");
    const queued = Number((data as any)?.queued_count ?? 0);
    if (!notificationId) { setBusy(false); setNotice("The announcement was not assigned a delivery ID. Please refresh and try again."); return; }
    let delivery: any = null;
    let deliveryError: any = null;
    try {
      const result = await db.functions.invoke("crystal-send-push", { body: { notification_id: notificationId } });
      delivery = result.data; deliveryError = result.error;
    } catch (error) { deliveryError = error; }
    setBusy(false);
    setTitle(""); setBody("");
    await load();
    if (deliveryError) setNotice(`Announcement is saved in the queue, but push delivery could not be completed: ${deliveryError.message}`);
    else if (!delivery?.ok) setNotice(`Announcement is saved in the queue, but push delivery did not complete: ${String(delivery?.error || "Unknown delivery error")}`);
    else if (Number(delivery.delivered || 0) === 0) setNotice(`Announcement processed. No active devices are currently subscribed (queued recipient count: ${queued}).`);
    else setNotice(`Announcement delivered to ${Number(delivery.delivered)} device(s); ${Number(delivery.failed || 0)} delivery failure(s).`);
  }

  return <section className="admin-panel">
    <div className="admin-panel-head"><div><h3>Investor notifications</h3><p>Send announcements to all investors with active web-push subscriptions. Delivery status is recorded in the database.</p></div><BellRing size={22}/></div>
    {notice && <p className="action-result" role="status">{notice}</p>}
    <form className="portal-form admin-notification-form" onSubmit={queue}>
      <label>Notification title<input value={title} onChange={e => setTitle(e.target.value)} maxLength={120} required /></label>
      <label>Message<textarea value={body} onChange={e => setBody(e.target.value)} maxLength={1000} required /></label>
      <label>Recipients<input value="All investors with active notification subscriptions" readOnly /></label>
      <button className="admin-primary" type="submit" disabled={busy}>{busy ? "Sending…" : <><Send size={15}/> Send announcement</>}</button>
    </form>
    <div className="admin-panel-head" style={{marginTop:24}}><div><h3>Notification queue history</h3></div><button className="admin-secondary" type="button" onClick={() => { setLoading(true); void load(); }} disabled={loading}><RefreshCw size={14}/> Refresh</button></div>
    {loading ? <div className="admin-empty">Loading notification history…</div> : history.length === 0 ? <div className="admin-empty">No announcements have been queued.</div> : <div className="admin-table-wrap"><table className="admin-table"><thead><tr><th>Title</th><th>Audience</th><th>Queued recipients</th><th>Status</th><th>Date</th></tr></thead><tbody>{history.map(item => <tr key={item.id}><td>{item.title}</td><td>{item.audience}</td><td>{item.recipient_count}</td><td>{item.status}</td><td>{new Date(item.created_at).toLocaleString()}</td></tr>)}</tbody></table></div>}
    <p className="admin-help">Announcements are stored before delivery. Push delivery uses the protected notification service and private VAPID keys stored in Supabase Vault. Delivery counts reflect the provider response; a queued record alone is never shown as delivered.</p>
  </section>;
}
