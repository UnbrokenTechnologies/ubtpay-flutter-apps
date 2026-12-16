import type { IncomingMessage, ServerResponse } from "node:http";
import { z } from "zod";
import type { AppConfig } from "./config.js";
import type { BillProviderAdapter } from "./bill-provider.js";
import type { RazorpayGateway } from "./razorpay.js";
import { SlidingWindowLimiter } from "./rate-limit.js";

export interface AuthSession {
  accessToken: string;
  refreshToken: string;
}

export interface ProviderRecord {
  id: string;
  name: string;
  code: string;
  is_active: boolean;
  category_slug: string;
  category_name: string;
}

export interface PaymentOrderRecord {
  id: string;
  user_id: string;
  razorpay_order_id: string;
  razorpay_payment_id: string | null;
  amount: number;
  currency: string;
  purpose: "wallet_topup" | "bill_payment";
  status: "created" | "paid" | "failed";
  meta: Record<string, unknown>;
}

export interface BackendStore {
  emailForMobile(mobile: string): Promise<string | null>;
  signInWithEmail(email: string, password: string): Promise<AuthSession | null>;
  sendPasswordReset(email: string, redirectTo: string): Promise<void>;
  verifyAccessToken(token: string): Promise<{ userId: string } | null>;
  isAdmin(userId: string): Promise<boolean>;
  getUserKycStatus(userId: string): Promise<string | null>;
  getProvider(providerId: string): Promise<ProviderRecord | null>;
  getMinTopupAmount(): Promise<number>;
  insertPaymentOrder(order: {
    user_id: string;
    razorpay_order_id: string;
    amount: number;
    purpose: "wallet_topup" | "bill_payment";
    meta: Record<string, unknown>;
  }): Promise<void>;
  getPaymentOrderByRazorpayId(orderId: string): Promise<PaymentOrderRecord | null>;
  settleRazorpayOrder(orderId: string, paymentId: string): Promise<PaymentOrderRecord>;
  payBillForUser(input: {
    userId: string;
    providerId: string;
    consumerNumber: string;
    amount: number;
    customerName: string;
    billNumber: string;
    dueDate: string | null;
    requireKyc: boolean;
  }): Promise<{ id: string }>;
  loadPublicMarketing(): Promise<Record<string, unknown>>;
  getSeoPage(path: string): Promise<Record<string, unknown> | null>;
  listSitemapPages(): Promise<Record<string, unknown>[]>;
  createKycSignedUrl(path: string): Promise<string>;
}

export interface AppDeps {
  config: AppConfig;
  store: BackendStore;
  razorpay: RazorpayGateway;
  billProvider: BillProviderAdapter;
  authLimiter?: SlidingWindowLimiter;
}

const mobileLoginSchema = z.object({
  mobile: z.string().min(10).max(20),
  password: z.string().min(6).max(128),
});

const resetSchema = z.object({
  mobile: z.string().min(10).max(20),
  redirectTo: z.string().url(),
});

const consumerRule = z
  .string()
  .trim()
  .min(4, "Consumer number is too short")
  .max(32, "Consumer number is too long")
  .regex(/^[A-Za-z0-9/-]+$/, "Only letters, numbers, - and / are allowed");

const fetchBillSchema = z.object({
  providerId: z.string().uuid(),
  consumerNumber: consumerRule,
});

const payWalletSchema = z.object({
  providerId: z.string().uuid(),
  consumerNumber: consumerRule,
  idempotencyKey: z.string().min(8).max(80).optional(),
});

const createCheckoutSchema = z.discriminatedUnion("purpose", [
  z.object({
    purpose: z.literal("wallet_topup"),
    amount: z.number().positive().max(100000),
  }),
  z.object({
    purpose: z.literal("bill_payment"),
    providerId: z.string().uuid(),
    consumerNumber: consumerRule,
  }),
]);

const verifyCheckoutSchema = z.object({
  razorpayOrderId: z.string().min(4).max(80),
  razorpayPaymentId: z.string().min(4).max(80),
  razorpaySignature: z.string().min(8).max(256),
});

const kycUrlSchema = z.object({
  path: z.string().min(3).max(300),
});

export function normalizeMobile(raw: string): string {
  return raw.replace(/\D/g, "").slice(-10);
}

