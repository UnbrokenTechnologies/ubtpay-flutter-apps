import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { createServer } from "node:http";
import type { AppConfig } from "./config.js";
import { loadConfig } from "./config.js";
import { createBillProviderAdapter } from "./bill-provider.js";
import { HttpRazorpayGateway } from "./razorpay.js";
import { createAdminSupabase, createPublicSupabase, createUserSupabase } from "./supabase.js";
import { createRequestHandler, type BackendStore, type PaymentOrderRecord } from "./app.js";

export function createSupabaseBackendStore(config: AppConfig): BackendStore {
  const admin = createAdminSupabase(config);
  const pub = createPublicSupabase(config);

  let cachedMarketing: { data: Record<string, unknown>; fetchedAt: number } | undefined;

  return {
    async emailForMobile(mobile: string) {
      const { data } = await admin
        .from("profiles")
        .select("email")
        .eq("mobile_number", mobile)
        .maybeSingle();
      return (data as { email?: string } | null)?.email ?? null;
    },

    async signInWithEmail(email: string, password: string) {
      const { data, error } = await pub.auth.signInWithPassword({ email, password });
      if (error || !data.session) return null;
      return {
        accessToken: data.session.access_token,
        refreshToken: data.session.refresh_token,
      };
    },

    async sendPasswordReset(email: string, redirectTo: string) {
      await pub.auth.resetPasswordForEmail(email, { redirectTo });
    },

    async verifyAccessToken(token: string) {
      const userClient = createUserSupabase(config, token);
      const { data, error } = await userClient.auth.getUser(token);
      if (error || !data.user) return null;
      return { userId: data.user.id };
    },

    async isAdmin(userId: string) {
      const { data } = await admin
        .from("user_roles")
        .select("role")
        .eq("user_id", userId)
        .eq("role", "admin")
        .maybeSingle();
      return Boolean(data);
    },

    async getUserKycStatus(userId: string) {
      const { data } = await admin
        .from("profiles")
        .select("kyc_status")
        .eq("id", userId)
        .maybeSingle();
      return (data as { kyc_status?: string } | null)?.kyc_status ?? null;
    },

    async getProvider(providerId: string) {
      const { data, error } = await admin
        .from("providers")
        .select("id, name, code, is_active, bill_categories(name, slug)")
        .eq("id", providerId)
        .maybeSingle();
      if (error || !data) return null;
      const row = data as unknown as {
        id: string;
        name: string;
        code: string;
        is_active: boolean;
        bill_categories: { name: string; slug: string } | { name: string; slug: string }[] | null;
      };
      const cat = Array.isArray(row.bill_categories) ? row.bill_categories[0] : row.bill_categories;
      if (!cat) return null;
      return {
        id: row.id,
        name: row.name,
        code: row.code,
        is_active: row.is_active,
        category_slug: cat.slug,
        category_name: cat.name,
      };
    },

    async getMinTopupAmount() {
      const { data } = await admin
        .from("company_settings")
        .select("min_topup_amount")
        .eq("singleton", true)
        .maybeSingle();
      return Math.max(1, Number((data as { min_topup_amount?: number } | null)?.min_topup_amount ?? 10));
    },

    async insertPaymentOrder(order) {
      const { error } = await admin.from("payment_orders").insert(order);
      if (error) throw new Error(error.message);
    },

    async getPaymentOrderByRazorpayId(orderId: string) {
      const { data, error } = await admin
        .from("payment_orders")
        .select("*")
        .eq("razorpay_order_id", orderId)
        .maybeSingle();
      if (error || !data) return null;
      return data as PaymentOrderRecord;
    },

    async settleRazorpayOrder(orderId: string, paymentId: string) {
      const { data, error } = await admin.rpc("razorpay_settle_order", {
        p_razorpay_order_id: orderId,
        p_razorpay_payment_id: paymentId,
      });
      if (error) throw new Error(error.message);
      return data as PaymentOrderRecord;
    },

    async payBillForUser(input) {
      const { data, error } = await admin.rpc("pay_bill_for_user", {
        p_user_id: input.userId,
        p_provider_id: input.providerId,
        p_consumer_number: input.consumerNumber,
        p_amount: input.amount,
        p_customer_name: input.customerName,
        p_bill_number: input.billNumber,
        p_due_date: input.dueDate ?? undefined,
        p_require_kyc: input.requireKyc,
      });
      if (error) throw new Error(error.message);
      return { id: (data as { id: string }).id };
    },

    async loadPublicMarketing() {
      if (cachedMarketing && Date.now() - cachedMarketing.fetchedAt < 60_000) {
        return cachedMarketing.data;
      }
      const [categories, offers, coupons, banners, company] = await Promise.all([
        pub.from("bill_categories").select("*").order("sort_order"),
        pub.from("offers").select("*").order("sort_order"),
        pub.from("coupons").select("*").order("created_at"),
        pub.from("banners").select("*").eq("placement", "home").order("sort_order"),
        pub.from("company_settings").select("*").eq("singleton", true).maybeSingle(),
      ]);
      const data = {
        categories: categories.error ? [] : categories.data,
        offers: offers.error ? [] : offers.data,
        coupons: coupons.error ? [] : coupons.data,
        banners: banners.error ? [] : banners.data,
        company: company.error ? null : company.data,
        fetchedAt: Date.now(),
      };
      cachedMarketing = { data, fetchedAt: Date.now() };
      return data;
    },

    async getSeoPage(path: string) {
      const { data } = await pub
        .from("seo_pages")
        .select("*")
        .eq("path", path)
        .eq("is_active", true)
        .maybeSingle();
      return (data as Record<string, unknown> | null) ?? null;
    },

    async listSitemapPages() {
      const { data } = await pub
        .from("seo_pages")
        .select("path, priority, updated_at")
        .eq("is_active", true)
        .eq("in_sitemap", true)
        .order("priority", { ascending: false });
      return (data as Record<string, unknown>[] | null) ?? [];
    },

    async createKycSignedUrl(path: string) {
      const { data, error } = await admin.storage.from("kyc-documents").createSignedUrl(path, 60);
      if (error || !data) throw new Error(error?.message ?? "Could not create signed URL");
      return data.signedUrl;
    },
  };
}

const envPath = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../.env");
if (fs.existsSync(envPath) && typeof process.loadEnvFile === "function") {
  process.loadEnvFile(envPath);
}

const config = loadConfig();
const handler = createRequestHandler({
  config,
  store: createSupabaseBackendStore(config),
  razorpay: new HttpRazorpayGateway(
    config.razorpayKeyId,
    config.razorpayKeySecret,
    config.razorpayWebhookSecret,
  ),
  billProvider: createBillProviderAdapter(config.billProviderMode),
});

const server = createServer(handler);
server.listen(config.port, () => {
  console.log(`UBT Pay mobile backend adapter listening on http://0.0.0.0:${config.port} (env=${config.appEnv})`);
});
