// Compatible Supabase Edge Function (Deno) for verify-email-otp
// Contract expected by D:\ubtpay\src\routes\auth.tsx & Flutter AuthRepository:
// Request:  POST { email: string, otp: string }
// Response: 200 { success: true } | { success: false, message: string }
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const MAX_ATTEMPTS = 5;

async function hmacSha256Hex(secret: string, payload: string): Promise<string> {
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

function constantTimeEquals(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i += 1) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ success: false, message: "Method not allowed" }), { status: 405 });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const otpSecret = Deno.env.get("OTP_HMAC_SECRET");

  if (!supabaseUrl || !serviceKey || !otpSecret) {
    return new Response(
      JSON.stringify({ success: false, message: "Email OTP service is not configured." }),
      { status: 503, headers: { "Content-Type": "application/json" } },
    );
  }

  const body = (await req.json()) as { email?: string; otp?: string };
  const email = (body.email ?? "").trim().toLowerCase();
  const otp = (body.otp ?? "").trim();

  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || !/^\d{6}$/.test(otp)) {
    return new Response(
      JSON.stringify({ success: false, message: "Enter a valid email and 6-digit OTP." }),
      { status: 400, headers: { "Content-Type": "application/json" } },
    );
  }

  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: row } = await admin
    .from("email_otp_codes")
    .select("*")
    .eq("email", email)
    .is("used_at", null)
    .order("created_at", { ascending: false })
    .limit(1)
    .maybeSingle();

  if (!row) {
    return new Response(
      JSON.stringify({ success: false, message: "No active OTP found. Request a new code." }),
      { status: 200, headers: { "Content-Type": "application/json" } },
    );
  }

  if (Date.parse(row.expires_at) < Date.now()) {
    return new Response(
      JSON.stringify({ success: false, message: "OTP has expired. Request a new code." }),
      { status: 200, headers: { "Content-Type": "application/json" } },
    );
  }

  if (row.attempts >= MAX_ATTEMPTS) {
    return new Response(
      JSON.stringify({ success: false, message: "Too many failed attempts. Request a new code." }),
      { status: 200, headers: { "Content-Type": "application/json" } },
    );
  }

  const candidateHash = await hmacSha256Hex(otpSecret, `${email}:${otp}`);
  if (!constantTimeEquals(candidateHash, row.code_hash)) {
    await admin
      .from("email_otp_codes")
      .update({ attempts: row.attempts + 1 })
      .eq("id", row.id);
    return new Response(
      JSON.stringify({ success: false, message: "Invalid OTP code." }),
      { status: 200, headers: { "Content-Type": "application/json" } },
    );
  }

  await admin
    .from("email_otp_codes")
    .update({ used_at: new Date().toISOString() })
    .eq("id", row.id);

  // Confirm the Supabase auth user's email server-side after OTP passes.
  const { data: users } = await admin.auth.admin.listUsers({ page: 1, perPage: 1000 });
  const target = users?.users.find((u) => (u.email ?? "").toLowerCase() === email);
  if (target && !target.email_confirmed_at) {
    await admin.auth.admin.updateUserById(target.id, { email_confirm: true });
  }

  return new Response(JSON.stringify({ success: true }), {
    status: 200,
    headers: { "Content-Type": "application/json" },
  });
});
