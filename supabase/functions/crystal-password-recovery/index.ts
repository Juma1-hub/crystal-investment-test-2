import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};
function reply(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), { status, headers: corsHeaders });
}
Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return reply(405, { error: "Method not allowed." });
  const authorization = req.headers.get("Authorization") || "";
  const match = authorization.match(/^Bearer\s+(.+)$/i);
  if (!match) return reply(401, { error: "Open the recovery link from your email and try again." });
  let body: { password?: unknown };
  try { body = await req.json(); } catch { return reply(400, { error: "A new password is required." }); }
  const password = typeof body.password === "string" ? body.password : "";
  if (password.length < 10 || password.length > 128) return reply(400, { error: "Use a password between 10 and 128 characters." });

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const publishableKey = Deno.env.get("SUPABASE_ANON_KEY") || "";
  const secretKeysRaw = Deno.env.get("SUPABASE_SECRET_KEYS");
  let serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";
  if (!serviceRoleKey && secretKeysRaw) {
    try { serviceRoleKey = JSON.parse(secretKeysRaw).default || ""; } catch { /* no secret key available */ }
  }
  if (!supabaseUrl || !publishableKey || !serviceRoleKey) {
    console.error("Password recovery function is missing required server configuration.");
    return reply(500, { error: "Password recovery is temporarily unavailable. Please try again later." });
  }

  const userClient = createClient(supabaseUrl, publishableKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });
  const { data: claimsData, error: claimsError } = await userClient.auth.getClaims(match[1]);
  if (claimsError || !claimsData?.claims?.sub || claimsData.claims.role !== "authenticated") {
    return reply(401, { error: "Your recovery session is invalid or has expired. Request a new recovery email." });
  }
  const amr = Array.isArray(claimsData.claims.amr) ? claimsData.claims.amr : [];
  const emailVerifiedSession = amr.some((entry: unknown) =>
    typeof entry === "object" && entry !== null && "method" in entry &&
    ((entry as { method?: unknown }).method === "otp" || (entry as { method?: unknown }).method === "recovery")
  );
  if (!emailVerifiedSession) {
    return reply(403, { error: "For security, open this page from a verified password-recovery email link." });
  }

  const adminClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });
  const { error: updateError } = await adminClient.auth.admin.updateUserById(String(claimsData.claims.sub), { password });
  if (updateError) {
    console.error("Password recovery update failed:", updateError.code || updateError.name);
    return reply(400, { error: "We couldn't update the password. Request a fresh recovery email and try again." });
  }
  return reply(200, { success: true, message: "Your password has been updated. You can now sign in." });
});
