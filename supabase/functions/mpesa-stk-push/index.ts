import { createClient } from "https://esm.sh/@supabase/supabase-js@2.57.0";

const corsHeaders = (origin: string | null) => ({
  "access-control-allow-origin": Deno.env.get("APP_ORIGIN") || "null",
  "access-control-allow-headers": "authorization, x-client-info, apikey, content-type",
  "access-control-allow-methods": "POST, OPTIONS",
  "access-control-max-age": "86400",
  "vary": "Origin",
});
const json = (body: unknown, status = 200, origin: string | null = null) => new Response(JSON.stringify(body), {
  status, headers: { ...corsHeaders(origin), "content-type": "application/json", "cache-control": "no-store" },
});
const normalizePhone = (value: string) => {
  const compact = value.replace(/[\s-]/g, "");
  if (/^\+254[17]\d{8}$/.test(compact)) return compact.slice(1);
  if (/^0[17]\d{8}$/.test(compact)) return `254${compact.slice(1)}`;
  if (/^254[17]\d{8}$/.test(compact)) return compact;
  throw new Error("Enter a valid Kenyan phone number beginning +254, 07 or 01.");
};
const timestamp = () => {
  const d = new Date();
  return `${d.getUTCFullYear()}${String(d.getUTCMonth()+1).padStart(2,"0")}${String(d.getUTCDate()).padStart(2,"0")}${String(d.getUTCHours()).padStart(2,"0")}${String(d.getUTCMinutes()).padStart(2,"0")}${String(d.getUTCSeconds()).padStart(2,"0")}`;
};

