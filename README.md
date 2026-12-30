# دفتر الأستاذ | Daftar Al-Ustadh

تطبيق مفتوح المصدر مبني باستخدام Flutter وDart لإدارة الأفواج والتلاميذ والحضور والمدفوعات، مع تخزين محلي والعمل دون اتصال بالإنترنت.

An open-source Flutter application for managing groups, students, attendance, and payments, with local data storage and offline-first operation.

## المنصات | Platforms

- Android
- Windows desktop
- iOS project files are included; build and signing must be verified on macOS/Xcode.

## الميزات | Features

- إدارة الأفواج والتلاميذ وبيانات أولياء الأمور.
- تسجيل الحضور والمدفوعات الجزئية أو الكاملة.
- متابعة المتأخرات وملخصات المداخيل.
- تقارير وتصدير ونسخ احتياطي/استعادة محلية.
- واجهة عربية من اليمين إلى اليسار (RTL).
- قفل محلي برمز PIN ودعم المصادقة البيومترية بحسب الجهاز والمنصة.

## المتطلبات | Requirements

- Flutter SDK compatible with the Dart constraint in `pubspec.yaml`.
- Android: Android SDK and the toolchain required by Flutter.
- Windows: Windows 10/11, Flutter Windows desktop support, and Visual Studio 2022 with Desktop development with C++.
- iOS: macOS and Xcode.

## التشغيل والفحص | Setup and checks

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

Build Windows:

```powershell
flutter config --enable-windows-desktop
flutter build windows --release
```

Build Android APK:

```bash
flutter build apk --release
```

See `WINDOWS_BUILD.md` and `IOS_BUILD.md` for platform-specific notes. Release signing credentials must be created and stored locally; never commit keystores, passwords, certificates, or provisioning profiles.

## البيانات والخصوصية | Data and privacy

The app is designed for local/offline use. Before using it with real student or parent information, review the privacy behavior, backup/export paths, and device security. Do not commit real personal data, production backups, or screenshots containing personal information.

## المساهمة | Contributing

Contributions are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md), open an issue before large changes, and include relevant test results.

## الترخيص | License

The project is distributed under the MIT License. See [LICENSE](LICENSE). Third-party packages and bundled assets remain subject to their respective licenses; see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and verify all asset permissions before redistribution.

## الحالة | Project status

This repository is being prepared for its first public open-source release. Build, test, accessibility, security, and platform compatibility claims should be considered unverified until the corresponding CI checks pass.
