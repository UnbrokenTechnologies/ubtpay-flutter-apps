# UBT Pay — Web-to-Flutter Parity & Gap Matrix

Last updated: 2026-12-13  
Source web repository: `D:\ubtpay` (TanStack Start + React 19 + Supabase + Drizzle)  
Target mobile solution: `d:\ubtpay-flutter-apps` (Flutter Android + Versioned HTTPS Adapter)

---

## 1. Schema & Migration Reconciliation Notes

Inspected `supabase/migrations/*.sql`, `drizzle/migrations/*.sql`, and `src/integrations/supabase/types.ts`:

1. **`ad_campaigns` & `ad_views` & `daily_checkin(p_campaign_id)`**: Defined in `drizzle/migrations/0000_ad_campaigns.sql` and present in `types.ts`, absent from `supabase/migrations/`. Flutter & backend use `daily_checkin(p_campaign_id: uuid | null)` matching `types.ts`.
2. **Public Read RLS Tightening**: `drizzle/migrations/0001_restrict_selected_public_read_policies.sql` restricts `checkin_rewards` & `spin_segments` to `is_active = true OR is_admin()`, `reward_settings` to authenticated users, `company_settings` to `singleton = true OR is_admin()`, and `seo_pages` to `is_active = true OR is_admin()`.
3. **Branding Reconciliation**: `company_settings` SQL migration defaults `company_name` to `'PaySetu'` and `support_email` to `'support@paysetu.in'`, while the web UI and `contact.tsx` / `Logo.tsx` fall back to `'UBT Pay'` and `'ubtpay@gmail.com'`. Flutter displays `company_settings` from backend when configured and falls back to `'UBT Pay'` (and shows `DEMO` banner/appId in Demo mode).
4. **Simulated Bill Fetching (`bills.server.ts`)**: `deriveBill` hashes `providerCode:consumerNumber` to fabricate customer name, bill number, period, due date, and amount. **Strictly isolated to Demo mode** and tested fake provider; live bill payments are blocked until a real BBPS/aggregator provider is configured.
5. **Security Boundary Findings** (see `docs/SECURITY_REMEDIATION.md`):
   - `wallet_topup` RPC is granted to `authenticated` in `20260801095316` (dead code in UI, unsafe direct credit). Never called by Flutter; fix documented.
   - `pay_bill` RPC allows client-supplied `p_amount` and `pay_bill_for_user` subtracts total `p_amount` from `balance` alone despite checking `balance + cashback_balance >= p_amount`. Also `razorpay.functions.ts` omits `p_require_kyc: false` for direct Razorpay bill payments. Backend adapter handles server-verified amounts and documents minimal SQL fix.
   - `send-email-otp` / `verify-email-otp` Edge Functions are invoked in `auth.tsx` but missing from `supabase/functions/` in the web repo. Compatible implementations are supplied in `backend/supabase-functions/`.

---

## 2. Route & Action Parity Matrix

