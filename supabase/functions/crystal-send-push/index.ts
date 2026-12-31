import { createClient } from "npm:@supabase/supabase-js@2";
import webpush from "npm:web-push@3.6.7";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { ...corsHeaders, "Content-Type": "application/json" } });

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (request.method !== "POST") return json(405, { error: "Method not allowed" });

  const supabaseUrl = Deno.env.get("SUPABASE_URL") || "";
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY") || "";
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";
  const authorization = request.headers.get("Authorization");
  if (!supabaseUrl || !anonKey || !serviceRoleKey || !authorization) {
    return json(503, { error: "Notification delivery is temporarily unavailable" });
  }

  const userClient = createClient(supabaseUrl, anonKey, { global: { headers: { Authorization: authorization } }, auth: { persistSession: false, autoRefreshToken: false } });
  const { data: userData, error: userError } = await userClient.auth.getUser();
  if (userError || !userData.user) return json(401, { error: "Authentication required" });
  const { data: isSupaAdmin, error: adminError } = await userClient.rpc("crystal_is_supa_admin_v2");
  if (adminError || isSupaAdmin !== true) return json(403, { error: "Supa Admin permission required" });

  let payload: { notification_id?: string };
  try { payload = await request.json(); } catch { return json(400, { error: "Invalid request" }); }
  const notificationId = String(payload.notification_id || "");
  if (!/^[0-9a-f-]{36}$/i.test(notificationId)) return json(400, { error: "Invalid notification" });

  const service = createClient(supabaseUrl, serviceRoleKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: vapidConfig, error: vapidError } = await service.rpc("crystal_get_push_vapid_config");
  if (vapidError || !vapidConfig?.public_key || !vapidConfig?.private_key || !vapidConfig?.subject) {
    return json(503, { error: "Secure web-push delivery keys are not configured" });
  }
  // Atomically claim a queued notification. A repeated request for the same ID
  // must never send the same announcement to every device a second time.
  const { data: notification, error: notificationError } = await service
    .from("crystal_general_notifications")
    .update({ status: "sending" })
    .eq("id", notificationId)
    .eq("status", "queued")
    .select("id,title,body")
    .maybeSingle();
  if (notificationError) return json(503, { error: "Notification delivery is temporarily unavailable" });
  if (!notification) return json(409, { error: "This notification has already been claimed or delivered" });

  const { data: subscriptions, error: subscriptionError } = await service
    .from("crystal_push_subscriptions")
    .select("id,user_id,endpoint,subscription")
    .is("disabled_at", null);
  if (subscriptionError) {
    await service.from("crystal_general_notifications").update({
      status: "failed", completed_at: new Date().toISOString(),
    }).eq("id", notification.id).eq("status", "sending");
    return json(503, { error: "Notification delivery is temporarily unavailable" });
  }

  webpush.setVapidDetails(String(vapidConfig.subject), String(vapidConfig.public_key), String(vapidConfig.private_key));
  let delivered = 0;
  let failed = 0;
  const expired: string[] = [];
  for (const item of subscriptions || []) {
    try {
      await webpush.sendNotification(item.subscription, JSON.stringify({
        title: notification.title,
        body: notification.body,
        tag: `crystal-general-${notification.id}`,
        url: "/investor/notifications",
      }));
      delivered += 1;
    } catch (error) {
      failed += 1;
      const statusCode = Number((error as { statusCode?: number })?.statusCode || 0);
      if (statusCode === 404 || statusCode === 410) expired.push(item.id);
    }
  }

  if (expired.length) {
    await service.from("crystal_push_subscriptions").update({ disabled_at: new Date().toISOString(), updated_at: new Date().toISOString() }).in("id", expired);
  }
  const status = failed === 0 ? "sent" : delivered > 0 ? "partial" : "failed";
  await service.from("crystal_general_notifications").update({
    status,
    delivered_count: delivered,
    failed_count: failed,
    completed_at: new Date().toISOString(),
  }).eq("id", notification.id);

  return json(200, { ok: true, delivered, failed, expired: expired.length, queued: (subscriptions || []).length });
});