function isWholePaise(amount: number): boolean {
  return Math.abs(Math.round(amount * 100) - amount * 100) <= 1e-6;
}

function sendJson(res: ServerResponse, status: number, body: unknown, extraHeaders: Record<string, string> = {}) {
  res.writeHead(status, {
    "Content-Type": "application/json; charset=utf-8",
    "Cache-Control": "no-store",
    ...extraHeaders,
  });
  res.end(JSON.stringify(body));
}

async function readBody(req: IncomingMessage): Promise<string> {
  const chunks: Buffer[] = [];
  let total = 0;
  for await (const chunk of req) {
    const buf = Buffer.isBuffer(chunk) ? chunk : Buffer.from(chunk);
    total += buf.length;
    if (total > 256 * 1024) {
      throw Object.assign(new Error("Payload too large"), { statusCode: 413 });
    }
    chunks.push(buf);
  }
  return Buffer.concat(chunks).toString("utf8");
}

function parseJsonBody<T>(raw: string, schema: z.ZodType<T>): T {
  let parsed: unknown;
  try {
    parsed = raw ? JSON.parse(raw) : {};
  } catch {
    throw Object.assign(new Error("Invalid JSON body"), { statusCode: 400 });
  }
  const result = schema.safeParse(parsed);
  if (!result.success) {
    throw Object.assign(new Error(result.error.issues[0]?.message ?? "Validation error"), {
      statusCode: 400,
    });
  }
  return result.data;
}

