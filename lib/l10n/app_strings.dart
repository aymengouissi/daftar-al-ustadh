/// Arabic-only UI string constants (offline, RTL).
class S {
  S._();

  // App identity
  static String get appTitle => 'دفتر الأستاذ';
  static String get offlineBadge => 'دون إنترنت';

  // Bottom navigation tabs
  static String get navHome => 'الرئيسية';
  static String get navGroups => 'الأفواج';
  static String get navAttendance => 'الحضور';
  static String get navOverdue => 'المتأخرون';
  static String get navIncome => 'المالية';

  // Common actions
  static String get save => 'حفظ';
  static String get cancel => 'إلغاء';
  static String get delete => 'حذف';
  static String get edit => 'تعديل';
  static String get archive => 'أرشفة';
  static String get restore => 'استعادة';
  static String get confirm => 'تأكيد';
  static String get search => 'بحث';
  static String get all => 'الكل';
  static String get close => 'إغلاق';
  static String get add => 'إضافة';
  static String get export => 'تصدير';
  static String get share => 'مشاركة';

  // Dashboard
  static String get quickActions => 'إجراءات سريعة';
  static String get addStudent => 'إضافة تلميذ';
  static String get createGroup => 'إنشاء فوج';
  static String get recordAttendance => 'تسجيل حضور';
  static String get recordPayment => 'تسجيل دفعة';
  static String get addSession => 'إضافة حصة';
  static String get viewReports => 'التقارير';
  static String get collectedThisMonth =>
      'المحصّل هذا الشهر';
  static String get debtsDue => 'الديون المستحقة';
  static String get expenses => 'المصاريف';
  static String get netProfit => 'صافي الربح';
  static String get todaySessions => 'حصص اليوم';
  static String get presentToday => 'حاضر اليوم';
  static String get absentToday => 'غائب اليوم';

  // Schedule & statuses
  static String get schedule => 'الجدول والحصص';
  static String get daily => 'يومي';
  static String get weekly => 'أسبوعي';
  static String get monthly => 'شهري';
  static String get statusScheduled => 'مجدولة';
  static String get statusCompleted => 'تمت';
  static String get statusPostponed => 'مؤجلة';
  static String get statusCancelled => 'ملغاة';

  // Attendance
  static String get present => 'حاضر';
  static String get absent => 'غائب';
  static String get excused => 'مبرّر';
  static String get late => 'متأخر';

  // Security
  static String get appLock => 'قفل التطبيق (PIN)';
  static String get enterPin => 'أدخل رمز الدخول';
  static String get wrongPin => 'رمز غير صحيح';
  static String get unlock => 'فتح التطبيق';

  // Reports
  static String get reportsTitle =>
      'التقارير والتصدير';
  static String get settingsTitle =>
      'الإعدادات والنسخ الاحتياطي';
}