| Route / Feature | Web Source File | Flutter Screen / Route | Role | Backend Contract / RPC / Table | Tests | Status |
|---|---|---|---|---|---|---|
| `/` Public Home | `src/routes/index.tsx` | Removed per user request (app boots directly to `/auth` or `/dashboard`) | Public / Auth | Redirect `/` -> `/auth?mode=login` (or `/dashboard` if signed in) | Widget | Removed on request |
| `/services` & `/services?slug=` | `src/routes/services.tsx` | `ServicesScreen` (`/services`, `/services/:slug`) | Public | Static + dynamic `bill_categories` & `providers` by slug | Widget | Implemented |
| `/offers` Offers & Coupons | `src/routes/offers.tsx` | `OffersScreen` (`/offers`) | Public | `offers`, `coupons` filtered by `isCurrentPromotion` (IST end-of-day) | Unit + Widget | Implemented |
| `/about` About Us | `src/routes/about.tsx` | `InfoPageScreen` (`/about`) | Public | Static copy + `company_settings` | Widget | Implemented |
| `/contact` Contact & Grievance | `src/routes/contact.tsx` | `ContactScreen` (`/contact`) | Public | `company_settings` (`support_email`, `support_phone`, `whatsapp_number`, address, `gstin`) + `url_launcher` (`mailto:`, `tel:`, `wa.me`) | Widget | Implemented |
| `/privacy-policy` | `src/routes/privacy-policy.tsx` | `LegalPageScreen` (`/privacy-policy`) | Public | Static policy prose | Widget | Implemented |
| `/terms-and-conditions` | `src/routes/terms-and-conditions.tsx` | `LegalPageScreen` (`/terms-and-conditions`) | Public | Static terms prose | Widget | Implemented |
| `/refund-policy` | `src/routes/refund-policy.tsx` | `LegalPageScreen` (`/refund-policy`) | Public | Static refund policy + FAQs | Widget | Implemented |
| `/cookie-policy` | `src/routes/cookie-policy.tsx` | `LegalPageScreen` (`/cookie-policy`) | Public | Static storage/cookie notice (adapted note for Android secure storage) | Widget | Implemented |
| `/disclaimer` | `src/routes/disclaimer.tsx` | `LegalPageScreen` (`/disclaimer`) | Public | Static disclaimer prose | Widget | Implemented |
| `/auth` Login (mobile + password + remember) | `src/routes/auth.tsx`, `src/lib/auth.functions.ts` | `AuthScreen` (`/auth?mode=login`) | Public | `POST /v1/auth/login-mobile` -> `supabase.auth.setSession`, `flutter_secure_storage` (never stores password) | Unit + Widget + Backend | Implemented |
| `/auth?mode=register` Signup + Referral + Email OTP | `src/routes/auth.tsx`, `handle_new_user` trigger | `AuthScreen` (`/auth?mode=register`) | Public | `supabase.auth.signUp(data: {full_name, mobile_number, referral_code?})` + `send-email-otp` + `verify-email-otp` + 60s resend timer | Unit + Widget + Backend | Implemented |
| `/auth?mode=forgot` Forgot Password | `src/routes/auth.tsx`, `src/lib/auth.functions.ts` | `AuthScreen` (`/auth?mode=forgot`) | Public | `POST /v1/auth/request-password-reset` (allowlisted Android deep link `ubtpay://reset-password` or HTTPS App Link) | Unit + Backend | Implemented |
| `/reset-password` Deep-link Reset | `src/routes/reset-password.tsx` | `ResetPasswordScreen` (`/reset-password`) | Recovery Session | `supabase.auth.updateUser({ password })` via Android deep link | Widget | Implemented |
| Logout & Session Restore | `src/components/layout/AppShell.tsx`, `use-auth.tsx` | `AuthNotifier` + `AppShell` | Authenticated | `supabase.auth.signOut()`, clears Riverpod private providers & secure storage if `remember=false` | Unit | Implemented |
| `/dashboard` Dashboard | `src/routes/_authenticated/dashboard.tsx` | `DashboardScreen` (`/dashboard`) | Authenticated | `profiles`, `wallets`, `bill_payments`, `bill_categories`, `saved_billers`, `notifications`, `offers` | Widget | Implemented |
| `/pay` Category & Provider Search | `src/routes/_authenticated/pay.index.tsx` | `PayScreen` (`/pay`) | Authenticated | `bill_categories`, `providers`, `saved_billers` (dynamic category loading, search, deep link `?category=` / `?biller=`) | Widget | Implemented |
| `/pay/$providerId` Fetch & Pay | `src/routes/_authenticated/pay.$providerId.tsx` | `PayProviderScreen` (`/pay/:providerId`) | Authenticated | `POST /v1/bills/fetch`, `pay_bill` / `POST /v1/bills/pay-wallet` (KYC-gated), `POST /v1/payments/razorpay/checkout` + `verify`, `saved_billers.insert` | Unit + Widget + Backend | Implemented (Live bill blocked w/o BBPS) |
| `/wallet` Wallet & Razorpay Top-up | `src/routes/_authenticated/wallet.tsx` | `WalletScreen` (`/wallet`) | Authenticated | `wallets`, `wallet_transactions`, `POST /v1/payments/razorpay/checkout` + `verify`, `razorpay_flutter` native checkout (`wallet_topup` RPC disabled!) | Unit + Widget + Backend | Implemented |
| `/transactions` Payment History | `src/routes/_authenticated/transactions.index.tsx` | `TransactionsScreen` (`/transactions`) | Authenticated | `bill_payments` + category/status/search filters + repeat pay | Widget | Implemented |
| `/transactions/$paymentId` Receipt | `src/routes/_authenticated/transactions.$paymentId.tsx` | `ReceiptScreen` (`/transactions/:paymentId`) | Authenticated | `bill_payments`, `payment_receipts`, native PDF generation (`pdf` package) + Android share (`share_plus`) | Widget | Implemented |
| `/billers` Saved Billers | `src/routes/_authenticated/billers.tsx` | `BillersScreen` (`/billers`) | Authenticated | `saved_billers` (`select`, `update is_favorite`, `delete`) | Widget | Implemented |
| `/cashback` Cashback Rules & History | `src/routes/_authenticated/cashback.tsx` | `CashbackScreen` (`/cashback`) | Authenticated | `wallets`, `cashback_rules`, `cashback_transactions` | Widget | Implemented |
| `/referral` Refer & Earn | `src/routes/_authenticated/referral.tsx` | `ReferralScreen` (`/referral`) | Authenticated | `profiles.referral_code`, `referrals`, copy & Android native share | Widget | Implemented |
| `/rewards` Check-in, Spin, Redeem | `src/routes/_authenticated/rewards.tsx`, `AdGateDialog.tsx`, `SpinWheel.tsx` | `RewardsScreen` (`/rewards`) | Authenticated | `checkin_rewards`, `spin_segments`, `reward_settings`, `daily_checkins`, `spin_results`, `ad_campaigns`, RPCs `daily_checkin`, `spin_wheel`, `redeem_points` | Unit + Widget | Implemented (Native AdGate replaces AdSense `<ins>`) |
| `/reminders` Reminders & Auto-pay | `src/routes/_authenticated/reminders.tsx` | `RemindersScreen` (`/reminders`) | Authenticated | `bill_reminders` CRUD + `flutter_local_notifications` local scheduling + server `process_bill_reminders` note | Unit + Widget | Implemented |
| `/notifications` Notification Inbox | `src/routes/_authenticated/notifications.tsx` | `NotificationsScreen` (`/notifications`) | Authenticated | `notifications` (`select`, mark-all-read, mark-one-read) + Supabase Realtime listener | Widget | Implemented |
| `/profile` Profile Edit | `src/routes/_authenticated/profile.tsx` | `ProfileScreen` (`/profile`) | Authenticated | `profiles` (`select`, `update` full_name/address/city/state/pincode) | Widget | Implemented |
| `/settings` Settings & Activity Logs | `src/routes/_authenticated/settings.tsx`, `useActivityLogs` | `SettingsScreen` (`/settings`) | Authenticated | `user_settings`, theme toggle, Android notification permission (`permission_handler`), `activity_logs` viewer | Widget | Implemented |
| `/kyc` KYC Upload & Status | `src/routes/_authenticated/kyc.tsx` | `KycScreen` (`/kyc`) | Authenticated | `kyc_documents`, private bucket `kyc-documents` (`upload`, `remove`, `createSignedUrl`), 5 MB / PNG,JPG,WEBP,PDF limit | Unit + Widget | Implemented |
| `/support` Support Tickets | `src/routes/_authenticated/support.tsx`, `useTicketMessages` | `SupportScreen` (`/support`) | Authenticated | `support_tickets` (`select`, `insert`), `support_messages` (`select`, `insert` reply conversation) | Widget | Implemented |
| `/admin` Overview | `src/routes/_authenticated/admin.tsx`, `admin.index.tsx` | Excluded from mobile app (Web-only) | Admin (`user_roles.role = 'admin'`) | Web Admin Portal | - | Web-only (excluded per user request) |
| `/admin/users` Customers & Wallets | `src/routes/_authenticated/admin.users.tsx` | Excluded from mobile app (Web-only) | Admin | Web Admin Portal | - | Web-only (excluded per user request) |
| `/admin/transactions` Payments, Ledger, Orders | `src/routes/_authenticated/admin.transactions.tsx` | Excluded from mobile app (Web-only) | Admin | Web Admin Portal | - | Web-only (excluded per user request) |
| `/admin/kyc` KYC Queue & Review | `src/routes/_authenticated/admin.kyc.tsx` | Excluded from mobile app (Web-only) | Admin | Web Admin Portal | - | Web-only (excluded per user request) |
| `/admin/support` Ticket Inbox & Replies | `src/routes/_authenticated/admin.support.tsx` | Excluded from mobile app (Web-only) | Admin | Web Admin Portal | - | Web-only (excluded per user request) |
| `/admin/catalogue` Categories & Providers | `src/routes/_authenticated/admin.catalogue.tsx` | Excluded from mobile app (Web-only) | Admin | Web Admin Portal | - | Web-only (excluded per user request) |
| `/admin/marketing` Offers, Coupons, Banners | `src/routes/_authenticated/admin.marketing.tsx` | Excluded from mobile app (Web-only) | Admin | Web Admin Portal | - | Web-only (excluded per user request) |
| `/admin/rewards` Cashback, Checkin, Spin, Settings | `src/routes/_authenticated/admin.rewards.tsx` | Excluded from mobile app (Web-only) | Admin | Web Admin Portal | - | Web-only (excluded per user request) |
| `/admin/ads` Ad Campaigns | `src/routes/_authenticated/admin.ads.tsx` | Excluded from mobile app (Web-only) | Admin | Web Admin Portal | - | Web-only (excluded per user request) |
| `/admin/company` Company Settings | `src/routes/_authenticated/admin.company.tsx` | Excluded from mobile app (Web-only) | Admin | Web Admin Portal | - | Web-only (excluded per user request) |
| `/admin/seo` SEO Pages Metadata | `src/routes/_authenticated/admin.seo.tsx` | Excluded from mobile app (Web-only) | Admin | Web Admin Portal | - | Web-only (excluded per user request) |