export function createRequestHandler(deps: AppDeps) {
  const authLimiter = deps.authLimiter ?? new SlidingWindowLimiter(15, 60_000);
  const walletSettlementLocks = new Map<string, Promise<{ id: string }>>();

  async function requireAuth(req: IncomingMessage): Promise<string> {
    const authHeader = req.headers.authorization;
    if (!authHeader || !authHeader.startsWith("Bearer ")) {
      throw Object.assign(new Error("Unauthorized: missing bearer token"), { statusCode: 401 });
    }
    const token = authHeader.slice("Bearer ".length).trim();
    if (!token || token.split(".").length !== 3) {
      throw Object.assign(new Error("Unauthorized: invalid token format"), { statusCode: 401 });
    }
    const verified = await deps.store.verifyAccessToken(token);
    if (!verified?.userId) {
      throw Object.assign(new Error("Unauthorized: invalid or expired token"), { statusCode: 401 });
    }
    return verified.userId;
  }

  return async (req: IncomingMessage, res: ServerResponse) => {
    const reqOrigin = typeof req.headers.origin === "string" ? req.headers.origin : "";
    const allowedOrigins = deps.config.corsOrigin
      .split(",")
      .map((s) => s.trim())
      .filter(Boolean);
    const isLocalOrigin = /^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/i.test(reqOrigin);
    let allowOrigin = "";
    if (allowedOrigins.includes("*")) {
      allowOrigin = "*";
    } else if (reqOrigin && allowedOrigins.includes(reqOrigin)) {
      allowOrigin = reqOrigin;
    } else if (deps.config.appEnv !== "production" && isLocalOrigin) {
      allowOrigin = reqOrigin;
    } else if (allowedOrigins.length === 1) {
      allowOrigin = allowedOrigins[0];
    }

    const corsHeaders: Record<string, string> = allowOrigin
      ? {
          "Access-Control-Allow-Origin": allowOrigin,
          "Access-Control-Allow-Headers": "Authorization, Content-Type, Idempotency-Key",
          "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
          Vary: "Origin",
        }
      : {};

    if (req.method === "OPTIONS") {
      res.writeHead(204, corsHeaders);
      res.end();
      return;
    }

    const url = new URL(req.url ?? "/", "http://localhost");
    const clientIp = req.socket?.remoteAddress ?? "unknown";

    try {
      if (req.method === "GET" && url.pathname === "/v1/health") {
        return sendJson(
          res,
          200,
          {
            ok: true,
            env: deps.config.appEnv,
            billProviderMode: deps.billProvider.mode,
            billProviderConfigured: deps.billProvider.isConfigured,
          },
          corsHeaders,
        );
      }

      if (req.method === "POST" && url.pathname === "/v1/auth/login-mobile") {
        const data = parseJsonBody(await readBody(req), mobileLoginSchema);
        const mobile = normalizeMobile(data.mobile);
        if (!authLimiter.allow(`login:${clientIp}:${mobile}`)) {
          return sendJson(res, 429, { ok: false, error: "Too many login attempts. Please wait a minute." }, corsHeaders);
        }
        if (!/^[6-9]\d{9}$/.test(mobile)) {
          return sendJson(res, 400, { ok: false, error: "Enter a valid 10-digit mobile number." }, corsHeaders);
        }
        const email = await deps.store.emailForMobile(mobile);
        if (!email) {
          return sendJson(res, 401, { ok: false, error: "Incorrect mobile number or password." }, corsHeaders);
        }
        const session = await deps.store.signInWithEmail(email, data.password);
        if (!session) {
          return sendJson(res, 401, { ok: false, error: "Incorrect mobile number or password." }, corsHeaders);
        }
        return sendJson(
          res,
          200,
          { ok: true, access_token: session.accessToken, refresh_token: session.refreshToken },
          corsHeaders,
        );
      }

      if (req.method === "POST" && url.pathname === "/v1/auth/request-password-reset") {
        const data = parseJsonBody(await readBody(req), resetSchema);
        const mobile = normalizeMobile(data.mobile);
        if (!authLimiter.allow(`reset:${clientIp}:${mobile}`)) {
          return sendJson(res, 429, { ok: false, error: "Too many reset requests. Please try again later." }, corsHeaders);
        }
        if (!deps.config.allowedResetRedirects.includes(data.redirectTo)) {
          return sendJson(res, 400, { ok: false, error: "Redirect URL is not allowlisted." }, corsHeaders);
        }
        const email = await deps.store.emailForMobile(mobile);
        if (email) {
          await deps.store.sendPasswordReset(email, data.redirectTo);
        }
        return sendJson(res, 200, { ok: true }, corsHeaders);
      }

      if (req.method === "GET" && url.pathname === "/v1/public/marketing") {
        const marketing = await deps.store.loadPublicMarketing();
        return sendJson(res, 200, marketing, corsHeaders);
      }

      if (req.method === "GET" && url.pathname === "/v1/public/seo") {
        const pagePath = url.searchParams.get("path");
        if (pagePath) {
          const page = await deps.store.getSeoPage(pagePath);
          return sendJson(res, 200, { page }, corsHeaders);
        }
        const pages = await deps.store.listSitemapPages();
        return sendJson(res, 200, { pages }, corsHeaders);
      }

      if (req.method === "POST" && url.pathname === "/v1/bills/fetch") {
        await requireAuth(req);
        const data = parseJsonBody(await readBody(req), fetchBillSchema);
        const provider = await deps.store.getProvider(data.providerId);
        if (!provider || !provider.is_active) {
          return sendJson(res, 404, { error: "We could not reach that biller. Please try again." }, corsHeaders);
        }
        const bill = await deps.billProvider.fetchBill({
          categorySlug: provider.category_slug,
          categoryName: provider.category_name,
          providerName: provider.name,
          providerCode: provider.code,
          consumerNumber: data.consumerNumber,
        });
        return sendJson(res, 200, bill, corsHeaders);
      }

      if (req.method === "POST" && url.pathname === "/v1/bills/pay-wallet") {
        const userId = await requireAuth(req);
        const data = parseJsonBody(await readBody(req), payWalletSchema);
        const kyc = await deps.store.getUserKycStatus(userId);
        if (kyc !== "verified") {
          return sendJson(res, 403, { error: "KYC verification required to pay from wallet." }, corsHeaders);
        }
        const provider = await deps.store.getProvider(data.providerId);
        if (!provider || !provider.is_active) {
          return sendJson(res, 404, { error: "This biller is not available." }, corsHeaders);
        }
        const bill = await deps.billProvider.fetchBill({
          categorySlug: provider.category_slug,
          categoryName: provider.category_name,
          providerName: provider.name,
          providerCode: provider.code,
          consumerNumber: data.consumerNumber,
        });
        const idempotencyKey =
          (req.headers["idempotency-key"] as string | undefined) ??
          data.idempotencyKey ??
          `${userId}:${provider.id}:${bill.consumerNumber}:${bill.billNumber}`;

        const existingLock = walletSettlementLocks.get(idempotencyKey);
        if (existingLock) {
          const settled = await existingLock;
          return sendJson(res, 200, { paymentId: settled.id, deduplicated: true }, corsHeaders);
        }

        const work = (async () => {
          const settlement = await deps.billProvider.settleBill({
            providerCode: provider.code,
            consumerNumber: bill.consumerNumber,
            amountInRupees: bill.amount,
            billNumber: bill.billNumber,
            idempotencyKey,
          });
          if (!settlement.settled) {
            throw Object.assign(new Error(settlement.message || "Provider settlement failed"), {
              statusCode: 502,
            });
          }
          return deps.store.payBillForUser({
            userId,
            providerId: provider.id,
            consumerNumber: bill.consumerNumber,
            amount: bill.amount,
            customerName: bill.customerName,
            billNumber: bill.billNumber,
            dueDate: bill.dueDate,
            requireKyc: true,
          });
        })();

        walletSettlementLocks.set(idempotencyKey, work);
        try {
          const payment = await work;
          return sendJson(res, 200, { paymentId: payment.id }, corsHeaders);
        } finally {
          walletSettlementLocks.delete(idempotencyKey);
        }
      }

      if (req.method === "POST" && url.pathname === "/v1/payments/razorpay/checkout") {
        const userId = await requireAuth(req);
        const data = parseJsonBody(await readBody(req), createCheckoutSchema);

        let amount: number;
        let meta: Record<string, unknown> = {};

        if (data.purpose === "wallet_topup") {
          if (!isWholePaise(data.amount)) {
            return sendJson(res, 400, { error: "Invalid amount precision." }, corsHeaders);
          }
          amount = Math.round(data.amount * 100) / 100;
          const min = await deps.store.getMinTopupAmount();
          if (amount < min) {
            return sendJson(res, 400, { error: `Minimum top-up is Rs. ${min}.` }, corsHeaders);
          }
        } else {
          const provider = await deps.store.getProvider(data.providerId);
          if (!provider || !provider.is_active) {
            return sendJson(res, 404, { error: "This biller is not available." }, corsHeaders);
          }
          const bill = await deps.billProvider.fetchBill({
            categorySlug: provider.category_slug,
            categoryName: provider.category_name,
            providerName: provider.name,
            providerCode: provider.code,
            consumerNumber: data.consumerNumber,
          });
          amount = Math.round(Number(bill.amount) * 100) / 100;
          if (!(amount >= 1)) {
            return sendJson(res, 400, { error: "This bill has no amount due." }, corsHeaders);
          }
          meta = {
            providerId: data.providerId,
            consumerNumber: bill.consumerNumber,
            customerName: bill.customerName,
            billNumber: bill.billNumber,
            dueDate: bill.dueDate,
          };
        }

        const order = await deps.razorpay.createOrder({
          amountInRupees: amount,
          receipt: `${data.purpose === "wallet_topup" ? "TOP" : "BILL"}-${Date.now()}`,
          notes: { user_id: userId, purpose: data.purpose },
        });

        await deps.store.insertPaymentOrder({
          user_id: userId,
          razorpay_order_id: order.id,
          amount,
          purpose: data.purpose,
          meta,
        });

        return sendJson(
          res,
          200,
          {
            orderId: order.id,
            amount,
            amountPaise: Math.round(amount * 100),
            keyId: deps.razorpay.keyId,
            currency: "INR",
          },
          corsHeaders,
        );
      }

      if (req.method === "POST" && url.pathname === "/v1/payments/razorpay/verify") {
        const userId = await requireAuth(req);
        const data = parseJsonBody(await readBody(req), verifyCheckoutSchema);

        const validSig = deps.razorpay.verifySignature({
          orderId: data.razorpayOrderId,
          paymentId: data.razorpayPaymentId,
          signature: data.razorpaySignature,
        });
        if (!validSig) {
          return sendJson(
            res,
            400,
            { error: "Payment verification failed. You have not been charged twice." },
            corsHeaders,
          );
        }

        const order = await deps.store.getPaymentOrderByRazorpayId(data.razorpayOrderId);
        if (!order || order.user_id !== userId) {
          return sendJson(res, 403, { error: "Payment order ownership check failed." }, corsHeaders);
        }

        const payment = await deps.razorpay.fetchPayment(data.razorpayPaymentId);
        if (payment.order_id !== data.razorpayOrderId) {
          return sendJson(res, 400, { error: "Payment order mismatch." }, corsHeaders);
        }
        if (payment.currency && payment.currency !== "INR") {
          return sendJson(res, 400, { error: "Unexpected payment currency." }, corsHeaders);
        }
        if (payment.status !== "captured" && payment.status !== "authorized") {
          return sendJson(res, 409, { error: "This payment has not completed yet." }, corsHeaders);
        }
        if (Math.round(Number(order.amount) * 100) !== payment.amount) {
          return sendJson(res, 400, { error: "Payment amount mismatch." }, corsHeaders);
        }

        const alreadySettled = order.status === "paid";
        await deps.store.settleRazorpayOrder(data.razorpayOrderId, data.razorpayPaymentId);

        if (order.purpose === "wallet_topup" || alreadySettled) {
          return sendJson(
            res,
            200,
            {
              purpose: order.purpose,
              paymentId: null,
              alreadySettled,
              gatewayCaptured: true,
            },
            corsHeaders,
          );
        }

        const meta = order.meta as Record<string, string | null>;
        const settlement = await deps.billProvider.settleBill({
          providerCode: String(meta.providerId ?? ""),
          consumerNumber: String(meta.consumerNumber ?? ""),
          amountInRupees: Number(order.amount),
          billNumber: String(meta.billNumber ?? ""),
          idempotencyKey: data.razorpayOrderId,
        });

        if (!settlement.settled) {
          return sendJson(
            res,
            202,
            {
              purpose: order.purpose,
              paymentId: null,
              gatewayCaptured: true,
              billPaid: false,
              message:
                "Gateway payment received in wallet, awaiting biller confirmation.",
            },
            corsHeaders,
          );
        }

        const bill = await deps.store.payBillForUser({
          userId,
          providerId: String(meta.providerId),
          consumerNumber: String(meta.consumerNumber),
          amount: Number(order.amount),
          customerName: meta.customerName ?? "",
          billNumber: meta.billNumber ?? "",
          dueDate: meta.dueDate ?? null,
          requireKyc: false,
        });

        return sendJson(
          res,
          200,
          {
            purpose: order.purpose,
            paymentId: bill.id,
            gatewayCaptured: true,
            billPaid: true,
          },
          corsHeaders,
        );
      }

      if (req.method === "POST" && url.pathname === "/v1/payments/razorpay/webhook") {
        const raw = await readBody(req);
        const signature = String(req.headers["x-razorpay-signature"] ?? "");
        if (!deps.razorpay.verifyWebhookSignature(raw, signature)) {
          return sendJson(res, 401, { error: "Invalid webhook signature" }, corsHeaders);
        }
        const event = JSON.parse(raw) as {
          event?: string;
          payload?: { payment?: { entity?: { id?: string; order_id?: string; status?: string; amount?: number } } };
        };
        const entity = event.payload?.payment?.entity;
        if (event.event === "payment.captured" && entity?.order_id && entity?.id) {
          const order = await deps.store.getPaymentOrderByRazorpayId(entity.order_id);
          if (order && Math.round(Number(order.amount) * 100) === entity.amount) {
            await deps.store.settleRazorpayOrder(entity.order_id, entity.id);
          }
        }
        return sendJson(res, 200, { received: true }, corsHeaders);
      }

      if (req.method === "POST" && url.pathname === "/v1/admin/kyc/signed-url") {
        const userId = await requireAuth(req);
        const admin = await deps.store.isAdmin(userId);
        if (!admin) {
          return sendJson(res, 403, { error: "Forbidden: admin role required." }, corsHeaders);
        }
        const data = parseJsonBody(await readBody(req), kycUrlSchema);
        const signedUrl = await deps.store.createKycSignedUrl(data.path);
        return sendJson(res, 200, { signedUrl }, corsHeaders);
      }

      return sendJson(res, 404, { error: "Not found" }, corsHeaders);
    } catch (err) {
      const error = err as Error & { statusCode?: number };
      const status = error.statusCode ?? 500;
      const message = status >= 500 && deps.config.appEnv === "production"
        ? "Internal server error"
        : error.message;
      return sendJson(res, status, { error: message }, corsHeaders);
    }
  };
}
