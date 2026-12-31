"use client";

import { useCallback, useEffect, useState } from "react";
import { MessageCircle, Plus, Send } from "lucide-react";
import { getSupabaseBrowserClient } from "@/lib/supabase";

type Thread = { id: string; subject: string; status: string; unread_count?: number; updated_at?: string; last_message?: string };
type Message = { id: string; sender_id: string; sender_role: string; message: string; created_at: string; edited_at?: string | null; deleted_at?: string | null };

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
    return () => { active = false; window.clearInterval(timer); };
  }, []);
  return count > 0 ? <span className="support-unread-badge" aria-label={`${count} unread messages`}>{count > 99 ? "99+" : count}</span> : null;
}

export default function InvestorSupportInbox() {
  const [threads, setThreads] = useState<Thread[]>([]);
  const [messages, setMessages] = useState<Message[]>([]);
  const [selectedId, setSelectedId] = useState("");
  const [subject, setSubject] = useState("");
  const [draft, setDraft] = useState("");
  const [userId, setUserId] = useState("");
  const [status, setStatus] = useState("");
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);

  const loadThreads = useCallback(async () => {
    const db = getSupabaseBrowserClient();
    if (!db) { setStatus("The support service is unavailable. Please sign in again."); setLoading(false); return; }
    const [{ data: auth, error: authError }, { data, error }] = await Promise.all([db.auth.getUser(), db.rpc("investor_list_support_threads")]);
    if (auth.user) setUserId(auth.user.id);
    if (authError || !auth.user) setStatus("Your session has expired. Please sign in again.");
    else if (error) setStatus(`Support conversations could not be loaded: ${error.message}`);
    else { setThreads((data || []) as Thread[]); setStatus(""); }
    setLoading(false);
  }, []);

  const loadMessages = useCallback(async (threadId: string) => {
    const db = getSupabaseBrowserClient();
    if (!db || !threadId) return;
    const { data, error } = await db.rpc("investor_list_support_thread_messages", { p_thread_id: threadId });
    if (error) { setStatus(`Messages could not be loaded: ${error.message}`); return; }
    setMessages((data || []) as Message[]);
    const { error: readError } = await db.rpc("investor_mark_support_thread_read", { p_thread_id: threadId });
    if (readError) setStatus(`Messages loaded, but the read status could not be updated: ${readError.message}`);
    await loadThreads();
  }, [loadThreads]);

  useEffect(() => {
    let active = true;
    void loadThreads();
    const db = getSupabaseBrowserClient();
    const refresh = () => { if (active) { void loadThreads(); if (selectedId) void loadMessages(selectedId); } };
    const channel = db?.channel("crystal-investor-support-live")
      .on("postgres_changes", { event: "*", schema: "public", table: "crystal_support_threads" }, refresh)
      .on("postgres_changes", { event: "*", schema: "public", table: "crystal_support_thread_messages" }, refresh)
      .subscribe();
    const timer = window.setInterval(refresh, 30000);
    return () => { active = false; window.clearInterval(timer); if (db && channel) void db.removeChannel(channel); };
  }, [loadThreads, loadMessages, selectedId]);

  async function createThread(event: React.FormEvent) {
    event.preventDefault();
    const db = getSupabaseBrowserClient();
    if (!db) { setStatus("The support service is unavailable. Please sign in again."); return; }
    if (!subject.trim() || !draft.trim()) { setStatus("Enter a subject and message before sending."); return; }
    setBusy(true); setStatus("");
    const { data, error } = await db.rpc("investor_create_support_thread", { p_subject: subject.trim(), p_message: draft.trim() });
    setBusy(false);
    if (error || !data) { setStatus(`Your support request could not be created: ${error?.message || "No conversation ID was returned."}`); return; }
    setSubject(""); setDraft(""); setStatus("Success");
    const id = typeof data === "string" ? data : (data as any).id;
    await loadThreads();
    if (id) { setSelectedId(id); await loadMessages(id); }
  }

  async function sendReply(event: React.FormEvent) {
    event.preventDefault();
    const db = getSupabaseBrowserClient();
    if (!db) { setStatus("The support service is unavailable. Please sign in again."); return; }
    if (!selectedId || !draft.trim()) { setStatus("Enter a message before sending."); return; }
    setBusy(true); setStatus("");
    const { error } = await db.rpc("investor_send_support_message", { p_thread_id: selectedId, p_message: draft.trim() });
    setBusy(false);
    if (error) { setStatus(`Your reply could not be sent: ${error.message}`); return; }
    setDraft(""); setStatus("Success"); await loadMessages(selectedId);
  }

  return <section className="support-chat-panel investor-chat-workspace">
    <header className="support-chat-heading"><div><span className="eyebrow">INVESTOR SERVICES</span><h3>Support inbox</h3><p>Private conversations with the CRYSTAL support team.</p></div><MessageCircle size={25}/></header>
    {status && <p className={`action-result ${status === "Success" ? "success" : "failed"}`} role="status">{status}</p>}
    <div className="support-chat-layout">
      <aside className="support-thread-list"><div className="support-thread-list-head"><b>Conversations</b><button type="button" className="admin-secondary" onClick={() => { setSelectedId(""); setMessages([]); setDraft(""); setStatus(""); }}><Plus size={14}/> New</button></div>
        {loading ? <p className="portal-empty">Loading…</p> : threads.length === 0 ? <p className="portal-empty">No conversations</p> : threads.map(thread => <button type="button" key={thread.id} className={`support-thread-item ${selectedId === thread.id ? "active" : ""}`} onClick={() => { setSelectedId(thread.id); void loadMessages(thread.id); }}><b>{thread.subject || "Support request"}</b><small>{thread.last_message || thread.status}</small>{Number(thread.unread_count || 0) > 0 && <span className="support-unread-badge">{thread.unread_count}</span>}</button>)}
      </aside>
      <div className="support-conversation">
        {!selectedId ? <form className="support-new-thread" onSubmit={createThread}><h4>Start a conversation</h4><label>Subject<input value={subject} onChange={e => setSubject(e.target.value)} maxLength={180} required/></label><label>Message<textarea value={draft} onChange={e => setDraft(e.target.value)} maxLength={5000} required/></label><button className="button button-gold" disabled={busy}><Send size={15}/>{busy ? "Sending…" : "Send message"}</button></form> : <>
          <div className="support-message-list">{messages.length === 0 ? <p className="portal-empty">No messages yet</p> : messages.map(message => <article key={message.id} className={`support-message-bubble ${message.sender_id === userId ? "sent" : "received"}`}><div className="support-message-meta">{message.sender_id === userId ? "You" : "CRYSTAL Support"} · {new Date(message.created_at).toLocaleString()}</div><p>{message.deleted_at ? "Message removed" : message.message}</p></article>)}</div>
          <form className="support-reply-form" onSubmit={sendReply}><label htmlFor="investor-support-reply">Message</label><textarea id="investor-support-reply" value={draft} onChange={e => setDraft(e.target.value)} maxLength={5000} required/><button className="button button-gold" disabled={busy}><Send size={15}/>{busy ? "Sending…" : "Send"}</button></form>
        </>}
      </div>
    </div>
  </section>;
}
