import 'package:daftar_al_ustadh/utils/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formats Algerian dinar amounts with space separators', () {
    expect(AppFormatters.formatDzd(0), '0\u00A0د.ج');
    expect(AppFormatters.formatDzd(500), '500\u00A0د.ج');
    expect(AppFormatters.formatDzd(3000), '3\u202F000\u00A0د.ج');
    expect(AppFormatters.formatDzd(125000), '125\u202F000\u00A0د.ج');
  });

  test('normalizes and converts Algerian phone numbers', () {
    expect(AppFormatters.normalizeAlgerianPhone('0550 41 28 19'), '0550412819');
    expect(AppFormatters.normalizeAlgerianPhone('+213661223344'), '0661223344');
    expect(AppFormatters.normalizeAlgerianPhone('00213770112233'), '0770112233');
    expect(AppFormatters.normalizeAlgerianPhone('021123456'), isNull);
    expect(AppFormatters.toWhatsAppDigits('0550 41 28 19'), '213550412819');
    expect(AppFormatters.formatPhoneDisplay('0550412819'), '0550\u202F41\u202F28\u202F19');
  });

  test('formats month keys in Arabic', () {
    expect(AppFormatters.formatMonthKey('2026-12'), 'ديسمبر 2026');
    expect(AppFormatters.formatMonthKey('2027-01'), 'جانفي 2027');
  });
}
