"use client";

import { useCallback, useEffect, useState } from "react";
import { getSupabaseBrowserClient } from "@/lib/supabase";

type Thread = { id: string; subject: string; investor_name: string; investor_email: string; status: string; unread_count?: number; last_message?: string; updated_at?: string };
type Message = { id: string; sender_id: string; sender_role: string; message: string; created_at: string; edited_at?: string | null; deleted_at?: string | null };

export function AdminSupportUnreadBadge() {
  const [count, setCount] = useState(0);
  useEffect(() => {
    let active = true;
    const db = getSupabaseBrowserClient();
    if (!db) return;
    const refresh = async () => {
      const { data, error } = await db.rpc("admin_get_support_unread_count");
      if (active && !error) setCount(Number(data || 0));
    };
    void refresh();
    const timer = window.setInterval(() => void refresh(), 30000);
    const channel = db.channel("admin-support-unread-count")
      .on("postgres_changes", { event: "*", schema: "public", table: "crystal_support_thread_messages" }, () => void refresh())
      .subscribe();
    return () => { active = false; window.clearInterval(timer); void db.removeChannel(channel); };
  }, []);
  if (!count) return null;
  return <span className="support-unread-badge" aria-label={`${count} unread investor messages`}>{count > 99 ? "99+" : count}</span>;
}

