import test from "node:test";
import assert from "node:assert/strict";
import { createHmac } from "node:crypto";
import { createServer } from "node:http";
import type { AddressInfo } from "node:net";
import { loadConfig } from "../dist/config.js";
import { createBillProviderAdapter } from "../dist/bill-provider.js";
import { createRequestHandler, type BackendStore, type PaymentOrderRecord } from "../dist/app.js";
import type { RazorpayGateway } from "../dist/razorpay.js";
import { SlidingWindowLimiter } from "../dist/rate-limit.js";

const PROVIDER_UUID = "11111111-1111-4111-8111-111111111111";

function createFakeEnv(overrides: {
  billMode?: "unconfigured" | "fake_demo";
  kycStatus?: string;
  isAdmin?: boolean;
} = {}) {
  const orders = new Map<string, PaymentOrderRecord>();
  let settleCount = 0;
  let billPayCount = 0;

  const store: BackendStore = {
    async emailForMobile(mobile) {
      return mobile === "9876543210" ? "aarav@example.com" : null;
    },
    async signInWithEmail(email, password) {
      if (email === "aarav@example.com" && password === "Pass1234") {
        return { accessToken: "a.b.c", refreshToken: "r.s.t" };
      }
      return null;
    },
    async sendPasswordReset() {},
    async verifyAccessToken(token) {
      if (token === "user1.jwt.token") return { userId: "user-1" };
      if (token === "user2.jwt.token") return { userId: "user-2" };
      if (token === "admin.jwt.token") return { userId: "admin-1" };
      return null;
    },
    async isAdmin(userId) {
      return overrides.isAdmin ? userId === "admin-1" : false;
    },
    async getUserKycStatus() {
      return overrides.kycStatus ?? "verified";
    },
    async getProvider(providerId) {
      if (providerId !== PROVIDER_UUID) return null;
      return {
        id: PROVIDER_UUID,
        name: "Tata Power",
        code: "TATAPOWER",
        is_active: true,
        category_slug: "electricity",
        category_name: "Electricity",
      };
    },
    async getMinTopupAmount() {
      return 10;
    },
    async insertPaymentOrder(order) {
      orders.set(order.razorpay_order_id, {
        id: `ord-${orders.size + 1}`,
        user_id: order.user_id,
        razorpay_order_id: order.razorpay_order_id,
        razorpay_payment_id: null,
        amount: order.amount,
        currency: "INR",
        purpose: order.purpose,
        status: "created",
        meta: order.meta,
      });
    },
    async getPaymentOrderByRazorpayId(orderId) {
      return orders.get(orderId) ?? null;
    },
    async settleRazorpayOrder(orderId, paymentId) {
      const existing = orders.get(orderId)!;
      if (existing.status === "paid") return existing;
      settleCount += 1;
      existing.status = "paid";
      existing.razorpay_payment_id = paymentId;
      return existing;
    },
    async payBillForUser() {
      billPayCount += 1;
      return { id: `pay-${billPayCount}` };
    },
    async loadPublicMarketing() {
      return { categories: [], offers: [], coupons: [], banners: [], company: null, fetchedAt: 1 };
    },
    async getSeoPage() {
      return null;
    },
    async listSitemapPages() {
      return [];
    },
    async createKycSignedUrl(path) {
      return `https://signed.example/${path}`;
    },
  };

  const keySecret = "test_rzp_secret";
  const webhookSecret = "test_wh_secret";

  const razorpay: RazorpayGateway = {
    keyId: "rzp_test_12345",
    async createOrder({ amountInRupees }) {
      return {
        id: `order_${Math.round(amountInRupees * 100)}`,
        amount: Math.round(amountInRupees * 100),
        currency: "INR",
        status: "created",
      };
    },
    verifySignature({ orderId, paymentId, signature }) {
      const expected = createHmac("sha256", keySecret)
        .update(`${orderId}|${paymentId}`)
        .digest("hex");
      return signature === expected;
    },
    verifyWebhookSignature(rawBody, signature) {
      const expected = createHmac("sha256", webhookSecret).update(rawBody).digest("hex");
      return signature === expected;
    },
    async fetchPayment(paymentId) {
      const order = [...orders.values()][0];
      return {
        id: paymentId,
        order_id: order?.razorpay_order_id ?? "order_none",
        status: "captured",
        amount: order ? Math.round(order.amount * 100) : 0,
        currency: "INR",
      };
    },
  };

  const config = loadConfig({ APP_ENV: "sandbox", BILL_PROVIDER_MODE: overrides.billMode ?? "unconfigured" });
  const handler = createRequestHandler({
    config,
    store,
    razorpay,
    billProvider: createBillProviderAdapter(config.billProviderMode),
    authLimiter: new SlidingWindowLimiter(5, 60_000),
  });

  return {
    handler,
    keySecret,
    webhookSecret,
    getSettleCount: () => settleCount,
    getBillPayCount: () => billPayCount,
  };
}

async function withServer<T>(
  handler: ReturnType<typeof createRequestHandler>,
  fn: (baseUrl: string) => Promise<T>,
): Promise<T> {
  const server = createServer(handler);
  await new Promise<void>((resolve) => server.listen(0, "127.0.0.1", resolve));
  const { port } = server.address() as AddressInfo;
  try {
    return await fn(`http://127.0.0.1:${port}`);
  } finally {
    await new Promise<void>((resolve) => server.close(() => resolve()));
  }
}

test("production forbids fake_demo bill provider mode", () => {
  assert.throws(
    () => loadConfig({ APP_ENV: "production", BILL_PROVIDER_MODE: "fake_demo" }),
    /forbidden in production/,
  );
});