---

## 3. Web-Only / Simulated / Disabled Behaviour Notes

- **Web-only Admin Portal & SSR `<head>` / JSON-LD / AdSense `<script>` / `sitemap.xml`**: Admin operations (`/admin/*`), SEO metadata, and AdSense/web campaign configuration remain on the web app per user request. Native Android renders native user screens instead of HTML `<head>` tags or web AdSense DOM `<ins>` slots. In `Rewards`, `AdGateDialog` renders native countdown + image/video/external click-through or sponsored timer notice for `adsense` slots without using a WebView wrapper for the app.
- **Simulated Bill Fetch (`bills.server.ts`)**: `deriveBill` is a deterministic hash mock. In `demo` mode it runs cleanly offline; in `sandbox` / `production` mode live bill fetch & payment require a configured real BBPS/biller aggregator adapter, otherwise live bill payments fail closed with a clear message listing missing provider requirements.
- **Server-side Scheduler (`process_bill_reminders`)**: Auto-pay execution and server push delivery require a backend cron (e.g. Supabase `pg_cron` or scheduled backend worker) + FCM server key. On Android, local due-date reminders are scheduled via `flutter_local_notifications` when permitted.
- **Disabled Unsafe RPCs**: `wallet_topup` RPC is never exposed in Flutter UI/repositories; wallet credits occur only after verified Razorpay server settlement (`razorpay_settle_order`).
