export interface AppConfig {
  port: number;
  appEnv: "demo" | "sandbox" | "production";
  supabaseUrl: string;
  supabasePublishableKey: string;
  supabaseServiceRoleKey: string;
  razorpayKeyId: string;
  razorpayKeySecret: string;
  razorpayWebhookSecret: string;
  allowedResetRedirects: string[];
  billProviderMode: "unconfigured" | "fake_demo" | "bbps";
  bbpsBaseUrl: string;
  bbpsAgentId: string;
  bbpsApiKey: string;
  corsOrigin: string;
}

export function loadConfig(env: NodeJS.ProcessEnv = process.env): AppConfig {
  const rawEnv = (env.APP_ENV ?? "sandbox").toLowerCase();
  const appEnv =
    rawEnv === "production" ? "production" : rawEnv === "demo" ? "demo" : "sandbox";

  const rawBillMode = (env.BILL_PROVIDER_MODE ?? "unconfigured").toLowerCase();
  const billProviderMode =
    rawBillMode === "fake_demo"
      ? "fake_demo"
      : rawBillMode === "bbps"
        ? "bbps"
        : "unconfigured";

  // Fail closed in production if fake_demo is accidentally left enabled
  if (appEnv === "production" && billProviderMode === "fake_demo") {
    throw new Error("BILL_PROVIDER_MODE=fake_demo is forbidden in production.");
  }

  const redirects = (
    env.ALLOWED_RESET_REDIRECTS ??
    "ubtpay://reset-password,https://www.ubtpay.in/reset-password,https://ubtpay.in/reset-password"
  )
    .split(",")
    .map((s) => s.trim())
    .filter(Boolean);

  return {
    port: Number(env.PORT ?? 8787),
    appEnv,
    supabaseUrl: env.SUPABASE_URL ?? "",
    supabasePublishableKey: env.SUPABASE_PUBLISHABLE_KEY ?? "",
    supabaseServiceRoleKey: env.SUPABASE_SERVICE_ROLE_KEY ?? "",
    razorpayKeyId: env.RAZORPAY_KEY_ID ?? "",
    razorpayKeySecret: env.RAZORPAY_KEY_SECRET ?? "",
    razorpayWebhookSecret: env.RAZORPAY_WEBHOOK_SECRET ?? "",
    allowedResetRedirects: redirects,
    billProviderMode,
    bbpsBaseUrl: env.BBPS_BASE_URL ?? "",
    bbpsAgentId: env.BBPS_AGENT_ID ?? "",
    bbpsApiKey: env.BBPS_API_KEY ?? "",
    corsOrigin: env.CORS_ORIGIN ?? "",
  };
}
