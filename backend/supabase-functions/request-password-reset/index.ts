// Supabase Edge Function: request-password-reset
// Looks up email by mobile and triggers Supabase Auth password recovery email with allowlisted redirectTo.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

const ALLOWED_REDIRECTS = new Set([
  "ubtpay://reset-password",
  "https://www.ubtpay.in/reset-password",
  "https://ubtpay.in/reset-password",
]);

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
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? Deno.env.get("SUPABASE_PUBLISHABLE_KEY") ?? serviceKey;

  const body = (await req.json()) as { mobile?: string; redirectTo?: string };
  const redirectTo = body.redirectTo ?? "ubtpay://reset-password";
  if (!ALLOWED_REDIRECTS.has(redirectTo)) {
    return new Response(JSON.stringify({ ok: false, error: "Invalid reset redirect URL." }), {
      status: 400,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  const mobile = (body.mobile ?? "").replace(/\D/g, "").slice(-10);
  if (/^[6-9]\d{9}$/.test(mobile)) {
    const admin = createClient(supabaseUrl, serviceKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: profile } = await admin
      .from("profiles")
      .select("email")
      .eq("mobile_number", mobile)
      .maybeSingle();

    if (profile?.email) {
      const pub = createClient(supabaseUrl, anonKey, {
        auth: { persistSession: false, autoRefreshToken: false },
      });
      await pub.auth.resetPasswordForEmail(profile.email, { redirectTo });
    }
  }

  // Always return ok:true to avoid leaking whether mobile is registered.
  return new Response(JSON.stringify({ ok: true }), {
    status: 200,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
});
