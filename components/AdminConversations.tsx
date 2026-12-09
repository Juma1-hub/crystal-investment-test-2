"use client";
import { useCallback, useEffect, useState } from "react";
import { getSupabaseBrowserClient } from "@/lib/supabase";

type Conversation = { id: string; sender_id: string; sender_label: string; message: string; created_at: string };
export default function AdminConversations({ isSupaAdmin = false }: { isSupaAdmin?: boolean }) {
  const [rows, setRows] = useState<Conversation[]>([]);
  const [userId, setUserId] = useState("");
  const [body, setBody] = useState("");
  const [notice, setNotice] = useState("");
  const [busy, setBusy] = useState(false);
  const [viewCleared, setViewCleared] = useState(false);

  const load = useCallback(async () => {
    const db = getSupabaseBrowserClient();
    if (!db) return;
    const [{ data: user }, { data, error }] = await Promise.all([
      db.auth.getUser(),
      db.rpc("admin_list_conversation_history_v2"),
    ]);
    if (user.user) setUserId(user.user.id);
    if (error) { setNotice("Administrator messages could not be loaded. Please refresh and try again."); return; }
    setRows((data || []) as Conversation[]);
    setNotice("");
    setViewCleared(false);
  }, []);

  useEffect(() => {
    void load();
    const timer = window.setInterval(() => void load(), 15000);
    return () => window.clearInterval(timer);
  }, [load]);

  async function send(event: React.FormEvent) {
    event.preventDefault();
    const db = getSupabaseBrowserClient();
    if (!db || !body.trim()) return;
    setBusy(true); setNotice("");
    const { error } = await db.rpc("admin_send_conversation_message", { p_message: body.trim() });
    setBusy(false);
    if (error) { setNotice("Your message could not be sent. Please try again."); return; }
    setBody(""); setNotice("Message sent."); await load();
  }

  return <section className="admin-panel"><div className="admin-panel-head"><div><h3>Administrator conversations</h3><p>Private communication between authorised administrators.</p></div>{isSupaAdmin && <button className="admin-secondary" type="button" onClick={() => { setRows([]); setViewCleared(true); setNotice("Conversation view cleared."); }}>Clear view</button>}</div>
    <div className="support-conversation admin-private-conversation"><div className="support-message-list" style={{ maxHeight: 460 }}>
      {rows.length === 0 ? <div className="admin-empty">{viewCleared ? "Conversation view cleared." : "No conversations yet."}</div> : rows.map(row => <article key={row.id} className={`support-message-bubble ${row.sender_id === userId ? "sent" : "received"}`}><div className="support-message-meta">{row.sender_id === userId ? "You" : row.sender_label || "Administrator"} · {new Date(row.created_at).toLocaleString()}</div><p>{row.message}</p></article>)}
    </div><form className="support-reply-form" onSubmit={send}><label htmlFor="admin-private-message">Message</label><textarea id="admin-private-message" value={body} onChange={event => setBody(event.target.value)} maxLength={5000} required/><button className="admin-primary" type="submit" disabled={busy}>{busy ? "Sending…" : "Send message"}</button></form></div>
    {notice && <p className="admin-help" role="status">{notice}</p>}
  </section>;
}
