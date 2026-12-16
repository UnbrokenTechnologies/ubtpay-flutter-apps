// Supabase Edge Function: razorpay-checkout
// Creates a verified Razorpay order on server-side and records payment_orders row under caller's UID.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ ok: false, error: "Method not allowed" }), {
      status: 405,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const rzpKeyId = Deno.env.get("RAZORPAY_KEY_ID");
  const rzpSecret = Deno.env.get("RAZORPAY_KEY_SECRET");
  if (!rzpKeyId || !rzpSecret) {
    return new Response(JSON.stringify({ ok: false, error: "Razorpay credentials not configured on Supabase." }), {
      status: 503,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  const authHeader = req.headers.get("Authorization") ?? "";
  const token = authHeader.replace(/^Bearer\s+/i, "").trim();
  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: userRes, error: authErr } = await admin.auth.getUser(token);
  if (authErr || !userRes.user) {
    return new Response(JSON.stringify({ ok: false, error: "Unauthorized" }), {
      status: 401,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  const body = (await req.json()) as { purpose?: string; amount?: number };
  if (body.purpose !== "wallet_topup") {
    return new Response(
      JSON.stringify({ ok: false, error: "Direct bill checkout requires a configured live BBPS provider." }),
      { status: 503, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  }

  const amount = Math.round(Number(body.amount ?? 0) * 100) / 100;
  const { data: settings } = await admin
    .from("company_settings")
    .select("min_topup_amount")
    .eq("singleton", true)
    .maybeSingle();
  const min = Math.max(1, Number(settings?.min_topup_amount ?? 1));
  if (!(amount >= min && amount <= 100000)) {
    return new Response(JSON.stringify({ ok: false, error: `Amount must be between Rs. ${min} and Rs. 1,00,000.` }), {
      status: 400,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  const amountPaise = Math.round(amount * 100);
  const basicAuth = btoa(`${rzpKeyId}:${rzpSecret}`);
  const rzpResp = await fetch("https://api.razorpay.com/v1/orders", {
    method: "POST",
    headers: { "Content-Type": "application/json", Authorization: `Basic ${basicAuth}` },
    body: JSON.stringify({
      amount: amountPaise,
      currency: "INR",
      receipt: `TOP-${Date.now()}`.slice(0, 40),
      notes: { user_id: userRes.user.id, purpose: "wallet_topup" },
      payment_capture: 1,
    }),
  });

  if (!rzpResp.ok) {
    return new Response(JSON.stringify({ ok: false, error: "Could not create Razorpay order." }), {
      status: 502,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  const order = (await rzpResp.json()) as { id: string };
  await admin.from("payment_orders").insert({
    user_id: userRes.user.id,
    razorpay_order_id: order.id,
    amount,
    purpose: "wallet_topup",
    meta: {},
  });

  return new Response(
    JSON.stringify({ ok: true, orderId: order.id, amount, amountPaise, keyId: rzpKeyId, currency: "INR" }),
    { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
  );
});
