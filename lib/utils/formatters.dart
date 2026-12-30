/// Formatting and validation helpers tailored for Algeria (DZD, 05/06/07/+213)
/// with Arabic month names.
class AppFormatters {
  AppFormatters._();

  /// فاصل الآلاف: مسافة ضيقة غير منقسمة، حتى لا تنعكس الأرقام في العربية.
  static const String groupSeparator = '\u202F';
  static const String currencySeparator = '\u00A0';
  static const String currencySymbol = 'د.ج';

  static const List<String> arabicMonths = [
    'جانفي',
    'فيفري',
    'مارس',
    'أفريل',
    'ماي',
    'جوان',
    'جويلية',
    'أوت',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  static String get activeCurrencySymbol => currencySymbol;

  /// Formats an integer amount in the active currency (defaults to Algerian Dinars).
  /// Example: 3000 -> "3 000 د.ج"
  static String formatDzd(int amount) {
    final negative = amount < 0;
    final digits = amount.abs().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      final posFromEnd = digits.length - i;
      buffer.write(digits[i]);
      if (posFromEnd > 1 && posFromEnd % 3 == 1) {
        buffer.write(groupSeparator);
      }
    }
    final formatted = negative ? '-${buffer.toString()}' : buffer.toString();
    return '$formatted$currencySeparator$currencySymbol';
  }

  /// Normalizes an Algerian phone number to digits only (e.g. "0550412819").
  /// Returns null if invalid.
  static String? normalizeAlgerianPhone(String raw) {
    var cleaned = raw.replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (cleaned.startsWith('+213')) {
      cleaned = '0${cleaned.substring(4)}';
    } else if (cleaned.startsWith('00213')) {
      cleaned = '0${cleaned.substring(5)}';
    } else if (cleaned.startsWith('213') && cleaned.length == 12) {
      cleaned = '0${cleaned.substring(3)}';
    }
    if (!RegExp(r'^0[567]\d{8}$').hasMatch(cleaned)) {
      return null;
    }
    return cleaned;
  }

  /// Formats an Algerian phone number for display: "0550 41 28 19".
  static String formatPhoneDisplay(String raw) {
    final normalized = normalizeAlgerianPhone(raw);
    if (normalized == null) return raw;
    return [
      normalized.substring(0, 4),
      normalized.substring(4, 6),
      normalized.substring(6, 8),
      normalized.substring(8, 10),
    ].join(groupSeparator);
  }

  /// Converts an Algerian phone number to WhatsApp international digits: "213550412819".
  static String? toWhatsAppDigits(String raw) {
    final normalized = normalizeAlgerianPhone(raw);
    if (normalized == null) return null;
    return '213${normalized.substring(1)}';
  }

  /// Builds a WhatsApp deep link URI for a parent reminder message.
  static Uri? buildWhatsAppUri(String phone, String message) {
    final digits = toWhatsAppDigits(phone);
    if (digits == null) return null;
    return Uri.parse(
        'https://wa.me/$digits?text=${Uri.encodeComponent(message)}');
  }

  /// Builds an offline SMS URI for a parent reminder message.
  static Uri? buildSmsUri(String phone, String message) {
    final normalized = normalizeAlgerianPhone(phone);
    if (normalized == null) return null;
    return Uri.parse('sms:$normalized?body=${Uri.encodeComponent(message)}');
  }

  /// Formats a "YYYY-MM" string as an Algerian Arabic or French month name.
  static String formatMonthKey(String yearMonth) {
    final parts = yearMonth.split('-');
    if (parts.length != 2) return yearMonth;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    if (year == null || month == null || month < 1 || month > 12) return yearMonth;
    return '${arabicMonths[month - 1]} $year';
  }

  /// Returns current month key in "YYYY-MM" format.
  static String currentMonthKey([DateTime? date]) {
    final d = date ?? DateTime.now();
    final m = d.month.toString().padLeft(2, '0');
    return '${d.year}-$m';
  }

  /// Returns date in "YYYY-MM-DD" format.
  static String toIsoDate([DateTime? date]) {
    final d = date ?? DateTime.now();
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }
}