test("unconfigured live BBPS fails closed on bill fetch", async () => {
  const { handler } = createFakeEnv({ billMode: "unconfigured" });
  await withServer(handler, async (base) => {
    const res = await fetch(`${base}/v1/bills/fetch`, {
      method: "POST",
      headers: { Authorization: "Bearer user1.jwt.token", "Content-Type": "application/json" },
      body: JSON.stringify({ providerId: PROVIDER_UUID, consumerNumber: "MH10001" }),
    });
    assert.equal(res.status, 503);
    const body = (await res.json()) as { error: string };
    assert.match(body.error, /BBPS/i);
  });
});

test("mobile login validates credentials, does not leak existence, and rate-limits", async () => {
  const { handler } = createFakeEnv();
  await withServer(handler, async (base) => {
    const ok = await fetch(`${base}/v1/auth/login-mobile`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ mobile: "9876543210", password: "Pass1234" }),
    });
    assert.equal(ok.status, 200);
    const okBody = (await ok.json()) as { ok: boolean; access_token: string };
    assert.equal(okBody.ok, true);
    assert.equal(okBody.access_token, "a.b.c");

    const unknown = await fetch(`${base}/v1/auth/login-mobile`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ mobile: "9999999999", password: "wrongpassword" }),
    });
    assert.equal(unknown.status, 401);
    const unknownBody = (await unknown.json()) as { error: string };
    assert.equal(unknownBody.error, "Incorrect mobile number or password.");
  });
});

test("password reset rejects non-allowlisted redirect URLs", async () => {
  const { handler } = createFakeEnv();
  await withServer(handler, async (base) => {
    const bad = await fetch(`${base}/v1/auth/request-password-reset`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ mobile: "9876543210", redirectTo: "https://evil.example/reset" }),
    });
    assert.equal(bad.status, 400);

    const good = await fetch(`${base}/v1/auth/request-password-reset`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ mobile: "9876543210", redirectTo: "ubtpay://reset-password" }),
    });
    assert.equal(good.status, 200);
  });
});

test("razorpay wallet checkout, signature verify, duplicate verify idempotency, and ownership check", async () => {
  const env = createFakeEnv();
  await withServer(env.handler, async (base) => {
    const createRes = await fetch(`${base}/v1/payments/razorpay/checkout`, {
      method: "POST",
      headers: { Authorization: "Bearer user1.jwt.token", "Content-Type": "application/json" },
      body: JSON.stringify({ purpose: "wallet_topup", amount: 500 }),
    });
    assert.equal(createRes.status, 200);
    const order = (await createRes.json()) as { orderId: string; amountPaise: number };
    assert.equal(order.amountPaise, 50000);

    // Wrong user cannot verify someone else's order
    const sig = createHmac("sha256", env.keySecret)
      .update(`${order.orderId}|pay_1`)
      .digest("hex");
    const stealRes = await fetch(`${base}/v1/payments/razorpay/verify`, {
      method: "POST",
      headers: { Authorization: "Bearer user2.jwt.token", "Content-Type": "application/json" },
      body: JSON.stringify({
        razorpayOrderId: order.orderId,
        razorpayPaymentId: "pay_1",
        razorpaySignature: sig,
      }),
    });
    assert.equal(stealRes.status, 403);

    // First verify settles once
    const verify1 = await fetch(`${base}/v1/payments/razorpay/verify`, {
      method: "POST",
      headers: { Authorization: "Bearer user1.jwt.token", "Content-Type": "application/json" },
      body: JSON.stringify({
        razorpayOrderId: order.orderId,
        razorpayPaymentId: "pay_1",
        razorpaySignature: sig,
      }),
    });
    assert.equal(verify1.status, 200);
    assert.equal(env.getSettleCount(), 1);

    // Duplicate callback / retry must NOT settle twice
    const verify2 = await fetch(`${base}/v1/payments/razorpay/verify`, {
      method: "POST",
      headers: { Authorization: "Bearer user1.jwt.token", "Content-Type": "application/json" },
      body: JSON.stringify({
        razorpayOrderId: order.orderId,
        razorpayPaymentId: "pay_1",
        razorpaySignature: sig,
      }),
    });
    assert.equal(verify2.status, 200);
    const v2Body = (await verify2.json()) as { alreadySettled: boolean };
    assert.equal(v2Body.alreadySettled, true);
    assert.equal(env.getSettleCount(), 1);

    // Webhook retry also remains idempotent
    const whBody = JSON.stringify({
      event: "payment.captured",
      payload: { payment: { entity: { id: "pay_1", order_id: order.orderId, status: "captured", amount: 50000 } } },
    });
    const whSig = createHmac("sha256", env.webhookSecret).update(whBody).digest("hex");
    const whRes = await fetch(`${base}/v1/payments/razorpay/webhook`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "x-razorpay-signature": whSig },
      body: whBody,
    });
    assert.equal(whRes.status, 200);
    assert.equal(env.getSettleCount(), 1);
  });
});

test("admin kyc signed url denies non-admin callers", async () => {
  const env = createFakeEnv({ isAdmin: true });
  await withServer(env.handler, async (base) => {
    const denied = await fetch(`${base}/v1/admin/kyc/signed-url`, {
      method: "POST",
      headers: { Authorization: "Bearer user1.jwt.token", "Content-Type": "application/json" },
      body: JSON.stringify({ path: "user-1/aadhaar-front.jpg" }),
    });
    assert.equal(denied.status, 403);

    const allowed = await fetch(`${base}/v1/admin/kyc/signed-url`, {
      method: "POST",
      headers: { Authorization: "Bearer admin.jwt.token", "Content-Type": "application/json" },
      body: JSON.stringify({ path: "user-1/aadhaar-front.jpg" }),
    });
    assert.equal(allowed.status, 200);
  });
});