Deno.serve(async (req) => {
  const origin = req.headers.get("origin");
  const allowedOrigin = Deno.env.get("APP_ORIGIN");
  if (!allowedOrigin) return json({ error: "Payment endpoint origin is not configured." }, 503, origin);
  if (!origin || origin !== allowedOrigin) return json({ error: "Origin not allowed" }, 403, origin);
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders(origin) });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405, origin);
  const authorization = req.headers.get("authorization");
  if (!authorization?.startsWith("Bearer ")) return json({ error: "Authentication required" }, 401, origin);

  const url = Deno.env.get("SUPABASE_URL")!;
  const anon = Deno.env.get("SUPABASE_ANON_KEY") ?? Deno.env.get("SUPABASE_PUBLISHABLE_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const consumerKey = Deno.env.get("MPESA_CONSUMER_KEY");
  const consumerSecret = Deno.env.get("MPESA_CONSUMER_SECRET");
  const shortcode = Deno.env.get("MPESA_SHORTCODE");
  const passkey = Deno.env.get("MPESA_PASSKEY");
  const callbackUrl = Deno.env.get("MPESA_CALLBACK_URL");
  const environment = (Deno.env.get("MPESA_ENV") ?? "sandbox").toLowerCase();
  const transactionType = Deno.env.get("MPESA_TRANSACTION_TYPE") ?? "CustomerPayBillOnline";
  if (!anon || !serviceKey || !consumerKey || !consumerSecret || !shortcode || !passkey || !callbackUrl) {
    return json({ error: "M-Pesa provider is not configured. Your account has not been charged." }, 503, origin);
  }
  if (!callbackUrl.startsWith("https://") || !["sandbox", "production"].includes(environment)) {
    return json({ error: "M-Pesa provider configuration is invalid." }, 503, origin);
  }

  const userClient = createClient(url, anon, { global: { headers: { Authorization: authorization } }, auth: { persistSession: false } });
  const service = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: userData, error: userError } = await userClient.auth.getUser();
  if (userError || !userData.user) return json({ error: "Your sign-in session is invalid. Please sign in again." }, 401, origin);

  let depositId: string | null = null;
  let stkRequestStarted = false;
  try {
    const body = await req.json();
    const amount = Number(body?.amount);
    const phone = normalizePhone(String(body?.phone ?? ""));
    const clientRequestId = String(body?.clientRequestId ?? "");
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(clientRequestId)) return json({ error: "A valid request id is required." }, 400, origin);
    if (!Number.isSafeInteger(amount) || amount <= 0) return json({ error: "M-Pesa STK Push requires a positive whole-number KES amount." }, 400, origin);

    const { data: requestId, error: requestError } = await userClient.rpc("investor_submit_deposit", {
      p_amount: amount, p_currency: "KES", p_method: "M-Pesa prompt request", p_reference: "", p_sender_name: `+${phone}`, p_client_request_id: clientRequestId,
    });
    if (requestError || !requestId) return json({ error: requestError?.message ?? "Could not create the pending deposit request." }, 400, origin);
    depositId = requestId as string;

    const { data: existingRequest, error: existingError } = await service.from("deposit_requests").select("provider_status,provider_checkout_request_id").eq("id", depositId).eq("investor_id", userData.user.id).single();
    if (existingError) throw new Error("Could not verify the existing M-Pesa request state. Contact support before retrying.");
    if (existingRequest?.provider_checkout_request_id && ["prompt_sent","verified","review_required"].includes(existingRequest.provider_status)) {
      return json({ ok: true, deposit_request_id: depositId, checkout_request_id: existingRequest.provider_checkout_request_id, message: "An M-Pesa prompt has already been sent for this request. Check your phone; do not submit a duplicate request." }, 200, origin);
    }
    if (existingRequest?.provider_status === "review_required") {
      return json({ ok: false, error: "The provider may have accepted this request but its reference could not be saved. Contact support; do not retry this payment." }, 409, origin);
    }

    const base = environment === "production" ? "https://api.safaricom.co.ke" : "https://sandbox.safaricom.co.ke";
    const basic = btoa(`${consumerKey}:${consumerSecret}`);
    const tokenResponse = await fetch(`${base}/oauth/v1/generate?grant_type=client_credentials`, {
      headers: { Authorization: `Basic ${basic}` },
    });
    const tokenData = await tokenResponse.json();
    if (!tokenResponse.ok || !tokenData.access_token) throw new Error("Could not authenticate with the M-Pesa provider.");

    const time = timestamp();
    const password = btoa(`${shortcode}${passkey}${time}`);
    stkRequestStarted = true;
    const stkResponse = await fetch(`${base}/mpesa/stkpush/v1/processrequest`, {
      method: "POST",
      headers: { Authorization: `Bearer ${tokenData.access_token}`, "content-type": "application/json" },
      body: JSON.stringify({
        BusinessShortCode: shortcode,
        Password: password,
        Timestamp: time,
        TransactionType: transactionType,
        Amount: amount,
        PartyA: phone,
        PartyB: shortcode,
        PhoneNumber: phone,
        CallBackURL: callbackUrl,
        AccountReference: `CRYSTAL-${depositId.slice(0, 12)}`,
        TransactionDesc: "Crystal Investments deposit",
      }),
    });
    const stkData = await stkResponse.json();
    if (!stkResponse.ok || String(stkData.ResponseCode) !== "0" || !stkData.CheckoutRequestID) {
      await service.from("deposit_requests").update({ provider_status: "request_failed" }).eq("id", depositId).eq("investor_id", userData.user.id);
      stkRequestStarted = false;
      throw new Error(stkData.errorMessage || stkData.ResponseDescription || "M-Pesa did not accept the STK Push request.");
    }

    const { error: saveError } = await service.from("deposit_requests").update({
      provider_checkout_request_id: stkData.CheckoutRequestID,
      provider_merchant_request_id: stkData.MerchantRequestID ?? null,
      provider_status: "prompt_sent",
      provider_phone: phone,
    }).eq("id", depositId).eq("investor_id", userData.user.id);
    if (saveError) {
      await service.from("deposit_requests").update({ provider_status: "review_required" }).eq("id", depositId).eq("investor_id", userData.user.id);
      return json({ ok: false, error: "The provider accepted the prompt, but its reference could not be saved. Contact support; do not retry this payment." }, 409, origin);
    }

    return json({ ok: true, deposit_request_id: depositId, checkout_request_id: stkData.CheckoutRequestID, message: "M-Pesa prompt sent. Complete the payment on your phone; funds are not credited until provider verification and the approved review workflow." }, 200, origin);
  } catch (error) {
    if (depositId) {
      await service.from("deposit_requests").update({ provider_status: stkRequestStarted ? "review_required" : "request_failed" }).eq("id", depositId).eq("investor_id", userData.user.id);
    }
    return json({ error: error instanceof Error ? error.message : "M-Pesa request failed. No account credit was made." }, 400, origin);
  }
});
