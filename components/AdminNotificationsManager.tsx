"use client";
import { useState } from "react";
import { BellRing, Send } from "lucide-react";
import { getSupabaseBrowserClient } from "@/lib/supabase";

export default function AdminNotificationsManager() {
  const [title, setTitle] = useState("");
  const [body, setBody] = useState("");
  const [audience, setAudience] = useState("all_investors");
  const [notice, setNotice] = useState("");
  const [busy, setBusy] = useState(false);

  async function send(event: React.FormEvent) {
    event.preventDefault();
    const db = getSupabaseBrowserClient();
    if (!db) { setNotice("Please sign in again and try once more."); return; }
    if (title.trim().length < 3 || body.trim().length < 3) { setNotice("Enter a title and message."); return; }
    if (!window.confirm("Send this notification to investors who have enabled notifications on their devices?")) return;
    setBusy(true); setNotice("");
    const { data, error } = await db.rpc("admin_send_general_notification", {
      p_title: title.trim(), p_body: body.trim(), p_audience: audience,
    });
    if (error || !data?.notification_id) {
      setBusy(false); setNotice("The notification could not be sent. Please try again."); return;
    }
    const { data: delivery, error: deliveryError } = await db.functions.invoke("crystal-send-push", {
      body: { notification_id: data.notification_id },
    });
    setBusy(false);
    if (deliveryError || !delivery?.ok) {
      setNotice("The notification was saved, but delivery could not be completed. Please try again."); return;
    }
    const delivered = Number(delivery.delivered || 0);
    setNotice(delivered > 0 ? `Notification sent to ${delivered} device${delivered === 1 ? "" : "s"}.` : "The notification was saved. No devices are currently enabled to receive it.");
    setTitle(""); setBody("");
  }

  return <section className="admin-panel"><div className="admin-panel-head"><div><h3>Investor notifications</h3><p>Send an announcement to investor devices that have enabled notifications.</p></div><BellRing size={22}/></div>
    <form className="portal-form admin-notification-form" onSubmit={send}>
      <label>Notification title<input value={title} onChange={e => setTitle(e.target.value)} maxLength={120} required /></label>
      <label>Message<textarea value={body} onChange={e => setBody(e.target.value)} maxLength={1000} required /></label>
      <label>Recipients<select value={audience} onChange={e => setAudience(e.target.value)}><option value="all_investors">All investors with notifications enabled</option></select></label>
      <button className="admin-primary" type="submit" disabled={busy}><Send size={15}/>{busy ? "Sending…" : "Send notification"}</button>
    </form>
    {notice && <p className="admin-help" role="status">{notice}</p>}
  </section>;
}
