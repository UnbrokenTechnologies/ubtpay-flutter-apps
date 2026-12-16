// Supabase Edge Function: razorpay-verify
// Verifies ownership, HMAC-SHA256 signature, and Razorpay captured amount before calling razorpay_settle_order.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

async function hmacHex(secret: string, payload: string): Promise<string> {
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(payload));
  return Array.from(new Uint8Array(sig))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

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

  const body = (await req.json()) as {
    razorpayOrderId?: string;
    razorpayPaymentId?: string;
    razorpaySignature?: string;
  };
  const orderId = body.razorpayOrderId ?? "";
  const paymentId = body.razorpayPaymentId ?? "";
  const signature = body.razorpaySignature ?? "";

  const expected = await hmacHex(rzpSecret, `${orderId}|${paymentId}`);
  if (expected !== signature) {
    return new Response(JSON.stringify({ ok: false, error: "Invalid payment signature." }), {
      status: 400,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  const { data: order } = await admin
    .from("payment_orders")
    .select("*")
    .eq("razorpay_order_id", orderId)
    .maybeSingle();

  if (!order || order.user_id !== userRes.user.id) {
    return new Response(JSON.stringify({ ok: false, error: "Payment order not found." }), {
      status: 404,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  if (order.status === "paid") {
    return new Response(
      JSON.stringify({ ok: true, purpose: order.purpose, alreadySettled: true, gatewayCaptured: true, billPaid: true }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  }

  const basicAuth = btoa(`${rzpKeyId}:${rzpSecret}`);
  const payResp = await fetch(`https://api.razorpay.com/v1/payments/${paymentId}`, {
    headers: { Authorization: `Basic ${basicAuth}` },
  });
  const payJson = (await payResp.json()) as { status?: string; order_id?: string; amount?: number; currency?: string };
  if (
    !payResp.ok ||
    payJson.order_id !== orderId ||
    payJson.currency !== "INR" ||
    payJson.amount !== Math.round(Number(order.amount) * 100) ||
    !["captured", "authorized"].includes(payJson.status ?? "")
  ) {
    return new Response(JSON.stringify({ ok: false, error: "Payment could not be confirmed with Razorpay." }), {
      status: 400,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  const { error: settleErr } = await admin.rpc("razorpay_settle_order", {
    p_razorpay_order_id: orderId,
    p_razorpay_payment_id: paymentId,
  });
  if (settleErr) {
    return new Response(JSON.stringify({ ok: false, error: settleErr.message }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  return new Response(
    JSON.stringify({ ok: true, purpose: order.purpose, alreadySettled: false, gatewayCaptured: true, billPaid: true }),
    { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
  );
});
