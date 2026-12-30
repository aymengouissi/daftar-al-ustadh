import 'dart:convert';
import 'dart:io';

import 'package:daftar_al_ustadh/data/app_repository.dart';
import 'package:daftar_al_ustadh/data/database_helper.dart';
import 'package:daftar_al_ustadh/models/models.dart';
import 'package:daftar_al_ustadh/services/app_state.dart';
import 'package:daftar_al_ustadh/services/security_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('daftar_p1_');
    await DatabaseHelper.instance.openForTesting('${tempDir.path}/src.db');
  });

  tearDown(() async {
    await DatabaseHelper.instance.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  test('backup export and restore succeeds into fresh DB with FK enabled',
      () async {
    final repo = AppRepository.instance;
    final db = await DatabaseHelper.instance.database;

    // Seed data in every single table
    final gId = await repo.saveGroup(const GroupModel(
      name: 'فوج الاختبار',
      subject: 'رياضيات',
      level: '3 ثانوي',
      scheduleText: 'الأحد 17:00',
      defaultPaymentMode: PaymentMode.monthly,
      defaultPrice: 3000,
    ));
    await repo.addOrUpdateStudentInGroup(
      groupId: gId,
      fullName: 'تلميذ اختبار',
      parentName: 'ولي اختبار',
      parentPhone: '0550000001',
      enrollmentDate: '2026-12-01',
    );
    final group = (await repo.getActiveGroups()).first;
    final students = await repo.getStudentsForGroup(group, monthKey: '2026-12');
    final sv = students.first;

    final attRows = await repo.loadAttendanceRows(group, '2026-12-10');
    attRows.first.status = AttendanceStatus.late;
    await repo.saveAttendanceAndSessionPayments(
      group: group,
      dateIso: '2026-12-10',
      timeText: '17:00',
      rows: attRows,
    );
    // Save again to create an audit_log entry
    await repo.saveAttendanceAndSessionPayments(
      group: group,
      dateIso: '2026-12-10',
      timeText: '17:00',
      rows: attRows,
    );

    await repo.recordPayment(
      enrollmentId: sv.enrollment.id!,
      amount: 1500,
      paymentType: PaymentMode.monthly,
      monthKey: '2026-12',
      note: 'دفعة اختبار',
    );
    await repo.saveExpense(const ExpenseModel(
      title: 'مصاريف طباعة',
      amount: 400,
      expenseDate: '2026-12-12',
      category: ExpenseCategory.printing,
    ));

    // Also set security settings locally on source DB
    await repo.setSetting('pin_salt', 'src_salt');
    await repo.setSetting('pin_hash', 'src_hash');
    await repo.setSetting('pin_recovery_salt', 'src_rec_salt');
    await repo.setSetting('pin_recovery_hash', 'src_rec_hash');
    await repo.setSetting('teacher_name', 'أستاذ الاختبار');

    final tables = [
      'groups',
      'students',
      'enrollments',
      'sessions',
      'attendance',
      'attendance_meta',
      'payments',
      'expenses',
      'audit_logs',
      'message_templates',
    ];
    final srcCounts = <String, int>{};
    for (final t in tables) {
      final res = await db.rawQuery('SELECT COUNT(*) AS c FROM $t');
      srcCounts[t] = (res.first['c'] as int?) ?? 0;
      expect(srcCounts[t]!, greaterThan(0), reason: 'table $t should have rows');
    }

    final exported = await repo.exportBackupJson();
    final decoded = jsonDecode(exported) as Map<String, dynamic>;
    final exportedSettings = (decoded['app_settings'] as List)
        .map((e) => (e as Map<String, dynamic>)['setting_key'] as String)
        .toSet();
    for (final k in AppRepository.securitySettingKeys) {
      expect(exportedSettings.contains(k), isFalse,
          reason: 'backup must NOT include security setting $k');
    }

    // Restore into a brand new DB with PRAGMA foreign_keys = ON and its own PIN
    await DatabaseHelper.instance.openForTesting('${tempDir.path}/dst.db');
    final dstDb = await DatabaseHelper.instance.database;
    final fkCheck = await dstDb.rawQuery('PRAGMA foreign_keys');
    expect(fkCheck.first.values.first, 1);

    await repo.setSetting('pin_salt', 'local_dst_salt');
    await repo.setSetting('pin_hash', 'local_dst_hash');
    await repo.setSetting('pin_recovery_salt', 'local_dst_rec_salt');
    await repo.setSetting('pin_recovery_hash', 'local_dst_rec_hash');

    final preview = repo.parseBackupPreview(exported);
    await repo.restoreBackupJson(preview);

    for (final t in tables) {
      final res = await dstDb.rawQuery('SELECT COUNT(*) AS c FROM $t');
      final dstCount = (res.first['c'] as int?) ?? 0;
      expect(dstCount, srcCounts[t], reason: 'row count mismatch for $t');
    }

    expect(await repo.getSetting('teacher_name'), 'أستاذ الاختبار');
    // Local PIN on destination DB MUST NOT be overwritten
    expect(await repo.getSetting('pin_salt'), 'local_dst_salt');
    expect(await repo.getSetting('pin_hash'), 'local_dst_hash');
    expect(await repo.getSetting('pin_recovery_salt'), 'local_dst_rec_salt');
    expect(await repo.getSetting('pin_recovery_hash'), 'local_dst_rec_hash');

    final restoredStudents = await repo.getAllStudents();
    expect(restoredStudents.first.fullName, 'تلميذ اختبار');
  });

  test('overdue tracks previous months, grace day, exempt, custom price, partial, and multi-month allocation',
      () async {
    final repo = AppRepository.instance;
    final gId = await repo.saveGroup(const GroupModel(
      name: 'فوج المتأخرات',
      subject: 'فيزياء',
      level: '2 ثانوي',
      scheduleText: 'الثلاثاء 18:00',
      defaultPaymentMode: PaymentMode.monthly,
      defaultPrice: 3000,
    ));

    // 1. Enrolled in December, unpaid in Dec & Jan
    await repo.addOrUpdateStudentInGroup(
      groupId: gId,
      fullName: 'متأخر شهرين',
      parentName: 'ولي 1',
      parentPhone: '0550000001',
      enrollmentDate: '2026-12-01',
    );
    // 2. Enrolled mid-month in January (2027-01-15)
    await repo.addOrUpdateStudentInGroup(
      groupId: gId,
      fullName: 'مسجل منتصف الشهر',
      parentName: 'ولي 2',
      parentPhone: '0550000002',
      enrollmentDate: '2027-01-15',
    );
    // 3. Exempt student (enrolled in Dec)
    await repo.addOrUpdateStudentInGroup(
      groupId: gId,
      fullName: 'معفى',
      parentName: 'ولي 3',
      parentPhone: '0550000003',
      enrollmentDate: '2026-12-01',
      isExempt: true,
    );
    // 4. Custom price 2500 with partial payment 1000 in Dec
    await repo.addOrUpdateStudentInGroup(
      groupId: gId,
      fullName: 'سعر خاص جزئي',
      parentName: 'ولي 4',
      parentPhone: '0550000004',
      enrollmentDate: '2026-12-01',
      customPrice: 2500,
    );

    final group = (await repo.getActiveGroups()).first;
    final students = await repo.getStudentsForGroup(group, monthKey: '2026-12');
    final sTwoMonths =
        students.firstWhere((s) => s.student.fullName == 'متأخر شهرين');
    final sCustom =
        students.firstWhere((s) => s.student.fullName == 'سعر خاص جزئي');

    await repo.recordPayment(
      enrollmentId: sCustom.enrollment.id!,
      amount: 1000,
      paymentType: PaymentMode.monthly,
      monthKey: '2026-12',
    );

    // Before grace day (Jan 3, 2027 with graceDay = 5):
    // - December debts MUST still appear
    // - January current month must NOT appear yet
    // - Exempt must NEVER appear
    final jan3 = await repo.getOverdueItems(
      asOfDate: DateTime(2027, 1, 3),
      graceDay: 5,
    );
    expect(
      jan3.any((i) => i.studentView.student.fullName == 'معفى'),
      isFalse,
    );
    expect(
      jan3.any((i) => i.studentView.student.fullName == 'مسجل منتصف الشهر'),
      isFalse,
    );
    final decTwoMonths = jan3
        .where((i) => i.studentView.student.fullName == 'متأخر شهرين')
        .toList();
    expect(decTwoMonths.length, 1);
    expect(decTwoMonths.first.monthKey, '2026-12');
    expect(decTwoMonths.first.remainingAmount, 3000);

    final decCustom = jan3
        .where((i) => i.studentView.student.fullName == 'سعر خاص جزئي')
        .toList();
    expect(decCustom.length, 1);
    expect(decCustom.first.monthKey, '2026-12');
    expect(decCustom.first.isPartial, isTrue);
    expect(decCustom.first.remainingAmount, 1500);

    // On/after grace day (Jan 6, 2027 with graceDay = 5):
    // - 'متأخر شهرين' has 2 overdue items (Dec & Jan)
    // - Unique overdue students count is 3 (NOT 5!)
    final jan6 = await repo.getOverdueItems(
      asOfDate: DateTime(2027, 1, 6),
      graceDay: 5,
    );
    expect(
      jan6
          .where((i) => i.studentView.student.fullName == 'متأخر شهرين')
          .map((i) => i.monthKey)
          .toList(),
      ['2026-12', '2027-01'],
    );
    expect(jan6.length, 5);
    expect(AppRepository.countUniqueOverdueStudents(jan6), 3);

    // Pay 6000 covering 2 months (Dec & Jan) -> distributed oldest first!
    final allocations = await repo.recordMonthlyPaymentAllocated(
      enrollmentId: sTwoMonths.enrollment.id!,
      amount: 6000,
      monthlyPrice: 3000,
      startMonthKey: '2026-12',
      fallbackMonthKey: '2027-01',
    );
    expect(allocations, [
      {'month_key': '2026-12', 'amount': 3000},
      {'month_key': '2027-01', 'amount': 3000},
    ]);

    final afterPay = await repo.getOverdueItems(
      asOfDate: DateTime(2027, 1, 6),
      graceDay: 5,
    );
    expect(
      afterPay.any((i) => i.studentView.student.fullName == 'متأخر شهرين'),
      isFalse,
    );
    expect(AppRepository.countUniqueOverdueStudents(afterPay), 2);
  });

  test('PBKDF2 PIN hashing, legacy migration, recovery code, and persistent escalating lockout',
      () async {
    // 1. PBKDF2 hashing & verification
    final salt = SecurityService.generateSalt();
    final pbkdf2Hash = SecurityService.hashPin('2580', salt);
    expect(SecurityService.isPbkdf2Hash(pbkdf2Hash), isTrue);
    expect(pbkdf2Hash.contains('100000'), isTrue);

    final ok = SecurityService.verifyPinDetailed('2580', salt, pbkdf2Hash);
    expect(ok.isValid, isTrue);
    expect(ok.needsMigration, isFalse);

    final bad = SecurityService.verifyPinDetailed('0000', salt, pbkdf2Hash);
    expect(bad.isValid, isFalse);

    // 2. Legacy hash migrates cleanly on valid login
    final legacyHash = SecurityService.hashPinLegacy('4829', salt);
    expect(SecurityService.isPbkdf2Hash(legacyHash), isFalse);
    final legacyOk = SecurityService.verifyPinDetailed('4829', salt, legacyHash);
    expect(legacyOk.isValid, isTrue);
    expect(legacyOk.needsMigration, isTrue);

    // 3. Recovery code
    final recCode = SecurityService.generateRecoveryCode();
    final recSalt = SecurityService.generateSalt();
    final recHash = SecurityService.hashRecoveryCode(recCode, recSalt);
    expect(SecurityService.verifyRecoveryCode(recCode, recSalt, recHash), isTrue);
    expect(
      SecurityService.verifyRecoveryCode(
        recCode.toLowerCase().replaceAll('-', ' '),
        recSalt,
        recHash,
      ),
      isTrue,
    );
    expect(
      SecurityService.verifyRecoveryCode('XXXX-YYYY-ZZZZ', recSalt, recHash),
      isFalse,
    );

    // 4. Escalating lockout durations
    expect(SecurityService.lockoutDurationForAttempts(4), Duration.zero);
    expect(
      SecurityService.lockoutDurationForAttempts(5),
      const Duration(seconds: 30),
    );
    expect(
      SecurityService.lockoutDurationForAttempts(6),
      const Duration(minutes: 1),
    );
    expect(
      SecurityService.lockoutDurationForAttempts(7),
      const Duration(minutes: 5),
    );
    expect(
      SecurityService.lockoutDurationForAttempts(8),
      const Duration(minutes: 15),
    );

    // 5. Persistence across reload
    await AppRepository.instance.setSetting('pin_hash', pbkdf2Hash);
    await AppRepository.instance.setSetting('pin_salt', salt);
    await AppStateController.instance.loadFromDatabase();
    await AppStateController.instance.resetPinLockout();

    final t0 = DateTime(2027, 1, 10, 12, 0, 0);
    for (int i = 0; i < 4; i++) {
      final d = await AppStateController.instance.recordFailedPinAttempt(t0);
      expect(d, Duration.zero);
    }
    final d5 = await AppStateController.instance.recordFailedPinAttempt(t0);
    expect(d5, const Duration(seconds: 30));

    // Simulate app restart by reloading from SQLite
    await AppStateController.instance.loadFromDatabase();
    expect(AppStateController.instance.failedPinAttempts, 5);
    expect(AppStateController.instance.isPinLockedOut(t0), isTrue);
    expect(
      AppStateController.instance.remainingLockoutDuration(t0),
      const Duration(seconds: 30),
    );

    // Unlocking resets lockout
    await AppStateController.instance.resetPinLockout();
    expect(AppStateController.instance.failedPinAttempts, 0);
    expect(AppStateController.instance.isPinLockedOut(t0), isFalse);
  });
}
