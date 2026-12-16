# UBT Pay — Flutter Android App & Backend Adapter

Native Flutter Android application for **UBT Pay** (utility bill payments, wallet, Razorpay top-up & checkout, cashback, rewards, reminders, KYC, and support), backed by **Supabase** and a versioned Node/TypeScript mobile API adapter + Edge Functions.

> **Important:** `APP_ENV=demo` uses isolated in-memory/simulated data with zero live charges or production writes. `APP_ENV=production` fails closed if remote credentials or live bill provider settings are missing.

---

## Repository Structure

| Path | Description |
| --- | --- |
| [`app/`](app/) | Flutter application (Material 3, Riverpod, GoRouter, `supabase_flutter`, `razorpay_flutter`, native Android location security channel) |
| [`backend/`](backend/) | Versioned HTTPS adapter (`/v1/*`), SQL schemas (`sql/`), and Supabase Edge Functions (`supabase-functions/`) |
| [`config/`](config/) | Public runtime config templates (`demo.json`, `sandbox.example.json`, `production.example.json`) |
| [`scripts/`](scripts/) | Windows PowerShell automation (`setup.ps1`, `check.ps1`, `run-phone.ps1`, `build-release.ps1`, `install-phone.ps1`, `preview-web.ps1`) |
| [`docs/`](docs/) | Feature parity matrix ([`PARITY.md`](docs/PARITY.md)) and backend security notes ([`SECURITY_REMEDIATION.md`](docs/SECURITY_REMEDIATION.md)) |
| [`WINDOWS_SETUP.md`](WINDOWS_SETUP.md) | Windows toolchain setup guide without Android Studio or emulators |

---

## Key Capabilities

- **Authentication & Onboarding:** Direct launch to Auth screen, 2-step account creation with password strength meter and Terms/Privacy consent, 6–8 digit email verification / confirmation link support, email or mobile sign-in, forgot password, and `ubtpay://` Android deep links (`reset-password`, `auth-callback`).
- **Dashboard & Header Wallet Chip:** Live wallet balance chip in the header, KYC status pill, monthly spend & cashback summary, service category shortcuts, active offers, saved billers, and reminders.
- **Bill Payments & Wallet:** Category -> provider search -> consumer validation -> bill review -> wallet or Razorpay checkout, receipts (PDF/share), transaction history, and idempotent order verification.
- **Rewards, KYC & Support:** Daily check-in streaks, spin wheel, points redemption, referral sharing, private KYC document upload (<= 5 MB limit) & status tracking, bill reminders, local notifications, and support tickets.
- **Security Location Logging:** Native Android location service (`in.ubtpay.app/location`) captures coordinates, locality, accuracy, and device info during authenticated sessions, app resume, and payments, storing audit trails in `public.activity_logs` (with an optional schema in `backend/sql/security_location_logs.sql`).

---

## Quick Start (Windows PowerShell)

### 1. First-Time Toolchain Setup (No Android Studio Required)
```powershell
cd d:\ubtpay-flutter-apps
.\scripts\setup.ps1 -PersistUserEnv
```

### 2. Run Static Analysis, Unit/Widget Tests, Backend Tests & Demo Debug APK
```powershell
cd d:\ubtpay-flutter-apps
.\scripts\check.ps1
```

### 3. Run or Test on a Physical Android Phone (USB Debugging)
```powershell
cd d:\ubtpay-flutter-apps
adb devices -l
.\scripts\run-phone.ps1 -Mode demo
# Or run integration tests:
.\scripts\run-phone.ps1 -Mode demo -IntegrationTest
```

---

## Configuration & Release Signing

Secrets (`backend/.env`, `config/sandbox.json`, `config/production.json`, `app/android/key.properties`, `*.jks`) are gitignored and must never be committed.

1. **Runtime config:** Copy `config/production.example.json` to `config/production.json` (or `sandbox.example.json` to `config/sandbox.json`) and set `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY`.
2. **Release keystore (first time, stored outside the repository):**
   ```powershell
   .\scripts\build-release.ps1 -InitKeystore
   Copy-Item .\app\android\key.properties.example .\app\android\key.properties
   # Fill storeFile, storePassword, keyAlias, and keyPassword in app\android\key.properties
   ```
3. **Build & Verify Signed Release APK:**
   ```powershell
   .\scripts\build-release.ps1 -Mode Production
   ```
   Outputs verified universal APKs at `app/build/app/outputs/flutter-apk/app-release.apk` and `ubtpay-production-<version>.apk`.
   - Use `-SplitPerAbi` for ABI-split APKs or `-AppBundle` for a Play Store `.aab`.
4. **Install on Device:**
   ```powershell
   .\scripts\install-phone.ps1 -ApkPath .\app\build\app\outputs\flutter-apk\app-release.apk
   ```
5. **App Updates:** Increment the version and build number in `app/pubspec.yaml` (e.g. `1.0.1+2`) and rebuild using the **same keystore** and **same `applicationId`** (`in.ubtpay.app`).

---

## Backend Adapter & Supabase Edge Functions

See [`backend/README.md`](backend/README.md) for local setup, API contracts (`/v1/auth/*`, `/v1/bills/fetch`, `/v1/payments/razorpay/*`), and instructions to deploy the compatible Edge Functions (`login-mobile`, `request-password-reset`, `send-email-otp`, `verify-email-otp`, `razorpay-checkout`, `razorpay-verify`) to Supabase.
