import 'dart:async';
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
  final repo = AppRepository.instance;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('daftar_s1_');
    await DatabaseHelper.instance.openForTesting('${tempDir.path}/s1.db');
    await AppStateController.instance.resetPinLockout();
  });

  tearDown(() async {
    await DatabaseHelper.instance.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('PIN verification runs off the main isolate', () async {
    final salt = SecurityService.generateSalt();
    final hash = SecurityService.hashPin('2580', salt);
    var ticks = 0;
    final timer =
        Timer.periodic(const Duration(milliseconds: 5), (_) => ticks++);
    final result =
        await SecurityService.verifyPinDetailedAsync('2580', salt, hash);
    timer.cancel();
    expect(result.isValid, isTrue);
    expect(ticks, greaterThan(0));
  });

  test('wrong recovery codes trigger the escalating lockout', () async {
    final salt = SecurityService.generateSalt();
    await repo.setSetting('pin_recovery_salt', salt);
    await repo.setSetting('pin_recovery_hash',
        SecurityService.hashRecoveryCode('ABCD-EFGH-JKLM', salt));
    final state = AppStateController.instance;

    for (var i = 0; i < 4; i++) {
      expect(await state.attemptRecoveryCode('WRONG'), RecoveryResult.wrong);
    }
    expect(await state.attemptRecoveryCode('WRONG'), RecoveryResult.lockedOut);
    // حتى الرمز الصحيح يُرفض أثناء المنع.
    expect(await state.attemptRecoveryCode('ABCD-EFGH-JKLM'),
        RecoveryResult.lockedOut);
  });

  test('each group is billed from its own enrollment date', () async {
    Future<int> group(String name) => repo.saveGroup(GroupModel(
          name: name,
          subject: 'رياضيات',
          level: '3 ثانوي',
          scheduleText: 'الأحد',
          defaultPaymentMode: PaymentMode.monthly,
          defaultPrice: 3000,
        ));
    final a = await group('أ');
    final b = await group('ب');
    await repo.addOrUpdateStudentInGroup(
      groupId: a,
      fullName: 'تلميذ 1',
      parentName: 'ولي 1',
      parentPhone: '0550000001',
      enrollmentDate: '2026-09-01',
    );
    final student = (await repo.getAllStudents()).single;
    await repo.addOrUpdateStudentInGroup(
      groupId: b,
      existingStudent: student,
      fullName: student.fullName,
      parentName: student.parentName,
      parentPhone: student.parentPhone,
      enrolledOn: '2027-03-01',
    );

    final items = await repo.getOverdueItems(
      monthKey: '2027-03',
      asOfDate: DateTime(2027, 3, 20),
    );
    List<String> months(int id) =>
        items.where((i) => i.group.id == id).map((i) => i.monthKey).toList();
    expect(months(a).first, '2026-09');
    expect(months(a).length, 7);
    expect(months(b), ['2027-03']);
  });

  test('migration v2 to v3 copies the student date to enrollments', () async {
    final path = '${tempDir.path}/v2.db';
    final old = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, _) async {
          await db.execute(
              'CREATE TABLE students (id INTEGER PRIMARY KEY, enrollment_date TEXT NOT NULL)');
          await db.execute(
              'CREATE TABLE enrollments (id INTEGER PRIMARY KEY, student_id INTEGER NOT NULL)');
          await db.insert(
              'students', {'id': 1, 'enrollment_date': '2026-09-15'});
          await db.insert('enrollments', {'id': 1, 'student_id': 1});
        },
      ),
    );
    await old.close();

    await DatabaseHelper.instance.openForTesting(path);
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query('enrollments');
    expect(rows.single['enrolled_on'], '2026-09-15');
  });
}
