# UBT Pay — Flutter Android App (`ubtpay-flutter-apps`)

এই প্রজেক্টে `D:\ubtpay` ওয়েব অ্যাপের সম্পূর্ণ ফিচারগুলোর Native Flutter Android অ্যাপ, আলাদা Node/TypeScript HTTPS ব্যাকএন্ড অ্যাডাপ্টার (`backend/`), এবং Windows PowerShell সেটআপ ও রিলিজ স্ক্রিপ্ট (`scripts/`) রয়েছে।

> **গুরুত্বপূর্ণ**: Demo মোডে (`APP_ENV=demo`) বিল ও পেমেন্ট ডেটা সিমুলেটেড (কোনো আসল টাকা কাটে না বা প্রোডাকশন ডাটাবেসে লেখা হয় না)। আসল বিল পেমেন্ট চালু করতে `backend/.env` ও BBPS এগ্রিগেটর কনফিগার করতে হবে।

---

## ১. ফোল্ডার কাঠামো
- `app/` — Flutter Android প্রজেক্ট (Material 3, Riverpod, GoRouter, Supabase, Razorpay)
- `backend/` — আলাদা ভার্সনড REST API অ্যাডাপ্টার (`/v1/*`) এবং `send-email-otp` / `verify-email-otp` Supabase Edge Functions
- `config/` — পাবলিক কনফিগারেশন উদাহরণ (`demo.json`, `sandbox.example.json`, `production.example.json`)
- `scripts/` — Windows সেটআপ, টেস্ট, ফোন রান, রিলিজ সাইনিং ও ইনস্টল স্ক্রিপ্ট
- `docs/` — `PARITY.md` (রুট-বাই-রুট প্যারিটি ম্যাট্রিক্স) ও `SECURITY_REMEDIATION.md`
- `WINDOWS_SETUP.md` — Android Studio ছাড়া Windows সেটআপ নির্দেশিকা

---

## ২. একদম নতুন PowerShell টার্মিনাল থেকে কপি-পেস্ট কমান্ড

### ক. প্রথমবার Windows সেটআপ
```powershell
cd d:\ubtpay-flutter-apps
.\scripts\setup.ps1 -PersistUserEnv
```

### খ. অফলাইন Demo UI যাচাই, টেস্ট ও Demo Debug APK তৈরি
```powershell
cd d:\ubtpay-flutter-apps
.\scripts\check.ps1
```

### গ. আসল Android ফোনে USB Debugging দিয়ে চালানো
```powershell
cd d:\ubtpay-flutter-apps
adb devices -l
.\scripts\run-phone.ps1 -Mode demo
```
Device Integration Test চালাতে:
```powershell
.\scripts\run-phone.ps1 -Mode demo -IntegrationTest
```

### ঘ. Release Keystore তৈরি (প্রথমবার, প্রজেক্টের বাইরে সেভ হবে)
```powershell
cd d:\ubtpay-flutter-apps
.\scripts\build-release.ps1 -InitKeystore
Copy-Item .\app\android\key.properties.example .\app\android\key.properties
# এখন .\app\android\key.properties এ keystore ফাইল ও পাসওয়ার্ড বসান
```

### ঙ. Signed Release APK তৈরি ও ফোনে ইনস্টল
```powershell
cd d:\ubtpay-flutter-apps
.\scripts\build-release.ps1 -Mode Demo
.\scripts\install-phone.ps1 -ApkPath ".\app\build\app\outputs\flutter-apk\ubtpay-demo-1.0.0-1.apk"
```
Sandbox বা Production-এর জন্য:
```powershell
# config\sandbox.example.json কপি করে config\sandbox.json বানান এবং আসল পাবলিক key দিন
.\scripts\build-release.ps1 -Mode Sandbox
.\scripts\build-release.ps1 -Mode Production
```

### চ. ভবিষ্যতে নতুন আপডেট (Update) দেওয়ার নিয়ম
1. `app/pubspec.yaml` এ `version: 1.0.1+2` (অর্থাৎ `+` এর পরের `versionCode` অবশ্যই বাড়ান)।
2. আগের **একই keystore** ও **একই `applicationId`** ব্যবহার করে `.\scripts\build-release.ps1 -Mode Production` চালান।
3. `.\scripts\install-phone.ps1 -ApkPath "<নতুন-APK-পাথ>"` চালান (এতে ডেটা না হারিয়েই আপডেট ইনস্টল হবে)।
