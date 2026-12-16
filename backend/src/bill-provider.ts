export interface FetchedBill {
  billNumber: string;
  customerName: string;
  amount: number;
  dueDate: string;
  billPeriod: string;
  providerName: string;
  categoryName: string;
  consumerNumber: string;
  simulated: boolean;
}

export interface ProviderSettlementResult {
  settled: boolean;
  providerRef: string;
  status: "success" | "pending" | "failed";
  message: string;
}

export interface BillProviderAdapter {
  readonly mode: string;
  readonly isConfigured: boolean;
  fetchBill(input: {
    categorySlug: string;
    categoryName: string;
    providerName: string;
    providerCode: string;
    consumerNumber: string;
  }): Promise<FetchedBill>;
  settleBill(input: {
    providerCode: string;
    consumerNumber: string;
    amountInRupees: number;
    billNumber: string;
    idempotencyKey: string;
  }): Promise<ProviderSettlementResult>;
}

function fnv1aHash(input: string): number {
  let h = 2166136261;
  for (let i = 0; i < input.length; i += 1) {
    h ^= input.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  return Math.abs(h);
}

const FIRST = ["Aarav", "Diya", "Rohan", "Meera", "Kabir", "Ananya", "Vikram", "Isha", "Arjun", "Neha"];
const LAST = ["Sharma", "Iyer", "Nair", "Patel", "Gupta", "Reddy", "Bose", "Kulkarni", "Singh", "Menon"];

const BASE_AMOUNT: Record<string, [number, number]> = {
  electricity: [640, 3800],
  water: [180, 1200],
  gas: [420, 1600],
  broadband: [499, 2199],
  mobile: [199, 1199],
  dth: [299, 999],
  fastag: [200, 2000],
  insurance: [1200, 9500],
  "credit-card": [1500, 24000],
  "municipal-tax": [900, 12000],
  education: [2500, 45000],
};

/**
 * Deterministic simulated biller ported from D:\ubtpay\src\lib\bills.server.ts.
 * Strictly isolated to demo / automated tests. Never used for real money.
 */
export class FakeDemoBillProvider implements BillProviderAdapter {
  readonly mode = "fake_demo";
  readonly isConfigured = true;

  async fetchBill(args: {
    categorySlug: string;
    categoryName: string;
    providerName: string;
    providerCode: string;
    consumerNumber: string;
  }): Promise<FetchedBill> {
    const normalized = args.consumerNumber.toUpperCase();
    const seed = fnv1aHash(`${args.providerCode}:${normalized}`);
    const [min, max] = BASE_AMOUNT[args.categorySlug] ?? [300, 2500];
    const amount = Math.round((min + (seed % (max - min)) + (seed % 97)) * 100) / 100;

    const due = new Date();
    due.setDate(due.getDate() + ((seed % 18) - 4));

    const periodEnd = new Date();
    periodEnd.setDate(1);
    periodEnd.setDate(0);
    const periodStart = new Date(periodEnd.getFullYear(), periodEnd.getMonth(), 1);
    const fmt = (d: Date) => d.toLocaleDateString("en-IN", { day: "2-digit", month: "short" });

    return {
      billNumber: `${args.providerCode.slice(0, 4)}${(seed % 10000000).toString().padStart(7, "0")}`,
      customerName: `${FIRST[seed % FIRST.length]} ${LAST[(seed >> 3) % LAST.length]}`,
      amount,
      dueDate: due.toISOString().slice(0, 10),
      billPeriod: `${fmt(periodStart)} – ${fmt(periodEnd)}`,
      providerName: args.providerName,
      categoryName: args.categoryName,
      consumerNumber: normalized,
      simulated: true,
    };
  }

  async settleBill(input: {
    providerCode: string;
    consumerNumber: string;
    amountInRupees: number;
    billNumber: string;
    idempotencyKey: string;
  }): Promise<ProviderSettlementResult> {
    return {
      settled: true,
      providerRef: `DEMO-${fnv1aHash(input.idempotencyKey).toString(36).toUpperCase()}`,
      status: "success",
      message: "Demo simulated bill settlement",
    };
  }
}

export class UnconfiguredBillProvider implements BillProviderAdapter {
  readonly mode = "unconfigured";
  readonly isConfigured = false;

  private failMessage(): never {
    const err = new Error(
      "Live biller aggregator (BBPS) is not configured. Missing: BBPS_BASE_URL, BBPS_AGENT_ID, BBPS_API_KEY and signed bill fetch/pay/status integration.",
    );
    (err as Error & { statusCode?: number }).statusCode = 503;
    throw err;
  }

  async fetchBill(): Promise<FetchedBill> {
    this.failMessage();
  }

  async settleBill(): Promise<ProviderSettlementResult> {
    this.failMessage();
  }
}

export function createBillProviderAdapter(mode: "unconfigured" | "fake_demo" | "bbps"): BillProviderAdapter {
  if (mode === "fake_demo") return new FakeDemoBillProvider();
  return new UnconfiguredBillProvider();
}
