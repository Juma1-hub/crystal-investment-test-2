"use client";
import { useCallback, useEffect, useState } from "react";
import { Bell, BellOff } from "lucide-react";
import { getSupabaseBrowserClient } from "@/lib/supabase";

function decodeVapidKey(value: string) {
  const padding = "=".repeat((4 - value.length % 4) % 4);
  const base64 = (value + padding).replace(/-/g, "+").replace(/_/g, "/");
  const raw = window.atob(base64);
  return Uint8Array.from([...raw].map(char => char.charCodeAt(0)));
}

export default function InvestorNotificationSettings() {
  const [permission, setPermission] = useState<NotificationPermission | "unsupported">("default");
  const [subscribed, setSubscribed] = useState(false);
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState("");
  const vapidKey = process.env.NEXT_PUBLIC_VAPID_PUBLIC_KEY || "";

  const registerDevice = useCallback(async () => {
    const db = getSupabaseBrowserClient();
    if (!db || !vapidKey || !("serviceWorker" in navigator) || !("PushManager" in window) || typeof Notification === "undefined") return false;
    const registration = await navigator.serviceWorker.ready;
    let subscription = await registration.pushManager.getSubscription();
    if (!subscription) subscription = await registration.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: decodeVapidKey(vapidKey) as BufferSource });
    const { error } = await db.rpc("investor_register_push_subscription", { p_subscription: subscription.toJSON() });
    if (error) return false;
    setSubscribed(true);
    return true;
  }, [vapidKey]);

  useEffect(() => {
    if (typeof Notification === "undefined") { setPermission("unsupported"); return; }
    setPermission(Notification.permission);
    if (Notification.permission === "granted") {
      void registerDevice().then(ok => { if (!ok) setNotice("Notifications could not be activated on this device. Please try again."); });
    }
  }, [registerDevice]);

  async function enable() {
    if (typeof Notification === "undefined") { setPermission("unsupported"); return; }
    if (!vapidKey) { setNotice("Notifications are unavailable on this device right now. Please try again later."); return; }
    setBusy(true); setNotice("");
    try {
      const result = await Notification.requestPermission();
      setPermission(result);
      if (result !== "granted") { setNotice("Notifications were not enabled. You can change this in your browser settings."); return; }
      const ok = await registerDevice();
      if (!ok) { setNotice("Notifications could not be activated on this device. Please try again."); return; }
      setNotice("Notifications are enabled on this device.");
    } catch {
      setNotice("Notifications could not be activated on this device. Please try again.");
    } finally { setBusy(false); }
  }

  async function disable() {
    const db = getSupabaseBrowserClient();
    setBusy(true); setNotice("");
    try {
      const registration = await navigator.serviceWorker.ready;
      const subscription = await registration.pushManager.getSubscription();
      if (subscription) {
        const { error } = db ? await db.rpc("investor_remove_push_subscription", { p_endpoint: subscription.endpoint }) : { error: new Error("Unavailable") };
        if (error) { setNotice("Notifications could not be disabled. Please try again."); return; }
        await subscription.unsubscribe();
      }
      setSubscribed(false); setNotice("Notifications have been disabled on this device.");
    } catch { setNotice("Notifications could not be disabled. Please try again."); }
    finally { setBusy(false); }
  }

  return <section className="admin-panel investor-notification-settings"><div className="admin-panel-head"><div><h3>Device notifications</h3><p>Receive important CRYSTAL account and support updates on this device.</p></div>{subscribed ? <Bell size={22}/> : <BellOff size={22}/>}</div>
    <p className="admin-help">Permission: <b>{permission === "unsupported" ? "Not supported by this browser" : permission}</b> · This device: <b>{subscribed ? "Enabled" : "Not enabled"}</b></p>
    {!subscribed ? <button className="button button-gold" type="button" onClick={enable} disabled={busy || permission === "unsupported"}>{busy ? "Enabling…" : "Enable notifications"}</button> : <button className="admin-secondary" type="button" onClick={disable} disabled={busy}>{busy ? "Updating…" : "Disable notifications on this device"}</button>}
    {notice && <p className="admin-help" role="status">{notice}</p>}
  </section>;
}
