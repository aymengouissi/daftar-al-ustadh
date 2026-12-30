import 'dart:io';

import 'package:daftar_al_ustadh/data/app_repository.dart';
import 'package:daftar_al_ustadh/data/database_helper.dart';
import 'package:daftar_al_ustadh/services/biometric_service.dart';
import 'package:daftar_al_ustadh/services/contact_launcher.dart';
import 'package:daftar_al_ustadh/utils/formatters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  final repo = AppRepository.instance;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('daftar_s2_');
    await DatabaseHelper.instance.openForTesting('${tempDir.path}/s2.db');
  });

  tearDown(() async {
    BiometricService.availableOverride = null;
    await DatabaseHelper.instance.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('amounts use narrow no-break space and DZD only', () {
    expect(AppFormatters.formatDzd(1000), '1\u202F000\u00A0د.ج');
  });

  test('SMS and WhatsApp links never contain +', () {
    const text = 'السلام عليكم ولي التلميذ';
    for (final uri in [
      AppFormatters.buildSmsUri('0550000001', text)!,
      AppFormatters.buildWhatsAppUri('0550000001', text)!,
    ]) {
      expect(uri.toString(), isNot(contains('+')));
      expect(uri.toString(), contains('%20'));
    }
  });

  test('demo data is symbolic, blocked from sending, and fully removable',
      () async {
    expect(await repo.loadDemoData(), isTrue);
    final students = await repo.getAllStudents();
    expect(students, isNotEmpty);
    for (final s in students) {
      expect(s.fullName, startsWith('تلميذ '));
      expect(s.parentName, startsWith('ولي التلميذ '));
      expect(s.parentPhone, startsWith(demoPhonePrefix));
      final uri = AppFormatters.buildSmsUri(s.parentPhone, 'x')!;
      expect(isBlockedDemoUri(uri, demoMode: true), isTrue);
    }
    expect(await repo.loadDemoData(), isFalse);

    await repo.exitDemoMode();
    final db = await DatabaseHelper.instance.database;
    for (final t in [
      'groups',
      'students',
      'enrollments',
      'sessions',
      'attendance',
      'payments',
      'expenses',
      'audit_logs',
    ]) {
      expect(await db.query(t), isEmpty, reason: t);
    }
    expect(await db.query('message_templates'), isNotEmpty);
    expect(await repo.isDemoModeActive(), isFalse);
    expect(await repo.getSetting('teacher_name'), '');
  });

  test('device without biometrics reports unavailable', () async {
    BiometricService.availableOverride = () async => false;
    expect(await BiometricService.isAvailable(), isFalse);
  });
}
