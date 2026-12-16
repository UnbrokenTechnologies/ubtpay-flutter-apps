import { createHmac, timingSafeEqual } from "node:crypto";

const RAZORPAY_API = "https://api.razorpay.com/v1";

export interface RazorpayOrder {
  id: string;
  amount: number;
  currency: string;
  status: string;
}

export interface RazorpayPayment {
  id: string;
  order_id: string;
  status: string;
  amount: number;
  currency?: string;
}

export interface RazorpayGateway {
  readonly keyId: string;
  createOrder(input: {
    amountInRupees: number;
    receipt: string;
    notes?: Record<string, string>;
  }): Promise<RazorpayOrder>;
  verifySignature(input: {
    orderId: string;
    paymentId: string;
    signature: string;
  }): boolean;
  verifyWebhookSignature(rawBody: string, signature: string): boolean;
  fetchPayment(paymentId: string): Promise<RazorpayPayment>;
}

export class HttpRazorpayGateway implements RazorpayGateway {
  readonly keyId: string;
  private readonly keySecret: string;
  private readonly webhookSecret: string;

  constructor(keyId: string, keySecret: string, webhookSecret = "") {
    this.keyId = keyId;
    this.keySecret = keySecret;
    this.webhookSecret = webhookSecret;
  }

  private assertConfigured() {
    if (!this.keyId || !this.keySecret) {
      const err = new Error("Razorpay credentials are not configured on the server.");
      (err as Error & { statusCode?: number }).statusCode = 503;
      throw err;
    }
  }

  private authHeader() {
    return `Basic ${Buffer.from(`${this.keyId}:${this.keySecret}`).toString("base64")}`;
  }

  async createOrder(input: {
    amountInRupees: number;
    receipt: string;
    notes?: Record<string, string>;
  }): Promise<RazorpayOrder> {
    this.assertConfigured();
    const amountPaise = Math.round(input.amountInRupees * 100);
    const response = await fetch(`${RAZORPAY_API}/orders`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: this.authHeader(),
      },
      body: JSON.stringify({
        amount: amountPaise,
        currency: "INR",
        receipt: input.receipt.slice(0, 40),
        notes: input.notes ?? {},
        payment_capture: 1,
      }),
    });

    if (!response.ok) {
      throw new Error(`Razorpay order creation failed (${response.status})`);
    }
    return (await response.json()) as RazorpayOrder;
  }

  verifySignature(input: { orderId: string; paymentId: string; signature: string }): boolean {
    this.assertConfigured();
    const expected = createHmac("sha256", this.keySecret)
      .update(`${input.orderId}|${input.paymentId}`)
      .digest("hex");
    const given = Buffer.from(input.signature);
    const want = Buffer.from(expected);
    return given.length === want.length && timingSafeEqual(given, want);
  }

  verifyWebhookSignature(rawBody: string, signature: string): boolean {
    if (!this.webhookSecret || !signature) return false;
    const expected = createHmac("sha256", this.webhookSecret).update(rawBody).digest("hex");
    const given = Buffer.from(signature);
    const want = Buffer.from(expected);
    return given.length === want.length && timingSafeEqual(given, want);
  }

  async fetchPayment(paymentId: string): Promise<RazorpayPayment> {
    this.assertConfigured();
    const response = await fetch(`${RAZORPAY_API}/payments/${encodeURIComponent(paymentId)}`, {
      headers: { Authorization: this.authHeader() },
    });
    if (!response.ok) {
      throw new Error("Could not confirm payment with Razorpay.");
    }
    return (await response.json()) as RazorpayPayment;
  }
}
