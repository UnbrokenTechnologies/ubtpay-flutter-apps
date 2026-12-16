# UBT Pay Mobile Backend Adapter (`/v1/*`) & OTP Edge Functions

## Why this adapter exists
The existing UBT Pay web app (`D:\ubtpay`) exposes server logic via TanStack Start server functions (`createServerFn`), which are internal RPC endpoints rather than versioned public mobile APIs. This adapter ports those server handlers to a versioned HTTPS REST API (`/v1/*`) with:
- Server-derived Supabase user identity (`Authorization: Bearer <supabase_jwt>`)
- Rate limiting on mobile login and password reset
- Allowlisted Android password reset redirects (`ubtpay://reset-password`)
- Razorpay order creation in paise, HMAC-SHA256 verification, ownership/amount/currency/capture checks, idempotent order settlement, and webhook support
- Separate gateway capture vs. biller provider settlement (with a `BillProviderAdapter` interface that **fails closed** in sandbox/production until real BBPS credentials are connected)

## Local Setup
```powershell
cd backend
Copy-Item .env.example .env
# Fill SUPABASE_PUBLISHABLE_KEY, SUPABASE_SERVICE_ROLE_KEY, RAZORPAY_KEY_ID, RAZORPAY_KEY_SECRET
npm install
npm test
npm run build
npm start
```

## Endpoints & Dummy Examples

### `POST /v1/auth/login-mobile`
Request:
```json
{ "mobile": "9876543210", "password": "Password123" }
```
Response:
```json
{ "ok": true, "access_token": "<jwt>", "refresh_token": "<refresh>" }
```

### `POST /v1/auth/request-password-reset`
Request:
```json
{ "mobile": "9876543210", "redirectTo": "ubtpay://reset-password" }
```
Response:
```json
{ "ok": true }
```

### `POST /v1/bills/fetch` (Bearer JWT required)
Request:
```json
{ "providerId": "00000000-0000-0000-0000-000000000001", "consumerNumber": "MH123456" }
```
Response (`fake_demo` mode):
```json
{
  "billNumber": "TATA0123456",
  "customerName": "Aarav Sharma",
  "amount": 1420.5,
  "dueDate": "2026-12-20",
  "billPeriod": "01 Nov – 30 Nov",
  "providerName": "Tata Power",
  "categoryName": "Electricity",
  "consumerNumber": "MH123456",
  "simulated": true
}
```
Response (`unconfigured` live BBPS): `503 Service Unavailable` listing missing BBPS requirements.

### `POST /v1/payments/razorpay/checkout` (Bearer JWT required)
Request:
```json
{ "purpose": "wallet_topup", "amount": 500 }
```
Response:
```json
{
  "orderId": "order_Demo123",
  "amount": 500,
  "amountPaise": 50000,
  "keyId": "rzp_test_xxx",
  "currency": "INR"
}
```

### `POST /v1/payments/razorpay/verify` (Bearer JWT required)
Request:
```json
{
  "razorpayOrderId": "order_Demo123",
  "razorpayPaymentId": "pay_Demo456",
  "razorpaySignature": "<hmac-sha256-hex>"
}
```
Response:
```json
{ "purpose": "wallet_topup", "paymentId": null, "alreadySettled": false, "gatewayCaptured": true }
```

## Deploying Supabase Edge Functions (Direct Supabase Integration)
Compatible Edge Functions are included in `backend/supabase-functions/` so the Flutter app can run directly against Supabase (`ysxklxprjhddxrdjzwsd`) without hosting the separate Node server:
1. Review and run `backend/supabase-functions/otp_migration.sql` in Supabase SQL Editor.
2. Set secrets in Supabase (`supabase link --project-ref ysxklxprjhddxrdjzwsd`):
   ```powershell
   supabase secrets set OTP_HMAC_SECRET="<random-32-byte-secret>" RESEND_API_KEY="<resend-key>" OTP_FROM_EMAIL="UBT Pay <no-reply@ubtpay.in>" RAZORPAY_KEY_ID="<rzp-key-id>" RAZORPAY_KEY_SECRET="<rzp-key-secret>"
   ```
3. Deploy:
   ```powershell
   supabase functions deploy send-email-otp --no-verify-jwt
   supabase functions deploy verify-email-otp --no-verify-jwt
   supabase functions deploy login-mobile --no-verify-jwt
   supabase functions deploy request-password-reset --no-verify-jwt
   supabase functions deploy razorpay-checkout
   supabase functions deploy razorpay-verify
   ```
**Note**: Remote OTP, mobile-login, and Razorpay Edge Functions remain unverified until deployed and tested against the live project.
