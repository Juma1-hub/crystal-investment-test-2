"use client";
import { useEffect, useState } from "react";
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

  useEffect(() => {
    if (typeof Notification === "undefined") { setPermission("unsupported"); return; }
    setPermission(Notification.permission);
    if ("serviceWorker" in navigator) {
      void navigator.serviceWorker.ready.then(registration => registration.pushManager.getSubscription()).then(subscription => setSubscribed(Boolean(subscription))).catch(() => undefined);
    }
  }, []);

  async function enable() {
    const db = getSupabaseBrowserClient();
    if (!db) { setNotice("Please sign in again before enabling notifications."); return; }
    if (!vapidKey) { setNotice("Push notifications have not been configured on the server yet. Your device has not been registered."); return; }
    if (!("serviceWorker" in navigator) || !("PushManager" in window) || typeof Notification === "undefined") { setNotice("This browser does not support web push notifications."); return; }
    setBusy(true); setNotice("");
    try {
      const result = await Notification.requestPermission();
      setPermission(result);
      if (result !== "granted") { setNotice("Notification permission was not granted. You can enable it later in your browser settings."); return; }
      const registration = await navigator.serviceWorker.ready;
      let subscription = await registration.pushManager.getSubscription();
      if (!subscription) subscription = await registration.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: decodeVapidKey(vapidKey) as BufferSource });
      const { error } = await db.rpc("investor_register_push_subscription", { p_subscription: subscription.toJSON() });
      if (error) {
        await subscription.unsubscribe();
        setSubscribed(false);
        setNotice("Browser permission is enabled, but the secure notification service is not installed in the database yet. No push subscription was saved.");
      } else {
        setSubscribed(true);
        setNotice("Notifications are enabled for this device.");
      }
    } catch {
      setNotice("We could not register this device for notifications. Please try again later.");
    } finally { setBusy(false); }
  }

  async function disable() {
    const db = getSupabaseBrowserClient();
    setBusy(true); setNotice("");
    try {
      const registration = await navigator.serviceWorker.ready;
      const subscription = await registration.pushManager.getSubscription();
      if (subscription) {
        const { error } = db ? await db.rpc("investor_remove_push_subscription", { p_endpoint: subscription.endpoint }) : { error: new Error("Not signed in") };
        if (error) { setNotice("The notification subscription could not be removed from your account."); return; }
        await subscription.unsubscribe();
      }
      setSubscribed(false); setNotice("Notifications have been disabled for this device.");
    } catch { setNotice("We could not disable notifications on this device."); }
    finally { setBusy(false); }
  }

  return <section className="admin-panel investor-notification-settings"><div className="admin-panel-head"><div><h3>Device notifications</h3><p>Receive important CRYSTAL account and support updates on this device.</p></div>{subscribed ? <Bell size={22}/> : <BellOff size={22}/>}</div>
    <p className="admin-help">Browser permission: <b>{permission === "unsupported" ? "Not supported" : permission}</b> · Device subscription: <b>{subscribed ? "Registered" : "Not registered"}</b></p>
    {!subscribed ? <button className="button button-gold" type="button" onClick={enable} disabled={busy || permission === "unsupported"}>{busy ? "Enabling…" : "Enable notifications"}</button> : <button className="admin-secondary" type="button" onClick={disable} disabled={busy}>{busy ? "Updating…" : "Disable notifications on this device"}</button>}
    {notice && <p className="admin-help" role="status">{notice}</p>}
    {!vapidKey && <p className="admin-help">Delivery is pending server configuration. The public VAPID key and secure subscription endpoint must be configured before push notifications can be delivered.</p>}
  </section>;
}
