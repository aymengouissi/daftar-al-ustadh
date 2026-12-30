import 'dart:io';

import 'package:daftar_al_ustadh/data/app_repository.dart';
import 'package:daftar_al_ustadh/data/database_helper.dart';
import 'package:daftar_al_ustadh/models/models.dart';
import 'package:daftar_al_ustadh/services/security_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('daftar_test_');
  });

  tearDown(() async {
    await DatabaseHelper.instance.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  test('non-destructive migration from v1 to v2 preserves all data', () async {
    final dbPath = '${tempDir.path}/legacy_v1.db';

    // Create a genuine v1 schema database with legacy data
    final v1Db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE groups (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            subject TEXT NOT NULL,
            level TEXT NOT NULL,
            schedule_text TEXT NOT NULL,
            default_payment_mode TEXT NOT NULL CHECK(default_payment_mode IN ('monthly', 'per_session')),
            default_price INTEGER NOT NULL,
            is_archived INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE students (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            full_name TEXT NOT NULL,
            parent_name TEXT NOT NULL,
            parent_phone TEXT NOT NULL,
            student_phone TEXT,
            notes TEXT NOT NULL DEFAULT ''
          )
        ''');
        await db.execute('''
          CREATE TABLE enrollments (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            student_id INTEGER NOT NULL,
            group_id INTEGER NOT NULL,
            custom_payment_mode TEXT CHECK(custom_payment_mode IN ('monthly', 'per_session')),
            custom_price INTEGER,
            is_exempt INTEGER NOT NULL DEFAULT 0,
            UNIQUE(student_id, group_id)
          )
        ''');
        await db.execute('''
          CREATE TABLE sessions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            group_id INTEGER NOT NULL,
            session_date TEXT NOT NULL,
            session_time TEXT NOT NULL,
            note TEXT NOT NULL DEFAULT ''
          )
        ''');
        await db.execute('''
          CREATE TABLE attendance (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            session_id INTEGER NOT NULL,
            student_id INTEGER NOT NULL,
            status TEXT NOT NULL CHECK(status IN ('present', 'absent', 'excused')),
            UNIQUE(session_id, student_id)
          )
        ''');
        await db.execute('''
          CREATE TABLE payments (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            enrollment_id INTEGER NOT NULL,
            amount INTEGER NOT NULL,
            payment_type TEXT NOT NULL CHECK(payment_type IN ('monthly', 'per_session')),
            month_key TEXT,
            session_id INTEGER,
            paid_at TEXT NOT NULL,
            note TEXT NOT NULL DEFAULT ''
          )
        ''');
        await db.execute('''
          CREATE TABLE message_templates (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            template_key TEXT NOT NULL UNIQUE,
            title TEXT NOT NULL,
            body TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE app_settings (
            setting_key TEXT PRIMARY KEY,
            setting_value TEXT NOT NULL
          )
        ''');

        await db.insert('groups', {
          'name': 'فوج قديم',
          'subject': 'رياضيات',
          'level': '3 ثانوي',
          'schedule_text': 'الأحد 17:00',
          'default_payment_mode': 'monthly',
          'default_price': 3000,
          'is_archived': 0,
        });
        await db.insert('students', {
          'full_name': 'أحمد القديم',
          'parent_name': 'سعيد',
          'parent_phone': '0550112233',
          'notes': 'بيانات أصلية',
        });
        await db.insert('enrollments', {
          'student_id': 1,
          'group_id': 1,
          'is_exempt': 0,
        });
        await db.insert('payments', {
          'enrollment_id': 1,
          'amount': 2000,
          'payment_type': 'monthly',
          'month_key': '2026-12',
          'paid_at': '2026-12-01T10:00:00.000',
          'note': 'دفعة جزئية قديمة',
        });
      },
    );
    await v1Db.close();

    // Open with v2 DatabaseHelper -> triggers safe migration
    await DatabaseHelper.instance.openForTesting(dbPath);
    final repo = AppRepository.instance;

    final groups = await repo.getActiveGroups();
    expect(groups.length, 1);
    expect(groups.first.name, 'فوج قديم');

    final students = await repo.getAllStudents(includeArchived: true);
    expect(students.length, 1);
    expect(students.first.fullName, 'أحمد القديم');
    expect(students.first.isArchived, isFalse);

    final profile = await repo.getStudentProfile(students.first.id!);
    expect(profile.totalPaid, 2000);

    // Verify all 6 templates were seeded without overwriting
    final templates = await repo.getMessageTemplates();
    expect(templates.length, 6);

    // Verify expenses & net profit calculation (actual collected - expenses)
    await repo.saveExpense(const ExpenseModel(
      title: 'طباعة',
      amount: 500,
      expenseDate: '2026-12-10',
      category: ExpenseCategory.printing,
    ));
    final summary = await repo.getIncomeSummary('2026-12');
    expect(summary.totalCollected, 2000);
    expect(summary.totalExpected, 3000);
    expect(summary.totalExpenses, 500);
    expect(summary.netProfit, 1500); // NOT 2500! Debts excluded.
    expect(summary.totalRemaining, 1000);

    // Verify late status works via attendance_meta sidecar
    final rows = await repo.loadAttendanceRows(groups.first, '2026-12-15');
    expect(rows.length, 1);
    rows.first.status = AttendanceStatus.late;
    await repo.saveAttendanceAndSessionPayments(
      group: groups.first,
      dateIso: '2026-12-15',
      timeText: '17:00',
      rows: rows,
    );
    final reloaded = await repo.loadAttendanceRows(groups.first, '2026-12-15');
    expect(reloaded.first.status, AttendanceStatus.late);

    // Verify archiving preserves history
    await repo.archiveStudent(students.first.id!, archived: true);
    final activeAfterArchive = await repo.getAllStudents(includeArchived: false);
    expect(activeAfterArchive, isEmpty);
    final archivedProfile = await repo.getStudentProfile(students.first.id!);
    expect(archivedProfile.totalPaid, 2000);

    // Verify backup v2 export & restore round-trip
    final json = await repo.exportBackupJson();
    final preview = repo.parseBackupPreview(json);
    expect(preview.schemaVersion, DatabaseHelper.currentDbVersion);
    expect(preview.groupsCount, 1);
    expect(preview.studentsCount, 1);
    expect(preview.paymentsCount, 1);
    expect(preview.expensesCount, 1);
    await repo.restoreBackupJson(preview);
    final afterRestore = await repo.getAppCounts();
    expect(afterRestore['groups'], 1);
    expect(afterRestore['expenses'], 1);
  });

  test('SecurityService hashes and verifies PIN with salt', () {
    final salt = SecurityService.generateSalt();
    final hash = SecurityService.hashPin('4829', salt);
    expect(hash, isNot('4829'));
    expect(SecurityService.verifyPin('4829', salt, hash), isTrue);
    expect(SecurityService.verifyPin('1111', salt, hash), isFalse);
    expect(SecurityService.isValidPinFormat('4829'), isTrue);
    expect(SecurityService.isValidPinFormat('12'), isFalse);
    expect(SecurityService.isValidPinFormat('abcd'), isFalse);
  });
}
