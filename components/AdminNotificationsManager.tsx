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
    if (!db) { setNotice("Administrator session unavailable. Please sign in again."); return; }
    if (title.trim().length < 3 || body.trim().length < 3) { setNotice("Enter a title and message."); return; }
    if (!window.confirm("Send this notification to investors who have enabled notifications on their devices?")) return;
    setBusy(true); setNotice("");
    const { data, error } = await db.rpc("admin_send_general_notification", {
      p_title: title.trim(), p_body: body.trim(), p_audience: audience,
    });
    setBusy(false);
    if (error) {
      setNotice("The notification delivery service is not installed or configured in Supabase yet. No notification was reported as sent.");
      return;
    }
    setNotice(`Notification request accepted by the database${data?.queued_count != null ? `; ${data.queued_count} device deliveries queued` : ""}. Delivery confirmation is handled by the push service.`);
    setTitle(""); setBody("");
  }

  return <section className="admin-panel"><div className="admin-panel-head"><div><h3>Investor notifications</h3><p>Send an announcement to investor devices that have granted notification permission and registered a push subscription.</p></div><BellRing size={22}/></div>
    <form className="portal-form admin-notification-form" onSubmit={send}>
      <label>Notification title<input value={title} onChange={e => setTitle(e.target.value)} maxLength={120} required /></label>
      <label>Message<textarea value={body} onChange={e => setBody(e.target.value)} maxLength={1000} required /></label>
      <label>Recipients<select value={audience} onChange={e => setAudience(e.target.value)}><option value="all_investors">All investors with notifications enabled</option></select></label>
      <button className="admin-primary" type="submit" disabled={busy}><Send size={15}/>{busy ? "Submitting…" : "Send notification"}</button>
    </form>
    {notice && <p className="admin-help" role="status">{notice}</p>}
    <p className="admin-help">This screen does not send directly from the browser. Supabase must authorize the administrator, queue the notification, and deliver it through the configured web-push service. Investors who have not enabled notifications will not receive device alerts.</p>
  </section>;
}
