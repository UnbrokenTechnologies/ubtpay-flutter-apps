# Windows Setup Guide (Android Studio ছাড়াই) — UBT Pay Flutter

Android Studio, emulator বা Docker ছাড়াই কেবল PowerShell, Flutter SDK, JDK এবং Android Command-line Tools দিয়ে UBT Pay Android অ্যাপ তৈরি ও টেস্ট করার সহজ বাংলা গাইড।

## ১. যা যা লাগবে
1. **Flutter SDK (Stable)**: `C:\src\flutter` এ extract করা থাকতে হবে এবং `C:\src\flutter\bin` আপনার `PATH`-এ থাকতে হবে।
2. **JDK (17 বা 21/22)**: `JAVA_HOME` সেট থাকতে হবে (যেমন `C:\Program Files\Java\jdk-22`)।
3. **Android SDK Command-line Tools**: Android Studio ছাড়াই শুধু `cmdline-tools` জিপ নামিয়ে রাখুন যাতে `sdkmanager.bat` এই পাথে থাকে:
   `C:\Android\Sdk\cmdline-tools\latest\bin\sdkmanager.bat`

## ২. অটোমেটিক সেটআপ স্ক্রিপ্ট চালান
PowerShell খুলে `d:\ubtpay-flutter-apps` ফোল্ডারে যান এবং চালান:

```powershell
cd d:\ubtpay-flutter-apps
.\scripts\setup.ps1 -PersistUserEnv
```

এটি আপনার মেশিনে ইনস্টল থাকা `flutter`, `java`, `adb` এবং `sdkmanager.bat` খুঁজে বের করবে, `JAVA_HOME` ও `ANDROID_HOME` কনফিগার করবে, প্রয়োজনীয় Android SDK প্ল্যাটফর্ম ও build-tools ইনস্টল করবে এবং `flutter doctor -v` দেখাবে।

> **হাতে-কলমে অনুমোদন (Manual Action)**: প্রথমবার লাইসেন্স চাইলে প্রতিটি প্রশ্নে `y` লিখে Enter চাপুন (`flutter doctor --android-licenses`)।  
> **নোট**: `Visual Studio - develop Windows apps` লাল/ক্রস চিহ্ন দেখালে ভয় পাবেন না — এটি কেবল Windows ডেস্কটপ অ্যাপের জন্য; Android APK তৈরি করতে এটি লাগে না।

## ৩. ফোনে USB Debugging চালু করে টেস্ট করা
1. ফোনের **Settings → About phone** থেকে **Build number**-এ ৭ বার ট্যাপ করে **Developer options** চালু করুন।
2. **Developer options → USB debugging** অন করুন।
3. ডেটা সাপোর্ট করে এমন USB কেব্‌ল দিয়ে পিসিতে লাগান (শুধু চার্জিং কেব্‌ল নয়)।
4. ফোনে **"Allow USB debugging?" (RSA fingerprint)** পপ-আপ এলে **Allow** চাপুন।
5. টার্মিনালে চেক করুন:
   ```powershell
   adb devices -l
   .\scripts\run-phone.ps1 -Mode demo
   ```
   - যদি `unauthorized` দেখায়: ফোনের স্ক্রিন আনলক করে RSA পপ-আপ Allow করুন অথবা USB কেব্‌ল খুলে আবার লাগান।
   - যদি ডিভাইস একদমই না দেখায়: ফোনের নির্মাতার Windows USB Driver (বা Google USB Driver) ইনস্টল করুন এবং USB মোড `File Transfer (MTP)`-এ রাখুন।

## ৪. Demo যাচাই ও Release APK তৈরি
- কোড ফরম্যাট, বিশ্লেষণ, টেস্ট এবং Demo Debug APK বানাতে:
  ```powershell
  .\scripts\check.ps1
  ```
- প্রথমবার Release Keystore বানাতে (প্রজেক্টের বাইরে নিরাপদ জায়গায় সেভ হবে):
  ```powershell
  .\scripts\build-release.ps1 -InitKeystore
  ```
  *(Keystore ফাইল ও পাসওয়ার্ড অবশ্যই নিরাপদ ব্যাকআপে রাখুন — এটি হারালে ভবিষ্যতে অ্যাপ আপডেট দেওয়া যাবে না।)*
- স্বাক্ষরিত (Signed) APK বানাতে ও ফোনে ইনস্টল করতে:
  ```powershell
  .\scripts\build-release.ps1 -Mode Demo
  .\scripts\install-phone.ps1 -ApkPath ".\app\build\app\outputs\flutter-apk\ubtpay-demo-1.0.0-1.apk"
  ```
