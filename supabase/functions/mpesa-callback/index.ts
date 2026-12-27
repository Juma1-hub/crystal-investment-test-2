import { createClient } from "https://esm.sh/@supabase/supabase-js@2.57.0";

const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { "content-type": "application/json", "cache-control": "no-store" },
});
const normalizePhone = (value: unknown) => String(value ?? "").replace(/[\s-]/g, "").replace(/^\+/, "");
const timestamp = () => {
  const d = new Date();
  return `${d.getUTCFullYear()}${String(d.getUTCMonth()+1).padStart(2,"0")}${String(d.getUTCDate()).padStart(2,"0")}${String(d.getUTCHours()).padStart(2,"0")}${String(d.getUTCMinutes()).padStart(2,"0")}${String(d.getUTCSeconds()).padStart(2,"0")}`;
};

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ ResultCode: 1, ResultDesc: "Method not allowed" }, 405);
  const serviceUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const consumerKey = Deno.env.get("MPESA_CONSUMER_KEY");
  const consumerSecret = Deno.env.get("MPESA_CONSUMER_SECRET");
  const shortcode = Deno.env.get("MPESA_SHORTCODE");
  const passkey = Deno.env.get("MPESA_PASSKEY");
  const environment = (Deno.env.get("MPESA_ENV") ?? "sandbox").toLowerCase();
  if (!serviceUrl || !serviceKey || !consumerKey || !consumerSecret || !shortcode || !passkey || !["sandbox","production"].includes(environment)) {
    return json({ ResultCode: 1, ResultDesc: "Provider verification is not configured" }, 503);
  }
  try {
    const callback = await req.json();
    const stk = callback?.Body?.stkCallback;
    const checkoutId = String(stk?.CheckoutRequestID ?? "");
    if (!checkoutId) return json({ ResultCode: 0, ResultDesc: "Accepted" });
    const db = createClient(serviceUrl, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: deposit, error: findError } = await db.from("deposit_requests")
      .select("id,investor_id,amount,currency,status,sender_name,provider_phone,provider_status,provider_checkout_request_id,provider_merchant_request_id")
      .eq("provider_checkout_request_id", checkoutId).maybeSingle();
    if (findError || !deposit) return json({ ResultCode: 0, ResultDesc: "Accepted" });
    if (deposit.provider_status === "verified") return json({ ResultCode: 0, ResultDesc: "Already verified" });

    const base = environment === "production" ? "https://api.safaricom.co.ke" : "https://sandbox.safaricom.co.ke";
    const tokenResponse = await fetch(`${base}/oauth/v1/generate?grant_type=client_credentials`, {
      headers: { Authorization: `Basic ${btoa(`${consumerKey}:${consumerSecret}`)}` },
    });
    const tokenData = await tokenResponse.json();
    if (!tokenResponse.ok || !tokenData.access_token) throw new Error("M-Pesa query authentication failed");
    const time = timestamp();
    const password = btoa(`${shortcode}${passkey}${time}`);
    const queryResponse = await fetch(`${base}/mpesa/stkpushquery/v1/query`, {
      method: "POST",
      headers: { Authorization: `Bearer ${tokenData.access_token}`, "content-type": "application/json" },
      body: JSON.stringify({ BusinessShortCode: shortcode, Password: password, Timestamp: time, CheckoutRequestID: checkoutId }),
    });
    const query = await queryResponse.json();
    if (!queryResponse.ok || String(query.ResponseCode) !== "0") throw new Error("M-Pesa transaction status could not be verified yet");

    // ResponseCode=0 means the query request was accepted; ResultCode is the
    // provider's actual transaction outcome. Never mark a payment verified
    // from the unsigned callback ResultCode alone.
    const callbackResultCode = stk?.ResultCode === undefined || stk?.ResultCode === null ? null : String(stk.ResultCode);
    const queryResultCode = query.ResultCode === undefined || query.ResultCode === null ? null : String(query.ResultCode);
    const queryCheckoutMatches = String(query.CheckoutRequestID ?? "") === checkoutId;
    const queryMerchantMatches = !deposit.provider_merchant_request_id ||
      String(query.MerchantRequestID ?? "") === String(deposit.provider_merchant_request_id);
    const callbackMerchantMatches = !deposit.provider_merchant_request_id ||
      String(stk?.MerchantRequestID ?? "") === String(deposit.provider_merchant_request_id);
    const metadataItems = Array.isArray(stk?.CallbackMetadata?.Item) ? stk.CallbackMetadata.Item : [];
    const metadata = Object.fromEntries(metadataItems.map((item: any) => [String(item.Name), item.Value]));
    const amount = Number(metadata.Amount ?? 0);
    const receipt = String(metadata.MpesaReceiptNumber ?? "");
    const callbackPhone = normalizePhone(metadata.PhoneNumber);
    const expectedPhone = normalizePhone(deposit.provider_phone || deposit.sender_name);
    const callbackOutcomeMatchesQuery = callbackResultCode !== null && callbackResultCode === queryResultCode;
    const requestStillReviewable = ["pending","submitted","under review","under_review"].includes(String(deposit.status ?? "").toLowerCase());
    const success = queryResultCode === "0" && callbackOutcomeMatchesQuery &&
      queryCheckoutMatches && queryMerchantMatches && callbackMerchantMatches &&
      deposit.currency === "KES" && requestStillReviewable &&
      amount === Number(deposit.amount) && receipt.length >= 6 && callbackPhone === expectedPhone;
    const terminalFailure = queryResultCode !== null && queryResultCode !== "0" && callbackOutcomeMatchesQuery &&
      queryCheckoutMatches && queryMerchantMatches && callbackMerchantMatches && requestStillReviewable;
    const status = success ? "verified" : terminalFailure ? "rejected" : "review_required";
    const providerEventId = `${checkoutId}:query-${queryResultCode ?? "pending"}:callback-${callbackResultCode ?? "pending"}:${receipt || "none"}`;
    const safePayload = {
      checkout_request_id: checkoutId,
      merchant_request_id: String(stk?.MerchantRequestID ?? ""),
      callback_result_code: callbackResultCode,
      query_result_code: queryResultCode,
      amount: Number.isFinite(amount) ? amount : null,
      receipt: receipt || null,
      phone: callbackPhone || null,
      result_description: String(query.ResultDesc ?? stk?.ResultDesc ?? ""),
    };
    const { error: eventError } = await db.from("crystal_deposit_verification_events").upsert({
      provider: "safaricom_daraja", provider_event_id: providerEventId,
      deposit_request_id: deposit.id, provider_reference: receipt,
      verification_status: status, payload: safePayload,
    }, { onConflict: "provider,provider_event_id", ignoreDuplicates: true });
    if (eventError) throw new Error("Could not save provider verification evidence");

    const { error: updateError } = await db.from("deposit_requests").update({
      provider_status: status,
      provider_receipt: receipt || null,
      provider_verified_at: success ? new Date().toISOString() : null,
      provider_phone: callbackPhone || deposit.provider_phone,
    }).eq("id", deposit.id);
    if (updateError) throw new Error("Could not update the deposit verification status");
    // Deliberately do not set deposit_requests.status='approved' and do not post a ledger credit.
    // The existing unmatched financial records keep the financial approval workflow fail-closed.
    return json({ ResultCode: 0, ResultDesc: "Accepted" });
  } catch (_error) {
    // Return 200 to prevent repeated callback storms; the deposit remains pending for manual review.
    return json({ ResultCode: 0, ResultDesc: "Received; verification pending" });
  }
});
