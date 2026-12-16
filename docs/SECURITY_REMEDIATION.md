# Security & Backend Boundary Remediation Notes

## Findings from `D:\ubtpay\supabase\migrations` & `D:\ubtpay\src\lib`

### 1. `public.wallet_topup(numeric, text)` allows arbitrary self-credit
- **Source**: `20260801095316_1f2f30fd-bcd1-4da0-a0b0-a9f98648e0d4.sql`
- **Issue**: `GRANT EXECUTE ON FUNCTION public.wallet_topup(numeric, text) TO authenticated;` allows any signed-in user to call the RPC directly and credit their own wallet up to ₹1,00,000 without any payment verification.
- **Client Mitigation**: Flutter completely omits and disables direct `wallet_topup` RPC calls; wallet top-up goes strictly through the Razorpay order creation + server verification + `razorpay_settle_order`.
- **Minimal Server SQL Fix** (review and apply to live DB via Supabase SQL Editor — NOT run automatically by this task):
```sql
REVOKE ALL ON FUNCTION public.wallet_topup(numeric, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.wallet_topup(numeric, text) TO service_role;
```

### 2. `public.pay_bill` accepts client-supplied `p_amount` & cashback balance split bug
- **Source**: `20260804153610_b6da1d64-a5e9-4b8c-b0fc-92a182455f9c.sql`
- **Issues**:
  1. `pay_bill` is granted to `authenticated` and trusts `p_amount` supplied by the client.
  2. `pay_bill_for_user` checks `v_wallet.balance + v_wallet.cashback_balance < p_amount`, but then executes `UPDATE public.wallets SET balance = balance - p_amount`, failing the `balance >= 0` check constraint whenever `balance < p_amount` even though `balance + cashback_balance >= p_amount`.
  3. `razorpay.functions.ts` calls `pay_bill_for_user` without `p_require_kyc: false` on Razorpay bill payments, even though `services.tsx` documents that non-KYC users may pay directly via the payment gateway.
- **Minimal Server SQL Fix** (review before applying):
```sql
-- 1) Restrict pay_bill to service_role (so backend adapter verifies bill amount from provider first)
REVOKE ALL ON FUNCTION public.pay_bill(uuid, text, numeric, text, text, date) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.pay_bill(uuid, text, numeric, text, text, date) TO service_role;

-- 2) Split deduction across balance and cashback_balance in pay_bill_for_user:
-- v_from_balance := LEAST(v_wallet.balance, p_amount);
-- v_from_cashback := p_amount - v_from_balance;
-- UPDATE public.wallets
--    SET balance = balance - v_from_balance,
--        cashback_balance = cashback_balance - v_from_cashback,
--        reward_points = reward_points + floor(p_amount/100)::int
--  WHERE user_id = v_uid RETURNING * INTO v_wallet;
```

### 3. `kyc-documents` Storage Policy for Admins
- **Source**: `20260730165226_68484a4a-5ab6-4e4f-a12f-1381c9e8846e.sql`
- **Issue**: Storage `SELECT` policy on `kyc-documents` only checks `auth.uid()::text = (storage.foldername(name))[1]`, blocking admin client signed URLs unless an admin policy exists or signed URLs are minted via `service_role` in the backend adapter after verifying `is_admin`.
- **Mitigation**: Backend adapter exposes `POST /v1/admin/kyc/signed-url` (verifying caller JWT + `user_roles.role = 'admin'`), and minimal SQL policy is documented:
```sql
CREATE POLICY "Admins read all kyc files" ON storage.objects FOR SELECT TO authenticated
USING (bucket_id = 'kyc-documents' AND public.is_admin());
```

### 4. `ad_campaigns` vs `daily_checkin` & `ad_views`
- `daily_checkin(p_campaign_id)` checks `is_active` and logs `ad_views` server-side, enforcing once-per-day per user via `UNIQUE (user_id, checkin_date)`.
- `spin_wheel()` picks weighted segment server-side and enforces once-per-day via `spin_results` date check. Note: adding `UNIQUE (user_id, spin_date)` prevents rare concurrent race conditions:
```sql
CREATE UNIQUE INDEX IF NOT EXISTS spin_results_user_date_uniq ON public.spin_results (user_id, spin_date);
```
