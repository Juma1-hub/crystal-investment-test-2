"use client";

import { useCallback, useEffect, useState } from "react";
import { getSupabaseBrowserClient } from "@/lib/supabase";

type SupportThread = {
  id: string;
  subject: string;
  status: string;
  unread_count?: number;
  updated_at?: string;
  last_message?: string;
};
type SupportMessage = {
  id: string;
  sender_id: string;
  sender_role: string;
  message: string;
  created_at: string;
  edited_at?: string | null;
  deleted_at?: string | null;
};

export function InvestorSupportUnreadBadge() {
  const [count, setCount] = useState(0);
  useEffect(() => {
    let active = true;
    const db = getSupabaseBrowserClient();
    if (!db) return;
    const refresh = async () => {
      const { data, error } = await db.rpc("investor_get_support_unread_count");
      if (active && !error) setCount(Number(data || 0));
    };
    void refresh();
    const timer = window.setInterval(() => void refresh(), 30000);
    const channel = db.channel("investor-support-unread-count")
      .on("postgres_changes", { event: "*", schema: "public", table: "crystal_support_thread_messages" }, () => void refresh())
      .subscribe();
    return () => { active = false; window.clearInterval(timer); void db.removeChannel(channel); };
  }, []);
  if (!count) return null;
  return <span className="support-unread-badge" aria-label={`${count} unread support messages`}>{count > 99 ? "99+" : count}</span>;
}

