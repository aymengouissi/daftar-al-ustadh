# بناء نسخة الآيفون (iOS) — دفتر الأستاذ

## الطريقة 1 (بدون جهاز Mac): GitHub Actions
يحتوي المشروع الآن على ملف جاهز: `.github/workflows/build_ios.yml`.

1. ارفع محتويات مجلد `daftar_al_ustadh` إلى مستودع جديد على **GitHub** (تأكد من رفع مجلد `.github/` المخفي أيضاً).
2. افتح المستودع على GitHub ← تبويب **Actions**.
3. اختر **Build iOS Unsigned IPA** ثم اضغط **Run workflow**.
4. بعد انتهاء البناء (~5–10 دقائق)، ادخل إلى نتيجة التشغيل ونزّل **`daftar_al_ustadh_unsigned_ipa`** من قسم **Artifacts**.
5. فك الضغط لتحصل على **`daftar_al_ustadh_unsigned.ipa`**، ثم وقّعه بشهادتك على الآيفون وثبّته.

> **تنبيه أمني:** لا ترفع ملف شهادتك (`.p12` أو `.mobileprovision`) أو كلمة مرورها إلى GitHub أبداً.

## الطريقة 2: عبر جهاز Mac وXcode
```bash
flutter pub get
cd ios && pod install && cd ..
open ios/Runner.xcworkspace
```
في **Xcode**:
- اختر **Runner** ← **Signing & Capabilities** ← **Automatically manage signing**.
- اربط الآيفون واضغط **Run (▶)**.

## للنشر على App Store لاحقاً:
- يلزم حساب **Apple Developer Program** (\$99 سنوياً).
- تجهيز أيقونة التطبيق (`1024×1024`) ولقطات شاشة من الآيفون وسياسة خصوصية.
- نفس المشروع ونفس بيئة **GitHub Actions** أو **Codemagic** تدعم رفع النسخة الموقّعة إلى **TestFlight / App Store Connect**.
