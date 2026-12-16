// Compatible Supabase Edge Function (Deno) for send-email-otp
// Contract expected by D:\ubtpay\src\routes\auth.tsx & Flutter AuthRepository:
// Request:  POST { email: string, name?: string }
// Response: 200 { success: true, message: "OTP sent" } | 4xx/5xx { success: false, message: string }
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const EXPIRY_MINUTES = 10;
const RESEND_COOLDOWN_SECONDS = 60;
const MAX_PER_HOUR = 5;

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

function generateOtp(): string {
  const buf = new Uint32Array(1);
  crypto.getRandomValues(buf);
  return String(100000 + (buf[0]! % 900000));
}

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ success: false, message: "Method not allowed" }), { status: 405 });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const otpSecret = Deno.env.get("OTP_HMAC_SECRET");
  const smtpRelayUrl = Deno.env.get("EMAIL_WEBHOOK_URL");
  const smtpApiKey = Deno.env.get("RESEND_API_KEY");
  const fromEmail = Deno.env.get("OTP_FROM_EMAIL") ?? "UBT Pay <no-reply@ubtpay.in>";

  if (!supabaseUrl || !serviceKey || !otpSecret || (!smtpRelayUrl && !smtpApiKey)) {
    return new Response(
      JSON.stringify({ success: false, message: "Email OTP service is not configured." }),
      { status: 503, headers: { "Content-Type": "application/json" } },
    );
  }

  const body = (await req.json()) as { email?: string; name?: string };
  const email = (body.email ?? "").trim().toLowerCase();
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    return new Response(
      JSON.stringify({ success: false, message: "Enter a valid email address." }),
      { status: 400, headers: { "Content-Type": "application/json" } },
    );
  }

  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const hourAgo = new Date(Date.now() - 3600_000).toISOString();
  const { data: recent } = await admin
    .from("email_otp_codes")
    .select("created_at")
    .eq("email", email)
    .gte("created_at", hourAgo)
    .order("created_at", { ascending: false });

  if ((recent?.length ?? 0) >= MAX_PER_HOUR) {
    return new Response(
      JSON.stringify({ success: false, message: "Too many OTP requests. Try again in an hour." }),
      { status: 429, headers: { "Content-Type": "application/json" } },
    );
  }
  const latest = recent?.[0]?.created_at;
  if (latest && (Date.now() - Date.parse(latest)) / 1000 < RESEND_COOLDOWN_SECONDS) {
    return new Response(
      JSON.stringify({ success: false, message: "Please wait 60 seconds before resending." }),
      { status: 429, headers: { "Content-Type": "application/json" } },
    );
  }

  const otp = generateOtp();
  const codeHash = await hmacSha256Hex(otpSecret, `${email}:${otp}`);
  const expiresAt = new Date(Date.now() + EXPIRY_MINUTES * 60_000).toISOString();

  // Invalidate older unused codes for this email before issuing a fresh one.
  await admin
    .from("email_otp_codes")
    .update({ used_at: new Date().toISOString() })
    .eq("email", email)
    .is("used_at", null);

  const { error: insertError } = await admin.from("email_otp_codes").insert({
    email,
    code_hash: codeHash,
    expires_at: expiresAt,
  });
  if (insertError) {
    return new Response(
      JSON.stringify({ success: false, message: "Could not create OTP." }),
      { status: 500, headers: { "Content-Type": "application/json" } },
    );
  }

  // Never expose OTP in response or logs; deliver strictly via configured mail provider.
  if (smtpApiKey) {
    const mailRes = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: {
        Authorization: `Bearer ${smtpApiKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        from: fromEmail,
        to: [email],
        subject: "Your UBT Pay verification code",
        text: `Hi ${body.name?.trim() || "there"},\n\nYour UBT Pay verification code is ${otp}. It expires in ${EXPIRY_MINUTES} minutes.\n`,
      }),
    });
    if (!mailRes.ok) {
      return new Response(
        JSON.stringify({ success: false, message: "Failed to deliver verification email." }),
        { status: 502, headers: { "Content-Type": "application/json" } },
      );
    }
  } else if (smtpRelayUrl) {
    await fetch(smtpRelayUrl, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ to: email, name: body.name ?? "", otp, expiresMinutes: EXPIRY_MINUTES }),
    });
  }

  return new Response(JSON.stringify({ success: true, message: "Verification code sent." }), {
    status: 200,
    headers: { "Content-Type": "application/json" },
  });
});