export default function AdminSupportChat() {
  const [threads, setThreads] = useState<Thread[]>([]);
  const [messages, setMessages] = useState<Message[]>([]);
  const [selectedId, setSelectedId] = useState("");
  const [userId, setUserId] = useState("");
  const [draft, setDraft] = useState("");
  const [notice, setNotice] = useState("");
  const [busy, setBusy] = useState(false);
  const [loading, setLoading] = useState(true);
  const [serviceReady, setServiceReady] = useState(true);
  const unreadTotal = threads.reduce((sum, thread) => sum + Number(thread.unread_count || 0), 0);

  const loadThreads = useCallback(async () => {
    const db = getSupabaseBrowserClient();
    if (!db) { setLoading(false); return; }
    const [{ data: userData }, { data, error }] = await Promise.all([db.auth.getUser(), db.rpc("admin_list_support_threads")]);
    if (userData.user) setUserId(userData.user.id);
    if (error) {
      setServiceReady(false);
      setNotice("Two-way support chat is awaiting its secure database tables, RPCs and RLS policies. The existing enquiry inbox remains available below.");
    } else {
      setServiceReady(true); setThreads((data || []) as Thread[]); setNotice("");
    }
    setLoading(false);
  }, []);

  const loadMessages = useCallback(async (threadId: string) => {
    const db = getSupabaseBrowserClient();
    if (!db || !threadId) return;
    const { data, error } = await db.rpc("admin_list_support_thread_messages", { p_thread_id: threadId });
    if (error) { setNotice("The selected support conversation could not be loaded."); return; }
    setMessages((data || []) as Message[]);
    const { error: readError } = await db.rpc("admin_mark_support_thread_read", { p_thread_id: threadId });
    if (readError) setNotice("Conversation loaded, but the read receipt could not be saved.");
    await loadThreads();
  }, [loadThreads]);

  useEffect(() => {
    let active = true;
    const db = getSupabaseBrowserClient();
    if (!db) { setLoading(false); return; }
    void loadThreads();
    const refresh = () => { if (active) { void loadThreads(); if (selectedId) void loadMessages(selectedId); } };
    const channel = db.channel("admin-support-chat")
      .on("postgres_changes", { event: "*", schema: "public", table: "crystal_support_thread_messages" }, (payload: any) => {
        if (userId && payload?.new?.sender_id && payload.new.sender_id !== userId && typeof Notification !== "undefined" && Notification.permission === "granted") {
          try { new Notification("New investor support message", { body: "A new message has arrived in the CRYSTAL support inbox.", icon: "/icons/crystal-192.png", tag: `crystal-support-${payload.new.thread_id || "message"}` }); } catch { /* browser notification may be unavailable */ }
        }
        refresh();
      })
      .subscribe();
    const timer = window.setInterval(refresh, 30000);
    return () => { active = false; window.clearInterval(timer); void db.removeChannel(channel); };
  }, [loadThreads, loadMessages, selectedId, userId]);

  async function send(event: React.FormEvent) {
    event.preventDefault();
    const db = getSupabaseBrowserClient();
    if (!db || !selectedId || !draft.trim()) return;
    setBusy(true); setNotice("");
    const { error } = await db.rpc("admin_send_support_reply", { p_thread_id: selectedId, p_message: draft.trim() });
    setBusy(false);
    if (error) { setNotice("Reply could not be sent. The support-chat database service may not be installed yet."); return; }
    setDraft(""); await loadMessages(selectedId);
  }

  async function edit(message: Message) {
    const next = window.prompt("Edit your message:", message.message);
    if (next === null || !next.trim() || next.trim() === message.message) return;
    const db = getSupabaseBrowserClient(); if (!db) return;
    setBusy(true);
    const { error } = await db.rpc("admin_update_support_thread_message", { p_message_id: message.id, p_message: next.trim() });
    setBusy(false);
    if (error) { setNotice("Message could not be edited. Only your own sent messages can be edited."); return; }
    await loadMessages(selectedId);
  }

  async function remove(message: Message) {
    if (!window.confirm("Remove this message from the conversation? It will be soft-deleted and retained for audit purposes.")) return;
    const db = getSupabaseBrowserClient(); if (!db) return;
    setBusy(true);
    const { error } = await db.rpc("admin_soft_delete_support_thread_message", { p_message_id: message.id });
    setBusy(false);
    if (error) { setNotice("Message could not be removed. Only your own sent messages can be removed."); return; }
    await loadMessages(selectedId);
  }

  return <section className="admin-panel support-admin-chat">
    <div className="admin-panel-head"><div><h3>Investor support conversations</h3><p>Two-way support messaging. Messages sent by your support team appear on the right; investor messages appear on the left.</p></div><span className="admin-pill">{unreadTotal} unread</span></div>
    {notice && <p className="admin-help" role="status">{notice}</p>}
    {!serviceReady ? <div className="admin-empty">Chat interface prepared. Secure message storage, read receipts and real-time delivery must be installed in Supabase before conversations can be displayed or sent.</div> : <div className="support-chat-layout admin-support-chat-layout">
      <aside className="support-thread-list"><div className="support-thread-list-head"><b>Investor inbox</b><button type="button" className="admin-secondary" onClick={() => void loadThreads()} disabled={busy}>Refresh</button></div>
        {loading ? <p className="admin-empty">Loading conversations…</p> : threads.length === 0 ? <p className="admin-empty">No support conversations yet.</p> : threads.map(thread => <button type="button" key={thread.id} className={`support-thread-item ${selectedId === thread.id ? "active" : ""}`} onClick={() => { setSelectedId(thread.id); void loadMessages(thread.id); }}><b>{thread.investor_name || "Investor"}</b><small>{thread.subject}</small><small>{thread.last_message || thread.status}</small>{Number(thread.unread_count || 0) > 0 && <span className="support-unread-badge">{thread.unread_count}</span>}</button>)}
      </aside>
      <div className="support-conversation">
        {!selectedId ? <div className="admin-empty">Select an investor conversation to read and reply.</div> : <>
          <div className="support-message-list">{messages.length === 0 ? <p className="admin-empty">No messages in this conversation yet.</p> : messages.map(message => {
            const own = message.sender_id === userId;
            return <article key={message.id} className={`support-message-bubble ${own ? "sent" : "received"}`}><div className="support-message-meta">{own ? "You · Support" : "Investor"} · {new Date(message.created_at).toLocaleString()}{message.edited_at ? " · edited" : ""}</div><p>{message.deleted_at ? "This message was removed." : message.message}</p>{own && !message.deleted_at && <div className="support-message-actions"><button type="button" disabled={busy} onClick={() => void edit(message)}>Edit</button><button type="button" disabled={busy} onClick={() => void remove(message)}>Delete</button></div>}</article>;
          })}</div>
          <form className="support-reply-form" onSubmit={send}><label htmlFor="admin-support-reply">Reply to investor</label><textarea id="admin-support-reply" value={draft} onChange={e => setDraft(e.target.value)} maxLength={5000} required /><button className="admin-primary" disabled={busy}>{busy ? "Sending…" : "Send reply"}</button></form>
        </>}
      </div>
    </div>}
  </section>;
}
