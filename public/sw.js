/* CRYSTAL INVESTMENTS service worker.
 * Deliberately does not cache authenticated pages, API responses, or financial data.
 */
const CACHE_NAME = "crystal-static-v1";
const OFFLINE_URL = "/offline.html";
self.addEventListener("install", (event) => {
  event.waitUntil(caches.open(CACHE_NAME).then((cache) => cache.addAll([OFFLINE_URL, "/icons/crystal-192.png"])).then(() => self.skipWaiting()));
});
self.addEventListener("activate", (event) => {
  event.waitUntil(caches.keys().then((keys) => Promise.all(keys.filter((key) => key !== CACHE_NAME).map((key) => caches.delete(key)))).then(() => self.clients.claim()));
});
self.addEventListener("fetch", (event) => {
  const request = event.request;
  const url = new URL(request.url);
  if (request.method !== "GET" || url.origin !== self.location.origin) return;
  if (url.pathname.startsWith("/admin") || url.pathname.startsWith("/investor/notifications") || url.pathname.startsWith("/api") || url.pathname.includes("supabase")) return;
  if (request.mode === "navigate") {
    event.respondWith(fetch(request).catch(() => caches.match(OFFLINE_URL)));
    return;
  }
  if (url.pathname.startsWith("/_next/static/") || url.pathname.startsWith("/icons/")) {
    event.respondWith(caches.match(request).then((cached) => cached || fetch(request).then((response) => {
      if (response.ok) { const copy = response.clone(); caches.open(CACHE_NAME).then((cache) => cache.put(request, copy)); }
      return response;
    })));
  }
});

// Web-push delivery. The server sends only notifications to devices with an active subscription.
self.addEventListener("push", (event) => {
  event.waitUntil((async () => {
    let payload = {};
    if (event.data) {
      const raw = await event.data.text();
      try { const parsed = JSON.parse(raw); payload = parsed && typeof parsed === "object" ? parsed : { body: String(parsed ?? raw) }; } catch { payload = { body: raw }; }
    }
    const title = String(payload.title || "CRYSTAL INVESTMENTS");
    const options = {
      body: String(payload.body || "You have a new account update."),
      icon: "/icons/crystal-192.png",
      badge: "/icons/crystal-192.png",
      tag: String(payload.tag || "crystal-general-notification"),
      data: { url: typeof payload.url === "string" && payload.url.startsWith("/") ? payload.url : "/investor/notifications" },
      renotify: false,
    };
    await self.registration.showNotification(title, options);
  })());
});

self.addEventListener("notificationclick", (event) => {
  event.notification.close();
  const destination = event.notification.data && typeof event.notification.data.url === "string"
    ? event.notification.data.url
    : "/investor/notifications";
  event.waitUntil(self.clients.matchAll({ type: "window", includeUncontrolled: true }).then((clients) => {
    for (const client of clients) {
      if ("focus" in client) {
        if ("navigate" in client) void client.navigate(destination);
        return client.focus();
      }
    }
    return self.clients.openWindow(destination);
  }));
});
