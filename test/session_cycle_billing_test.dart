import 'dart:io';

import 'package:daftar_al_ustadh/data/app_repository.dart';
import 'package:daftar_al_ustadh/data/database_helper.dart';
import 'package:daftar_al_ustadh/models/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('daftar_cycle_test_');
    await DatabaseHelper.instance.openForTesting('${tempDir.path}/cycle.db');
  });

  tearDown(() async {
    await DatabaseHelper.instance.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  test('session-cycle group triggers next payment after N sessions', () async {
    final repo = AppRepository.instance;

    final groupId = await repo.saveGroup(
      const GroupModel(
        name: 'رياضيات — 8 حصص',
        subject: 'رياضيات',
        level: '3 ثانوي',
        scheduleText: 'الأحد والثلاثاء',
        defaultPaymentMode: PaymentMode.monthly,
        defaultPrice: 2000,
        sessionsPerCycle: 8,
      ),
    );
    final groups = await repo.getActiveGroups();
    final group = groups.firstWhere((g) => g.id == groupId);
    expect(group.sessionsPerCycle, 8);
    expect(group.isSessionCycleBilling, isTrue);

    await repo.addOrUpdateStudentInGroup(
      groupId: groupId,
      fullName: 'أحمد بن علي',
      parentName: 'محمد',
      parentPhone: '0550112233',
      enrolledOn: '2026-12-01',
    );

    var students = await repo.getStudentsForGroup(group, monthKey: '2026-12');
    expect(students.length, 1);
    var sv = students.first;
    expect(sv.isSessionCycle, isTrue);
    expect(sv.dueCycles, 1);
    expect(sv.dueThisMonth, 2000);
    expect(sv.paidThisMonth, 0);
    expect(sv.remainingAmount, 2000);

    // Pay cycle 1 (2000 DA).
    await repo.recordMonthlyPaymentAllocated(
      enrollmentId: sv.enrollment.id!,
      amount: 2000,
      monthlyPrice: 2000,
      startMonthKey: '2026-12',
    );

    // Add 7 completed sessions + 1 cancelled session in December (still cycle 1).
    for (int i = 1; i <= 7; i++) {
      await repo.saveSession(
        SessionModel(
          groupId: groupId,
          sessionDate: '2026-12-${(i * 2).toString().padLeft(2, '0')}',
          sessionTime: '17:00',
          status: SessionStatus.completed,
        ),
      );
    }
    await repo.saveSession(
      SessionModel(
        groupId: groupId,
        sessionDate: '2026-12-20',
        sessionTime: '17:00',
        status: SessionStatus.cancelled,
      ),
    );

    students = await repo.getStudentsForGroup(group, monthKey: '2026-12');
    sv = students.first;
    expect(sv.totalCycleSessions, 7);
    expect(sv.cycleCompletedSessions, 7);
    expect(sv.dueCycles, 1);
    expect(sv.remainingAmount, 0);
    expect(sv.isOverdue, isFalse);

    // Complete 8th session -> cycle 2 becomes due immediately!
    await repo.saveSession(
      SessionModel(
        groupId: groupId,
        sessionDate: '2026-12-22',
        sessionTime: '17:00',
        status: SessionStatus.completed,
      ),
    );

    students = await repo.getStudentsForGroup(group, monthKey: '2026-12');
    sv = students.first;
    expect(sv.totalCycleSessions, 8);
    expect(sv.cycleCompletedSessions, 0);
    expect(sv.dueCycles, 2);
    expect(sv.dueThisMonth, 4000);
    expect(sv.remainingAmount, 2000);
    expect(sv.isOverdue, isTrue);

    final overdue = await repo.getOverdueItems(monthKey: '2026-12');
    expect(overdue.length, 1);
    expect(overdue.first.remainingAmount, 2000);

    // Pay cycle 2, then teach 8 sessions in first 15 days of January -> cycle 3 due!
    await repo.recordMonthlyPaymentAllocated(
      enrollmentId: sv.enrollment.id!,
      amount: 2000,
      monthlyPrice: 2000,
      startMonthKey: '2026-12',
    );
    for (int i = 1; i <= 8; i++) {
      await repo.saveSession(
        SessionModel(
          groupId: groupId,
          sessionDate: '2027-01-${i.toString().padLeft(2, '0')}',
          sessionTime: '17:00',
          status: SessionStatus.completed,
        ),
      );
    }

    students = await repo.getStudentsForGroup(group, monthKey: '2027-01');
    sv = students.first;
    expect(sv.totalCycleSessions, 16);
    expect(sv.dueCycles, 3);
    expect(sv.dueThisMonth, 6000);
    expect(sv.paidThisMonth, 4000);
    expect(sv.remainingAmount, 2000);
    expect(sv.isOverdue, isTrue);
  });

  test('calendar-month group keeps sessionsPerCycle null and works unchanged',
      () async {
    final repo = AppRepository.instance;
    final groupId = await repo.saveGroup(
      const GroupModel(
        name: 'فيزياء — شهري عادي',
        subject: 'فيزياء',
        level: '2 ثانوي',
        scheduleText: 'الاثنين',
        defaultPaymentMode: PaymentMode.monthly,
        defaultPrice: 2500,
      ),
    );
    final groups = await repo.getActiveGroups();
    final group = groups.firstWhere((g) => g.id == groupId);
    expect(group.sessionsPerCycle, isNull);
    expect(group.isSessionCycleBilling, isFalse);

    await repo.addOrUpdateStudentInGroup(
      groupId: groupId,
      fullName: 'سارة',
      parentName: 'كريم',
      parentPhone: '0660112233',
      enrolledOn: '2026-12-01',
    );

    final students = await repo.getStudentsForGroup(group, monthKey: '2026-12');
    expect(students.first.isSessionCycle, isFalse);
    expect(students.first.dueThisMonth, 2500);
  });
}
