# PROGRESS — دفتر الأستاذ (`daftar_al_ustadh`)

## الحالة الحالية: **100% مكتمل — جاهز للبناء والتثبيت!**

### جميع الشاشات الثمانية منفّذة ومطابقة للصور المرجعية (`docs/mockups/`):
- [x] `photo-1.png` ← الرئيسية ولوحة اليوم (`lib/screens/home_screen.dart`)
- [x] `photo-2.png` ← قائمة الأفواج (`lib/screens/groups_screen.dart`)
- [x] `photo-3.png` ← التلاميذ وهواتف الأولياء (`lib/screens/students_screen.dart`)
- [x] `photo-4.png` ← تسجيل الحضور والدفع بالحصة (`lib/screens/attendance_screen.dart`)
- [x] `photo-5.png` ← قائمة المتأخرين عن الدفع (`lib/screens/overdue_screen.dart`)
- [x] `photo-6.png` ← رسالة جاهزة للولي عبر واتساب أو SMS أو نسخ (`lib/screens/message_sheet.dart`)
- [x] `photo-7.png` ← ملخص المداخيل الشهرية + رسم بياني لآخر 6 أشهر (`lib/screens/income_screen.dart`)
- [x] `photo-8.png` ← النسخ الاحتياطي والاسترجاع JSON والإعدادات (`lib/screens/settings_screen.dart`)

### الملفات التقنية الأساسية:
- `lib/theme/app_theme.dart` — الهوية البصرية والألوان (Material 3 RTL)
- `lib/utils/formatters.dart` — تنسيق `د.ج` وأرقام الجزائر (`05`/`06`/`07`/`+213`) وروابط WhatsApp وSMS
- `lib/models/models.dart` — نماذج البيانات
- `lib/data/database_helper.dart` — قاعدة بيانات SQLite المحلية + قوالب الرسائل الافتراضية
- `lib/data/app_repository.dart` — كل عمليات CRUD + الحسابات + النسخ الاحتياطي/الاسترجاع + البيانات التجريبية الاختيارية
- `lib/screens/payment_sheet.dart` — نافذة تسجيل الدفع الكامل أو الجزئي
- `lib/main.dart` — شريط التنقل السفلي بـ 5 تبويبات مع عداد أحمر ديناميكي للمتأخرين
- `android/app/src/main/AndroidManifest.xml` — اسم التطبيق «دفتر الأستاذ» + `<queries>` لفتح WhatsApp وSMS والهاتف

### أوامر البناء والفحص:
```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```
ملف APK الناتج:
`build/app/outputs/flutter-apk/app-release.apk`
