import { createClient } from "https://esm.sh/@supabase/supabase-js@2.57.0";

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });
  const expected = Deno.env.get("CRON_SECRET");
  if (!expected || req.headers.get("x-cron-secret") !== expected) return new Response("Unauthorized", { status: 401 });
  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !serviceKey) return Response.json({ error: "Server configuration missing" }, { status: 503 });
  const db = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data, error } = await db.rpc("crystal_accrue_all_daily_earnings");
  if (error) return Response.json({ error: error.message }, { status: 500 });
  return Response.json({ ok: true, inserted_accrual_rows: data, completed_through_kenya_date: new Date(Date.now() + 3*60*60*1000 - 24*60*60*1000).toISOString().slice(0,10) });
});