export default function InvestorSupportInbox() {
  const [threads, setThreads] = useState<SupportThread[]>([]);
  const [messages, setMessages] = useState<SupportMessage[]>([]);
  const [selectedId, setSelectedId] = useState("");
  const [subject, setSubject] = useState("");
  const [draft, setDraft] = useState("");
  const [userId, setUserId] = useState("");
  const [notice, setNotice] = useState("");
  const [loading, setLoading] = useState(true);
  const [sending, setSending] = useState(false);
  const [serviceReady, setServiceReady] = useState(true);

  const loadThreads = useCallback(async () => {
    const db = getSupabaseBrowserClient();
    if (!db) { setLoading(false); return; }
    const { data: userData } = await db.auth.getUser();
    if (userData.user) setUserId(userData.user.id);
    const { data, error } = await db.rpc("investor_list_support_threads");
    if (error) {
      setServiceReady(false);
      setNotice("Investor support chat is awaiting its secure database tables and permissions. Your existing account and financial records are unaffected.");
    } else {
      setServiceReady(true);
      setThreads((data || []) as SupportThread[]);
      setNotice("");
    }
    setLoading(false);
  }, []);

  const loadMessages = useCallback(async (threadId: string) => {
    const db = getSupabaseBrowserClient();
    if (!db || !threadId) return;
    const { data, error } = await db.rpc("investor_list_support_thread_messages", { p_thread_id: threadId });
    if (error) { setNotice("Messages could not be loaded. The support database service may not be installed yet."); return; }
    setMessages((data || []) as SupportMessage[]);
    const { error: readError } = await db.rpc("investor_mark_support_thread_read", { p_thread_id: threadId });
    if (readError) setNotice("Messages are visible, but read receipts are not yet available.");
    await loadThreads();
  }, [loadThreads]);

  useEffect(() => {
    let active = true;
    const db = getSupabaseBrowserClient();
    if (!db) { setLoading(false); return; }
    void loadThreads();
    const refresh = () => { if (active) { void loadThreads(); if (selectedId) void loadMessages(selectedId); } };
    const channel = db.channel("investor-support-chat")
      .on("postgres_changes", { event: "*", schema: "public", table: "crystal_support_thread_messages" }, (payload: any) => {
        if (userId && payload?.new?.sender_id && payload.new.sender_id !== userId && typeof Notification !== "undefined" && Notification.permission === "granted") {
          try { new Notification("New CRYSTAL support message", { body: "You have a new reply in your investor inbox.", icon: "/icons/crystal-192.png", tag: `crystal-support-${payload.new.thread_id || "message"}` }); } catch { /* browser notification may be unavailable */ }
        }
        refresh();
      })
      .subscribe();
    const timer = window.setInterval(refresh, 30000);
    return () => { active = false; window.clearInterval(timer); void db.removeChannel(channel); };
  }, [loadThreads, loadMessages, selectedId, userId]);

  async function openThread(threadId: string) {
    setSelectedId(threadId);
    await loadMessages(threadId);
  }

  async function createThread(event: React.FormEvent) {
    event.preventDefault();
    const db = getSupabaseBrowserClient();
    if (!db || !subject.trim() || draft.trim().length < 2) return;
    setSending(true); setNotice("");
    const { data, error } = await db.rpc("investor_create_support_thread", { p_subject: subject.trim(), p_message: draft.trim() });
    setSending(false);
    if (error) { setNotice("Your message could not be submitted because the secure support-chat database service is not ready yet."); return; }
    setSubject(""); setDraft("");
    await loadThreads();
    if (typeof data === "string") await openThread(data);
  }

  async function sendReply(event: React.FormEvent) {
    event.preventDefault();
    const db = getSupabaseBrowserClient();
    if (!db || !selectedId || !draft.trim()) return;
    setSending(true); setNotice("");
    const { error } = await db.rpc("investor_send_support_message", { p_thread_id: selectedId, p_message: draft.trim() });
    setSending(false);
    if (error) { setNotice("Your reply could not be sent. Please try again when the support service is available."); return; }
    setDraft(""); await loadMessages(selectedId);
  }

  return <section className="support-chat-panel">
    <div className="support-chat-heading"><div><span className="eyebrow">INVESTOR SERVICES</span><h3>Support inbox</h3><p>Send a message to the CRYSTAL support team and follow replies here.</p></div></div>
    {notice && <p className="admin-help" role="status">{notice}</p>}
    {!serviceReady ? <form className="support-new-thread" onSubmit={createThread}>
      <p>The inbox interface is prepared, but secure messaging will become available after the database support-chat service is installed.</p>
      <label>Subject<input value={subject} onChange={e => setSubject(e.target.value)} maxLength={180} required /></label>
      <label>Message<textarea value={draft} onChange={e => setDraft(e.target.value)} maxLength={5000} required /></label>
      <button className="button button-gold" disabled>Messaging service not yet connected</button>
    </form> : <div className="support-chat-layout">
      <aside className="support-thread-list"><div className="support-thread-list-head"><b>Your conversations</b><button type="button" className="admin-secondary" onClick={() => { setSelectedId(""); setMessages([]); setDraft(""); }}>New message</button></div>
        {loading ? <p className="portal-empty">Loading conversations…</p> : threads.length === 0 ? <p className="portal-empty">No support conversations yet.</p> : threads.map(thread => <button type="button" key={thread.id} className={`support-thread-item ${selectedId === thread.id ? "active" : ""}`} onClick={() => void openThread(thread.id)}><b>{thread.subject || "Support request"}</b><small>{thread.last_message || thread.status}</small>{Number(thread.unread_count || 0) > 0 && <span className="support-unread-badge">{thread.unread_count}</span>}</button>)}
      </aside>
      <div className="support-conversation">
        {!selectedId ? <form className="support-new-thread" onSubmit={createThread}><h4>Start a conversation</h4><label>Subject<input value={subject} onChange={e => setSubject(e.target.value)} maxLength={180} required /></label><label>Message<textarea value={draft} onChange={e => setDraft(e.target.value)} maxLength={5000} required /></label><button className="button button-gold" disabled={sending}>{sending ? "Sending…" : "Send to support"}</button></form> : <>
          <div className="support-message-list">{messages.length === 0 ? <p className="portal-empty">No messages in this conversation yet.</p> : messages.map(message => <article key={message.id} className={`support-message-bubble ${message.sender_id === userId ? "sent" : "received"}`}><div className="support-message-meta">{message.sender_id === userId ? "You" : "CRYSTAL Support"} · {new Date(message.created_at).toLocaleString()}{message.edited_at ? " · edited" : ""}</div><p>{message.deleted_at ? "This message was removed." : message.message}</p></article>)}</div>
          <form className="support-reply-form" onSubmit={sendReply}><label htmlFor="investor-support-reply">Reply</label><textarea id="investor-support-reply" value={draft} onChange={e => setDraft(e.target.value)} maxLength={5000} required /><button className="button button-gold" disabled={sending}>{sending ? "Sending…" : "Send reply"}</button></form>
        </>}
      </div>
    </div>}
  </section>;
}
