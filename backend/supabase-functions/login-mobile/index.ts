// Supabase Edge Function: login-mobile
// Resolves 10-digit Indian mobile -> email via service_role and exchanges password for session tokens.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

function normalizeMobile(raw: string): string {
  return raw.replace(/\D/g, "").slice(-10);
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
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? Deno.env.get("SUPABASE_PUBLISHABLE_KEY") ?? serviceKey;

  const body = (await req.json()) as { mobile?: string; password?: string };
  const mobile = normalizeMobile(body.mobile ?? "");
  const password = body.password ?? "";

  if (!/^[6-9]\d{9}$/.test(mobile) || password.length < 6) {
    return new Response(JSON.stringify({ ok: false, error: "Incorrect mobile number or password." }), {
      status: 401,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: profile } = await admin
    .from("profiles")
    .select("email")
    .eq("mobile_number", mobile)
    .maybeSingle();

  if (!profile?.email) {
    return new Response(JSON.stringify({ ok: false, error: "Incorrect mobile number or password." }), {
      status: 401,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  const pub = createClient(supabaseUrl, anonKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: authData, error } = await pub.auth.signInWithPassword({
    email: profile.email,
    password,
  });

  if (error || !authData.session) {
    return new Response(JSON.stringify({ ok: false, error: "Incorrect mobile number or password." }), {
      status: 401,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  return new Response(
    JSON.stringify({
      ok: true,
      access_token: authData.session.access_token,
      refresh_token: authData.session.refresh_token,
    }),
    { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
  );
});
