import 'dart:convert';

import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

import '../models/models.dart';
import '../utils/formatters.dart';
import 'database_helper.dart';

class GroupSummary {
  final GroupModel group;
  final int studentCount;
  final int paidCount;
  final int overdueCount;
  final int collectedAmount;
  final int expectedAmount;

  const GroupSummary({
    required this.group,
    required this.studentCount,
    required this.paidCount,
    required this.overdueCount,
    required this.collectedAmount,
    required this.expectedAmount,
  });

  double get progressRatio {
    if (expectedAmount <= 0) return studentCount == 0 ? 0 : 1;
    return (collectedAmount / expectedAmount).clamp(0.0, 1.0);
  }

  int get progressPercent => (progressRatio * 100).round();
}

class EnrolledStudentView {
  final EnrollmentModel enrollment;
  final StudentModel student;
  final PaymentMode effectiveMode;
  final int effectivePrice;
  final int paidThisMonth;
  final int dueThisMonth;
  final int unpaidSessionsCount;
  final int? cycleTargetSessions;
  final int? cycleCompletedSessions;
  final int? totalCycleSessions;
  final int? dueCycles;
  final int? paidCycles;

  const EnrolledStudentView({
    required this.enrollment,
    required this.student,
    required this.effectiveMode,
    required this.effectivePrice,
    required this.paidThisMonth,
    required this.dueThisMonth,
    this.unpaidSessionsCount = 0,
    this.cycleTargetSessions,
    this.cycleCompletedSessions,
    this.totalCycleSessions,
    this.dueCycles,
    this.paidCycles,
  });

  bool get isExempt => enrollment.isExempt;
  bool get isSessionCycle =>
      cycleTargetSessions != null && cycleTargetSessions! > 0;
  bool get hasCustomPrice =>
      enrollment.customPrice != null && !enrollment.isExempt;
  bool get isOverdue => !isExempt && dueThisMonth > paidThisMonth;
  bool get isPartial =>
      !isExempt && paidThisMonth > 0 && dueThisMonth > paidThisMonth;
  int get remainingAmount =>
      isExempt ? 0 : (dueThisMonth - paidThisMonth).clamp(0, 1 << 30);
}

class AttendanceRowView {
  final EnrolledStudentView studentView;
  AttendanceStatus status;
  bool paidForThisSession;
  final int priorUnpaidSessions;

  AttendanceRowView({
    required this.studentView,
    required this.status,
    required this.paidForThisSession,
    required this.priorUnpaidSessions,
  });
}

class OverdueItemView {
  final GroupModel group;
  final EnrolledStudentView studentView;
  final String monthKey;

  const OverdueItemView({
    required this.group,
    required this.studentView,
    required this.monthKey,
  });

  bool get isPartial => studentView.isPartial;
  bool get isMonthly => studentView.effectiveMode == PaymentMode.monthly;
  int get remainingAmount => studentView.remainingAmount;
}

class MonthlyBarPoint {
  final String monthKey;
  final String shortLabel;
  final int amount;
  final int expenses;

  const MonthlyBarPoint({
    required this.monthKey,
    required this.shortLabel,
    required this.amount,
    this.expenses = 0,
  });

  int get netProfit => amount - expenses;
}

class IncomeSummary {
  final String monthKey;
  final int totalCollected;
  final int totalExpected;
  final int monthlyCollected;
  final int perSessionCollected;
  final int totalExpenses;
  final List<GroupSummary> groupSummaries;
  final List<MonthlyBarPoint> lastSixMonths;

  const IncomeSummary({
    required this.monthKey,
    required this.totalCollected,
    required this.totalExpected,
    required this.monthlyCollected,
    required this.perSessionCollected,
    this.totalExpenses = 0,
    required this.groupSummaries,
    required this.lastSixMonths,
  });

  /// Net profit = actual collected income - actual expenses.
  /// Never includes unpaid debts as income.
  int get netProfit => totalCollected - totalExpenses;
  int get totalRemaining => (totalExpected - totalCollected).clamp(0, 1 << 30);
  double get collectionRatio => totalExpected <= 0
      ? 0
      : (totalCollected / totalExpected).clamp(0.0, 1.0);
  int get collectionPercent => (collectionRatio * 100).round();
}

class AnnualFinanceSummary {
  final int year;
  final int totalCollected;
  final int totalExpenses;
  final List<MonthlyBarPoint> months;

  const AnnualFinanceSummary({
    required this.year,
    required this.totalCollected,
    required this.totalExpenses,
    required this.months,
  });

  int get netProfit => totalCollected - totalExpenses;
}

class DashboardKpis {
  final int totalActiveStudents;
  final int totalActiveGroups;
  final int todaySessionsCount;
  final int todayPresentCount;
  final int todayAbsentCount;
  final int monthCollected;
  final int monthDebts;
  final int monthExpenses;

  const DashboardKpis({
    required this.totalActiveStudents,
    required this.totalActiveGroups,
    required this.todaySessionsCount,
    required this.todayPresentCount,
    required this.todayAbsentCount,
    required this.monthCollected,
    required this.monthDebts,
    required this.monthExpenses,
  });

  int get monthNetProfit => monthCollected - monthExpenses;
}

class SessionWithGroupView {
  final SessionModel session;
  final GroupModel group;

  const SessionWithGroupView({required this.session, required this.group});
}

class StudentPaymentHistoryItem {
  final PaymentModel payment;
  final String groupName;

  const StudentPaymentHistoryItem({
    required this.payment,
    required this.groupName,
  });
}

class StudentAttendanceHistoryItem {
  final String sessionDate;
  final String sessionTime;
  final String groupName;
  final AttendanceStatus status;

  const StudentAttendanceHistoryItem({
    required this.sessionDate,
    required this.sessionTime,
    required this.groupName,
    required this.status,
  });
}

class StudentProfileData {
  final StudentModel student;
  final List<GroupModel> groups;
  final List<StudentPaymentHistoryItem> payments;
  final List<StudentAttendanceHistoryItem> attendanceHistory;
  final int totalPaid;
  final int totalDebtCurrentMonth;

  const StudentProfileData({
    required this.student,
    required this.groups,
    required this.payments,
    required this.attendanceHistory,
    required this.totalPaid,
    required this.totalDebtCurrentMonth,
  });

  int get presentCount =>
      attendanceHistory.where((a) => a.status.countsAsPresent).length;
  int get absentCount =>
      attendanceHistory.where((a) => a.status == AttendanceStatus.absent).length;
  int get lateCount =>
      attendanceHistory.where((a) => a.status == AttendanceStatus.late).length;
  double get attendanceRate {
    if (attendanceHistory.isEmpty) return 0;
    return (presentCount / attendanceHistory.length).clamp(0.0, 1.0);
  }
}

class BackupPreview {
  final int schemaVersion;
  final String exportedAt;
  final int groupsCount;
  final int studentsCount;
  final int sessionsCount;
  final int paymentsCount;
  final int expensesCount;
  final Map<String, dynamic> rawJson;

  const BackupPreview({
    this.schemaVersion = 1,
    required this.exportedAt,
    required this.groupsCount,
    required this.studentsCount,
    required this.sessionsCount,
    required this.paymentsCount,
    this.expensesCount = 0,
    required this.rawJson,
  });
}

class AppRepository {
  AppRepository._();
  static final AppRepository instance = AppRepository._();

  // ---------------- GROUPS ----------------

  Future<List<GroupModel>> getActiveGroups() async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query(
      'groups',
      where: 'is_archived = 0',
      orderBy: 'id DESC',
    );
    return rows.map(GroupModel.fromMap).toList();
  }

  Future<List<GroupModel>> getAllGroups({bool includeArchived = true}) async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query(
      'groups',
      where: includeArchived ? null : 'is_archived = 0',
      orderBy: 'is_archived ASC, id DESC',
    );
    return rows.map(GroupModel.fromMap).toList();
  }

  Future<List<GroupSummary>> getGroupSummaries({
    String? monthKey,
    bool includeArchived = false,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final activeMonth = monthKey ?? AppFormatters.currentMonthKey();

    final groupRows = await db.query(
      'groups',
      where: includeArchived ? null : 'is_archived = 0',
      orderBy: 'is_archived ASC, id DESC',
    );

    final List<GroupSummary> summaries = [];
    for (final row in groupRows) {
      final group = GroupModel.fromMap(row);
      final students = await getStudentsForGroup(group, monthKey: activeMonth);
      int paidCount = 0;
      int overdueCount = 0;
      int collected = 0;
      int expected = 0;

      for (final s in students) {
        if (!s.isExempt) {
          expected += s.dueThisMonth;
          collected += s.paidThisMonth;
        }
        if (s.isOverdue) {
          overdueCount++;
        } else {
          paidCount++;
        }
      }

      summaries.add(
        GroupSummary(
          group: group,
          studentCount: students.length,
          paidCount: paidCount,
          overdueCount: overdueCount,
          collectedAmount: collected,
          expectedAmount: expected,
        ),
      );
    }

    return summaries;
  }

  Future<int> saveGroup(GroupModel group) async {
    final db = await DatabaseHelper.instance.database;
    if (group.id == null) {
      return db.insert('groups', group.toMap());
    }
    await db.update(
      'groups',
      group.toMap(),
      where: 'id = ?',
      whereArgs: [group.id],
    );
    return group.id!;
  }

  Future<void> archiveGroup(int groupId, {bool archived = true}) async {
    final db = await DatabaseHelper.instance.database;
    await db.update(
      'groups',
      {'is_archived': archived ? 1 : 0},
      where: 'id = ?',
      whereArgs: [groupId],
    );
  }

  // ---------------- STUDENTS & ENROLLMENTS ----------------

  Future<List<StudentModel>> getAllStudents({
    bool includeArchived = false,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query(
      'students',
      where: includeArchived ? null : 'is_archived = 0',
      orderBy: 'is_archived ASC, full_name ASC',
    );
    return rows.map(StudentModel.fromMap).toList();
  }

  Future<void> archiveStudent(int studentId, {bool archived = true}) async {
    final db = await DatabaseHelper.instance.database;
    await db.update(
      'students',
      {'is_archived': archived ? 1 : 0},
      where: 'id = ?',
      whereArgs: [studentId],
    );
  }

  Future<void> enrollExistingStudent({
    required int studentId,
    required int groupId,
    PaymentMode? customPaymentMode,
    int? customPrice,
    bool isExempt = false,
  }) async {
    final db = await DatabaseHelper.instance.database;
    await db.insert(
      'enrollments',
      {
        'student_id': studentId,
        'group_id': groupId,
        'custom_payment_mode': customPaymentMode?.dbValue,
        'custom_price': customPrice,
        'is_exempt': isExempt ? 1 : 0,
        'enrolled_on': AppFormatters.toIsoDate(),
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<List<EnrolledStudentView>> getStudentsForGroup(
    GroupModel group, {
    String? monthKey,
    bool includeArchived = false,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final activeMonth = monthKey ?? AppFormatters.currentMonthKey();

    final archiveClause = includeArchived ? '' : 'AND s.is_archived = 0';
    final rows = await db.rawQuery('''
      SELECT
        e.id AS e_id,
        e.student_id,
        e.group_id,
        e.custom_payment_mode,
        e.custom_price,
        e.is_exempt,
        e.enrolled_on,
        s.id AS s_id,
        s.full_name,
        s.parent_name,
        s.parent_phone,
        s.student_phone,
        s.notes,
        s.level,
        s.photo_path,
        s.enrollment_date,
        s.is_archived
      FROM enrollments e
      INNER JOIN students s ON s.id = e.student_id
      WHERE e.group_id = ? $archiveClause
      ORDER BY s.full_name ASC
    ''', [group.id]);

    final List<EnrolledStudentView> views = [];
    for (final row in rows) {
      final enrollment = EnrollmentModel(
        id: row['e_id'] as int,
        studentId: row['student_id'] as int,
        groupId: row['group_id'] as int,
        customPaymentMode: row['custom_payment_mode'] == null
            ? null
            : PaymentMode.fromDb(row['custom_payment_mode'] as String),
        customPrice: row['custom_price'] as int?,
        isExempt: (row['is_exempt'] as int? ?? 0) == 1,
        enrolledOn: (row['enrolled_on'] as String?) ?? '',
      );
      final student = StudentModel(
        id: row['s_id'] as int,
        fullName: row['full_name'] as String,
        parentName: row['parent_name'] as String,
        parentPhone: row['parent_phone'] as String,
        studentPhone: row['student_phone'] as String?,
        notes: (row['notes'] as String?) ?? '',
        level: (row['level'] as String?) ?? '',
        photoPath: row['photo_path'] as String?,
        enrollmentDate: (row['enrollment_date'] as String?) ?? '',
        isArchived: (row['is_archived'] as int? ?? 0) == 1,
      );

      final effectiveMode =
          enrollment.customPaymentMode ?? group.defaultPaymentMode;
      final effectivePrice = enrollment.isExempt
          ? 0
          : (enrollment.customPrice ?? group.defaultPrice);

      int paid = 0;
      int due = 0;
      int unpaidSessions = 0;
      int? cycleTargetSessions;
      int? cycleCompletedSessions;
      int? totalCycleSessions;
      int? dueCycles;
      int? paidCycles;

      if (!enrollment.isExempt) {
        if (effectiveMode == PaymentMode.monthly &&
            group.sessionsPerCycle != null &&
            group.sessionsPerCycle! > 0) {
          final target = group.sessionsPerCycle!;
          final ed = enrollment.enrolledOn.trim();
          final hasStartDate = RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(ed);
          final hasStartMonth = RegExp(r'^\d{4}-\d{2}$').hasMatch(ed);

          final String startDateFilter = hasStartDate
              ? ed.substring(0, 10)
              : (hasStartMonth ? '$ed-01' : '');

          final countResult = startDateFilter.isNotEmpty
              ? await db.rawQuery('''
                  SELECT COUNT(*) AS cnt
                  FROM sessions
                  WHERE group_id = ?
                    AND COALESCE(status, 'completed') != 'cancelled'
                    AND session_date >= ?
                ''', [group.id, startDateFilter])
              : await db.rawQuery('''
                  SELECT COUNT(*) AS cnt
                  FROM sessions
                  WHERE group_id = ?
                    AND COALESCE(status, 'completed') != 'cancelled'
                ''', [group.id]);
          final totalSes = (countResult.first['cnt'] as int?) ?? 0;

          final sumResult = await db.rawQuery('''
            SELECT COALESCE(SUM(amount), 0) AS total
            FROM payments
            WHERE enrollment_id = ? AND payment_type = 'monthly'
          ''', [enrollment.id]);
          paid = (sumResult.first['total'] as int?) ?? 0;

          dueCycles = (totalSes ~/ target) + 1;
          due = dueCycles * effectivePrice;
          cycleTargetSessions = target;
          cycleCompletedSessions = totalSes % target;
          totalCycleSessions = totalSes;
          paidCycles = effectivePrice > 0 ? paid ~/ effectivePrice : 0;
        } else if (effectiveMode == PaymentMode.monthly) {
          due = effectivePrice;
          final sumResult = await db.rawQuery('''
            SELECT COALESCE(SUM(amount), 0) AS total
            FROM payments
            WHERE enrollment_id = ? AND payment_type = 'monthly' AND month_key = ?
          ''', [enrollment.id, activeMonth]);
          paid = (sumResult.first['total'] as int?) ?? 0;
        } else {
          // Only count non-cancelled sessions for per-session billing.
          final attendedResult = await db.rawQuery('''
            SELECT COUNT(*) AS cnt
            FROM attendance a
            INNER JOIN sessions ses ON ses.id = a.session_id
            WHERE ses.group_id = ?
              AND a.student_id = ?
              AND a.status = 'present'
              AND COALESCE(ses.status, 'completed') != 'cancelled'
              AND ses.session_date LIKE ?
          ''', [group.id, student.id, '$activeMonth%']);
          final attendedCount = (attendedResult.first['cnt'] as int?) ?? 0;
          due = attendedCount * effectivePrice;

          final paidResult = await db.rawQuery('''
            SELECT COALESCE(SUM(p.amount), 0) AS total
            FROM payments p
            LEFT JOIN sessions ses ON ses.id = p.session_id
            WHERE p.enrollment_id = ?
              AND p.payment_type = 'per_session'
              AND (p.month_key = ? OR ses.session_date LIKE ?)
          ''', [enrollment.id, activeMonth, '$activeMonth%']);
          paid = (paidResult.first['total'] as int?) ?? 0;
          if (effectivePrice > 0 && due > paid) {
            unpaidSessions = ((due - paid) / effectivePrice).ceil();
          }
        }
      }

      views.add(
        EnrolledStudentView(
          enrollment: enrollment,
          student: student,
          effectiveMode: effectiveMode,
          effectivePrice: effectivePrice,
          paidThisMonth: paid,
          dueThisMonth: due,
          unpaidSessionsCount: unpaidSessions,
          cycleTargetSessions: cycleTargetSessions,
          cycleCompletedSessions: cycleCompletedSessions,
          totalCycleSessions: totalCycleSessions,
          dueCycles: dueCycles,
          paidCycles: paidCycles,
        ),
      );
    }

    return views;
  }

  Future<void> addOrUpdateStudentInGroup({
    required int groupId,
    StudentModel? existingStudent,
    EnrollmentModel? existingEnrollment,
    required String fullName,
    required String parentName,
    required String parentPhone,
    String? studentPhone,
    String notes = '',
    String? level,
    String? photoPath,
    String? enrollmentDate,
    String? enrolledOn,
    bool? isArchived,
    PaymentMode? customPaymentMode,
    int? customPrice,
    bool isExempt = false,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await db.transaction((txn) async {
      int studentId;
      final studentData = StudentModel(
        id: existingStudent?.id,
        fullName: fullName.trim(),
        parentName: parentName.trim(),
        parentPhone: parentPhone.trim(),
        studentPhone: studentPhone?.trim().isEmpty ?? true
            ? null
            : studentPhone?.trim(),
        notes: notes.trim(),
        level: level?.trim() ?? existingStudent?.level ?? '',
        photoPath: photoPath ?? existingStudent?.photoPath,
        enrollmentDate: enrollmentDate ??
            (existingStudent?.enrollmentDate.isNotEmpty == true
                ? existingStudent!.enrollmentDate
                : AppFormatters.toIsoDate()),
        isArchived: isArchived ?? existingStudent?.isArchived ?? false,
      );

      if (existingStudent?.id == null) {
        studentId = await txn.insert('students', studentData.toMap());
      } else {
        studentId = existingStudent!.id!;
        await txn.update(
          'students',
          studentData.toMap(),
          where: 'id = ?',
          whereArgs: [studentId],
        );
      }

      // تاريخ التسجيل في هذا الفوج؛ لا يتغير عند التعديل إلا إذا أُرسل.
      final groupDate = enrolledOn ??
          enrollmentDate ??
          (existingEnrollment?.id == null ? AppFormatters.toIsoDate() : null);

      final enrollmentData = {
        'student_id': studentId,
        'group_id': groupId,
        'custom_payment_mode': customPaymentMode?.dbValue,
        'custom_price': customPrice,
        'is_exempt': isExempt ? 1 : 0,
        'enrolled_on': ?groupDate,
      };

      if (existingEnrollment?.id == null) {
        await txn.insert('enrollments', enrollmentData);
      } else {
        await txn.update(
          'enrollments',
          enrollmentData,
          where: 'id = ?',
          whereArgs: [existingEnrollment!.id],
        );
      }
    });
  }

  Future<void> removeEnrollment(int enrollmentId) async {
    final db = await DatabaseHelper.instance.database;
    await db.delete(
      'enrollments',
      where: 'id = ?',
      whereArgs: [enrollmentId],
    );
  }

  Future<StudentProfileData> getStudentProfile(int studentId) async {
    final db = await DatabaseHelper.instance.database;
    final sRows = await db.query(
      'students',
      where: 'id = ?',
      whereArgs: [studentId],
      limit: 1,
    );
    if (sRows.isEmpty) {
      throw StateError('Student not found');
    }
    final student = StudentModel.fromMap(sRows.first);

    final gRows = await db.rawQuery('''
      SELECT g.*
      FROM groups g
      INNER JOIN enrollments e ON e.group_id = g.id
      WHERE e.student_id = ?
      ORDER BY g.is_archived ASC, g.name ASC
    ''', [studentId]);
    final groups = gRows.map(GroupModel.fromMap).toList();

    final pRows = await db.rawQuery('''
      SELECT p.*, g.name AS group_name
      FROM payments p
      INNER JOIN enrollments e ON e.id = p.enrollment_id
      INNER JOIN groups g ON g.id = e.group_id
      WHERE e.student_id = ?
      ORDER BY p.paid_at DESC
    ''', [studentId]);
    final payments = pRows
        .map(
          (r) => StudentPaymentHistoryItem(
            payment: PaymentModel.fromMap(r),
            groupName: r['group_name'] as String,
          ),
        )
        .toList();
    final totalPaid = payments.fold<int>(0, (s, p) => s + p.payment.amount);

    final aRows = await db.rawQuery('''
      SELECT
        a.status,
        COALESCE(am.is_late, 0) AS is_late,
        ses.session_date,
        ses.session_time,
        g.name AS group_name
      FROM attendance a
      LEFT JOIN attendance_meta am ON am.attendance_id = a.id
      INNER JOIN sessions ses ON ses.id = a.session_id
      INNER JOIN groups g ON g.id = ses.group_id
      WHERE a.student_id = ?
        AND COALESCE(ses.status, 'completed') != 'cancelled'
      ORDER BY ses.session_date DESC, ses.session_time DESC
    ''', [studentId]);
    final attendanceHistory = aRows
        .map(
          (r) => StudentAttendanceHistoryItem(
            sessionDate: r['session_date'] as String,
            sessionTime: r['session_time'] as String,
            groupName: r['group_name'] as String,
            status: AttendanceStatus.fromDb(
              r['status'] as String,
              isLate: (r['is_late'] as int? ?? 0) == 1,
            ),
          ),
        )
        .toList();

    int totalDebt = 0;
    final activeMonth = AppFormatters.currentMonthKey();
    for (final g in groups) {
      final list = await getStudentsForGroup(
        g,
        monthKey: activeMonth,
        includeArchived: true,
      );
      for (final sv in list) {
        if (sv.student.id == studentId) {
          totalDebt += sv.remainingAmount;
        }
      }
    }

    return StudentProfileData(
      student: student,
      groups: groups,
      payments: payments,
      attendanceHistory: attendanceHistory,
      totalPaid: totalPaid,
      totalDebtCurrentMonth: totalDebt,
    );
  }

  // ---------------- SESSIONS & ATTENDANCE ----------------

  Future<SessionModel?> findSessionByGroupAndDate(
    int groupId,
    String dateIso,
  ) async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query(
      'sessions',
      where: 'group_id = ? AND session_date = ?',
      whereArgs: [groupId, dateIso],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return SessionModel.fromMap(rows.first);
  }

  Future<List<SessionWithGroupView>> getSessionsForRange(
    String startDateIso,
    String endDateIso,
  ) async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.rawQuery('''
      SELECT
        ses.id AS ses_id,
        ses.group_id,
        ses.session_date,
        ses.session_time,
        ses.end_time,
        ses.status,
        ses.subject AS ses_subject,
        ses.note,
        g.id AS g_id,
        g.name,
        g.subject AS g_subject,
        g.level,
        g.schedule_text,
        g.default_payment_mode,
        g.default_price,
        g.is_archived
      FROM sessions ses
      INNER JOIN groups g ON g.id = ses.group_id
      WHERE ses.session_date BETWEEN ? AND ?
      ORDER BY ses.session_date ASC, ses.session_time ASC
    ''', [startDateIso, endDateIso]);

    return rows.map((r) {
      final session = SessionModel(
        id: r['ses_id'] as int,
        groupId: r['group_id'] as int,
        sessionDate: r['session_date'] as String,
        sessionTime: r['session_time'] as String,
        endTime: (r['end_time'] as String?) ?? '',
        status: SessionStatus.fromDb(r['status'] as String?),
        subject: (r['ses_subject'] as String?) ?? '',
        note: (r['note'] as String?) ?? '',
      );
      final group = GroupModel(
        id: r['g_id'] as int,
        name: r['name'] as String,
        subject: r['g_subject'] as String,
        level: r['level'] as String,
        scheduleText: r['schedule_text'] as String,
        defaultPaymentMode:
            PaymentMode.fromDb(r['default_payment_mode'] as String),
        defaultPrice: r['default_price'] as int,
        isArchived: (r['is_archived'] as int? ?? 0) == 1,
      );
      return SessionWithGroupView(session: session, group: group);
    }).toList();
  }

  Future<int> saveSession(SessionModel session) async {
    final db = await DatabaseHelper.instance.database;
    if (session.id == null) {
      return db.insert('sessions', session.toMap());
    }
    await db.update(
      'sessions',
      session.toMap(),
      where: 'id = ?',
      whereArgs: [session.id],
    );
    return session.id!;
  }

  Future<void> deleteSession(int sessionId) async {
    final db = await DatabaseHelper.instance.database;
    await db.delete('sessions', where: 'id = ?', whereArgs: [sessionId]);
  }

  Future<List<AttendanceRowView>> loadAttendanceRows(
    GroupModel group,
    String dateIso,
  ) async {
    final db = await DatabaseHelper.instance.database;
    final monthKey = dateIso.substring(0, 7);
    final students = await getStudentsForGroup(group, monthKey: monthKey);
    final existingSession = await findSessionByGroupAndDate(group.id!, dateIso);

    final Map<int, AttendanceStatus> existingStatuses = {};
    final Set<int> paidEnrollmentIds = {};

    if (existingSession?.id != null) {
      final attRows = await db.rawQuery('''
        SELECT a.student_id, a.status, COALESCE(am.is_late, 0) AS is_late
        FROM attendance a
        LEFT JOIN attendance_meta am ON am.attendance_id = a.id
        WHERE a.session_id = ?
      ''', [existingSession!.id]);
      for (final row in attRows) {
        existingStatuses[row['student_id'] as int] = AttendanceStatus.fromDb(
          row['status'] as String,
          isLate: (row['is_late'] as int? ?? 0) == 1,
        );
      }

      final payRows = await db.query(
        'payments',
        where: 'session_id = ? AND payment_type = ?',
        whereArgs: [existingSession.id, PaymentMode.perSession.dbValue],
      );
      for (final row in payRows) {
        paidEnrollmentIds.add(row['enrollment_id'] as int);
      }
    }

    return students.map((sv) {
      final status = existingStatuses[sv.student.id] ?? AttendanceStatus.present;
      final paidHere = paidEnrollmentIds.contains(sv.enrollment.id);
      return AttendanceRowView(
        studentView: sv,
        status: status,
        paidForThisSession: paidHere,
        priorUnpaidSessions: sv.unpaidSessionsCount,
      );
    }).toList();
  }

  Future<int> saveAttendanceAndSessionPayments({
    required GroupModel group,
    required String dateIso,
    required String timeText,
    required List<AttendanceRowView> rows,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final monthKey = dateIso.substring(0, 7);
    final nowIso = DateTime.now().toIso8601String();

    return db.transaction((txn) async {
      final existing = await txn.query(
        'sessions',
        where: 'group_id = ? AND session_date = ?',
        whereArgs: [group.id, dateIso],
        limit: 1,
      );

      int sessionId;
      final isUpdate = existing.isNotEmpty;
      if (!isUpdate) {
        sessionId = await txn.insert('sessions', {
          'group_id': group.id,
          'session_date': dateIso,
          'session_time': timeText,
          'end_time': '',
          'status': SessionStatus.completed.dbValue,
          'subject': group.subject,
          'note': '',
        });
      } else {
        sessionId = existing.first['id'] as int;
        await txn.update(
          'sessions',
          {'status': SessionStatus.completed.dbValue},
          where: 'id = ?',
          whereArgs: [sessionId],
        );
      }

      for (final row in rows) {
        final studentId = row.studentView.student.id!;
        await txn.insert(
          'attendance',
          {
            'session_id': sessionId,
            'student_id': studentId,
            'status': row.status.legacyDbValue,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );

        final attLookup = await txn.query(
          'attendance',
          columns: ['id'],
          where: 'session_id = ? AND student_id = ?',
          whereArgs: [sessionId, studentId],
          limit: 1,
        );
        if (attLookup.isNotEmpty) {
          final attId = attLookup.first['id'] as int;
          await txn.insert(
            'attendance_meta',
            {
              'attendance_id': attId,
              'is_late': row.status == AttendanceStatus.late ? 1 : 0,
              'note': '',
              'updated_at': nowIso,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }

        final isPerSession =
            row.studentView.effectiveMode == PaymentMode.perSession &&
                !row.studentView.isExempt;

        if (isPerSession) {
          final enrollmentId = row.studentView.enrollment.id!;
          final existingPay = await txn.query(
            'payments',
            where:
                'enrollment_id = ? AND session_id = ? AND payment_type = ?',
            whereArgs: [enrollmentId, sessionId, PaymentMode.perSession.dbValue],
            limit: 1,
          );

          if (row.status.countsAsPresent && row.paidForThisSession) {
            if (existingPay.isEmpty) {
              await txn.insert('payments', {
                'enrollment_id': enrollmentId,
                'amount': row.studentView.effectivePrice,
                'payment_type': PaymentMode.perSession.dbValue,
                'month_key': monthKey,
                'session_id': sessionId,
                'paid_at': nowIso,
                'note': 'دفع فوري للحصة $dateIso',
              });
            }
          } else if (existingPay.isNotEmpty) {
            await txn.delete(
              'payments',
              where: 'id = ?',
              whereArgs: [existingPay.first['id']],
            );
          }
        }
      }

      if (isUpdate) {
        await txn.insert('audit_logs', {
          'entity_type': 'session_attendance',
          'entity_id': sessionId,
          'action': 'update',
          'details': 'Updated attendance for ${rows.length} students on $dateIso',
          'created_at': nowIso,
        });
      }

      return sessionId;
    });
  }

  Future<Map<String, int>> getSessionAttendanceCounts(
    int groupId,
    String dateIso,
  ) async {
    final db = await DatabaseHelper.instance.database;
    final session = await findSessionByGroupAndDate(groupId, dateIso);
    if (session?.id == null || session!.status == SessionStatus.cancelled) {
      return {'recorded': 0, 'present': 0, 'absent': 0, 'excused': 0, 'late': 0};
    }
    final rows = await db.rawQuery('''
      SELECT a.status, COALESCE(am.is_late, 0) AS is_late
      FROM attendance a
      LEFT JOIN attendance_meta am ON am.attendance_id = a.id
      WHERE a.session_id = ?
    ''', [session.id]);
    int present = 0;
    int absent = 0;
    int excused = 0;
    int late = 0;
    for (final r in rows) {
      final st = AttendanceStatus.fromDb(
        r['status'] as String,
        isLate: (r['is_late'] as int? ?? 0) == 1,
      );
      switch (st) {
        case AttendanceStatus.present:
          present++;
        case AttendanceStatus.absent:
          absent++;
        case AttendanceStatus.excused:
          excused++;
        case AttendanceStatus.late:
          late++;
          present++;
      }
    }
    return {
      'recorded': rows.isNotEmpty ? 1 : 0,
      'present': present,
      'absent': absent,
      'excused': excused,
      'late': late,
    };
  }

  // ---------------- PAYMENTS, EXPENSES & OVERDUE ----------------

  Future<void> recordPayment({
    required int enrollmentId,
    required int amount,
    required PaymentMode paymentType,
    String? monthKey,
    int? sessionId,
    String note = '',
  }) async {
    final db = await DatabaseHelper.instance.database;
    await db.insert('payments', {
      'enrollment_id': enrollmentId,
      'amount': amount,
      'payment_type': paymentType.dbValue,
      'month_key': monthKey ?? AppFormatters.currentMonthKey(),
      'session_id': sessionId,
      'paid_at': DateTime.now().toIso8601String(),
      'note': note.trim(),
    });
  }

  Future<List<ExpenseModel>> getExpensesForMonth(String monthKey) async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query(
      'expenses',
      where: 'expense_date LIKE ?',
      whereArgs: ['$monthKey%'],
      orderBy: 'expense_date DESC, id DESC',
    );
    return rows.map(ExpenseModel.fromMap).toList();
  }

  Future<int> getTotalExpensesForMonth(String monthKey) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.rawQuery('''
      SELECT COALESCE(SUM(amount), 0) AS total
      FROM expenses
      WHERE expense_date LIKE ?
    ''', ['$monthKey%']);
    return (res.first['total'] as int?) ?? 0;
  }

  Future<int> saveExpense(ExpenseModel expense) async {
    final db = await DatabaseHelper.instance.database;
    if (expense.id == null) {
      return db.insert('expenses', expense.toMap());
    }
    await db.update(
      'expenses',
      expense.toMap(),
      where: 'id = ?',
      whereArgs: [expense.id],
    );
    return expense.id!;
  }

  Future<void> deleteExpense(int expenseId) async {
    final db = await DatabaseHelper.instance.database;
    await db.delete('expenses', where: 'id = ?', whereArgs: [expenseId]);
  }

  static const Set<String> securitySettingKeys = {
    'pin_hash',
    'pin_salt',
    'pin_recovery_hash',
    'pin_recovery_salt',
    'pin_failed_attempts',
    'pin_lockout_until',
    'biometric_enabled',
  };

  Future<int> getOverdueGraceDay() async {
    final raw = await getSetting('overdue_grace_day', fallback: '5');
    final parsed = int.tryParse(raw);
    if (parsed == null || parsed < 1 || parsed > 28) return 5;
    return parsed;
  }

  /// Generates ordered list of YYYY-MM keys from [startMonth] to [endMonth] inclusive.
  static List<String> monthsBetween(String startMonth, String endMonth) {
    final startParts = startMonth.split('-');
    final endParts = endMonth.split('-');
    if (startParts.length != 2 || endParts.length != 2) return [endMonth];
    final sy = int.tryParse(startParts[0]);
    final sm = int.tryParse(startParts[1]);
    final ey = int.tryParse(endParts[0]);
    final em = int.tryParse(endParts[1]);
    if (sy == null || sm == null || ey == null || em == null) return [endMonth];

    final result = <String>[];
    var y = sy;
    var m = sm;
    int guard = 0;
    while ((y < ey || (y == ey && m <= em)) && guard < 120) {
      result.add('$y-${m.toString().padLeft(2, '0')}');
      m++;
      if (m > 12) {
        m = 1;
        y++;
      }
      guard++;
    }
    return result;
  }

  /// Advances a YYYY-MM key by [deltaMonths].
  static String addMonths(String monthKey, int deltaMonths) {
    final parts = monthKey.split('-');
    if (parts.length != 2) return monthKey;
    final y = int.tryParse(parts[0]) ?? DateTime.now().year;
    final m = int.tryParse(parts[1]) ?? DateTime.now().month;
    final d = DateTime(y, m + deltaMonths, 1);
    return AppFormatters.currentMonthKey(d);
  }

  /// Determines whether [monthKey] is considered overdue on [asOfDate]
  /// given [graceDay] (day of month when current month starts counting as overdue).
  static bool isMonthOverdue(
    String monthKey, {
    DateTime? asOfDate,
    int graceDay = 5,
  }) {
    final now = asOfDate ?? DateTime.now();
    final currentKey = AppFormatters.currentMonthKey(now);
    final cmp = monthKey.compareTo(currentKey);
    if (cmp < 0) return true; // Past months are always overdue
    if (cmp > 0) return false; // Future months are never overdue
    return now.day >= graceDay; // Current month starts on graceDay
  }

  /// Distributes a monthly payment across oldest unpaid/partially paid months first.
  /// Each allocated slice is inserted with its exact `month_key`.
  /// Returns the list of `(monthKey, amount)` allocations created.
  Future<List<Map<String, Object>>> recordMonthlyPaymentAllocated({
    required int enrollmentId,
    required int amount,
    required int monthlyPrice,
    String? startMonthKey,
    String? fallbackMonthKey,
    String note = '',
  }) async {
    if (amount <= 0) return const [];
    final db = await DatabaseHelper.instance.database;
    final currentKey = fallbackMonthKey ?? AppFormatters.currentMonthKey();
    final baseStart = (startMonthKey != null && startMonthKey.length >= 7)
        ? startMonthKey.substring(0, 7)
        : currentKey;

    // If price is 0 or negative, record as a single payment on fallback month.
    if (monthlyPrice <= 0) {
      await recordPayment(
        enrollmentId: enrollmentId,
        amount: amount,
        paymentType: PaymentMode.monthly,
        monthKey: currentKey,
        note: note,
      );
      return [
        {'month_key': currentKey, 'amount': amount},
      ];
    }

    // Load all existing monthly payments for this enrollment grouped by month_key.
    final existingRows = await db.rawQuery('''
      SELECT month_key, COALESCE(SUM(amount), 0) AS total
      FROM payments
      WHERE enrollment_id = ? AND payment_type = 'monthly' AND month_key IS NOT NULL
      GROUP BY month_key
    ''', [enrollmentId]);
    final paidByMonth = <String, int>{
      for (final r in existingRows)
        (r['month_key'] as String): (r['total'] as int?) ?? 0,
    };

    final nowIso = DateTime.now().toIso8601String();
    final allocations = <Map<String, Object>>[];
    var remaining = amount;
    var cursor = baseStart;
    int guard = 0;

    await db.transaction((txn) async {
      while (remaining > 0 && guard < 60) {
        final alreadyPaid = paidByMonth[cursor] ?? 0;
        final needed = monthlyPrice - alreadyPaid;
        if (needed > 0) {
          final slice = remaining < needed ? remaining : needed;
          await txn.insert('payments', {
            'enrollment_id': enrollmentId,
            'amount': slice,
            'payment_type': PaymentMode.monthly.dbValue,
            'month_key': cursor,
            'session_id': null,
            'paid_at': nowIso,
            'note': note.trim(),
          });
          allocations.add({'month_key': cursor, 'amount': slice});
          remaining -= slice;
        }
        cursor = addMonths(cursor, 1);
        guard++;
      }
    });

    return allocations;
  }

  Future<List<OverdueItemView>> getOverdueItems({
    String? monthKey,
    DateTime? asOfDate,
    int? graceDay,
  }) async {
    final now = asOfDate ?? DateTime.now();
    final activeMonth = monthKey ?? AppFormatters.currentMonthKey(now);
    final effectiveGraceDay = graceDay ?? await getOverdueGraceDay();
    final db = await DatabaseHelper.instance.database;
    final groups = await getActiveGroups();
    if (groups.isEmpty) return [];

    // Bulk load all active enrollments + students for active groups.
    final groupById = <int, GroupModel>{
      for (final g in groups)
        if (g.id != null) g.id!: g,
    };

    final enrollRows = await db.rawQuery('''
      SELECT
        e.id AS e_id,
        e.student_id,
        e.group_id,
        e.custom_payment_mode,
        e.custom_price,
        e.is_exempt,
        e.enrolled_on,
        s.id AS s_id,
        s.full_name,
        s.parent_name,
        s.parent_phone,
        s.student_phone,
        s.notes,
        s.level,
        s.photo_path,
        s.enrollment_date,
        s.is_archived
      FROM enrollments e
      INNER JOIN students s ON s.id = e.student_id
      INNER JOIN groups g ON g.id = e.group_id
      WHERE g.is_archived = 0 AND s.is_archived = 0 AND e.is_exempt = 0
      ORDER BY s.full_name ASC
    ''');

    if (enrollRows.isEmpty) return [];

    // Bulk load all monthly payments grouped by (enrollment_id, month_key).
    final monthlyPayRows = await db.rawQuery('''
      SELECT enrollment_id, month_key, COALESCE(SUM(amount), 0) AS total
      FROM payments
      WHERE payment_type = 'monthly' AND month_key IS NOT NULL
      GROUP BY enrollment_id, month_key
    ''');
    final monthlyPaid = <int, Map<String, int>>{};
    for (final r in monthlyPayRows) {
      final eid = r['enrollment_id'] as int;
      final mk = r['month_key'] as String;
      monthlyPaid.putIfAbsent(eid, () => {})[mk] = (r['total'] as int?) ?? 0;
    }

    // Bulk load earliest payment month per enrollment (fallback for legacy empty enrolled_on).
    final earliestPayRows = await db.rawQuery('''
      SELECT enrollment_id, MIN(month_key) AS min_month
      FROM payments
      WHERE month_key IS NOT NULL AND month_key != ''
      GROUP BY enrollment_id
    ''');
    final earliestPayMonth = <int, String>{
      for (final r in earliestPayRows)
        if (r['min_month'] != null)
          (r['enrollment_id'] as int): (r['min_month'] as String),
    };

    // Bulk load per-session attendance counts grouped by (group_id, student_id, month_key).
    final attRows = await db.rawQuery('''
      SELECT
        ses.group_id,
        a.student_id,
        SUBSTR(ses.session_date, 1, 7) AS mk,
        COUNT(*) AS cnt
      FROM attendance a
      INNER JOIN sessions ses ON ses.id = a.session_id
      WHERE a.status = 'present'
        AND COALESCE(ses.status, 'completed') != 'cancelled'
        AND ses.session_date < ?
      GROUP BY ses.group_id, a.student_id, mk
    ''', ['${addMonths(activeMonth, 1)}-01']);
    final perSessionAtt = <String, Map<String, int>>{};
    for (final r in attRows) {
      final key = '${r['group_id']}_${r['student_id']}';
      final mk = r['mk'] as String;
      perSessionAtt.putIfAbsent(key, () => {})[mk] = (r['cnt'] as int?) ?? 0;
    }

    // Bulk load per-session payments grouped by (enrollment_id, month_key).
    final sesPayRows = await db.rawQuery('''
      SELECT
        p.enrollment_id,
        COALESCE(NULLIF(p.month_key, ''), SUBSTR(ses.session_date, 1, 7)) AS mk,
        COALESCE(SUM(p.amount), 0) AS total
      FROM payments p
      LEFT JOIN sessions ses ON ses.id = p.session_id
      WHERE p.payment_type = 'per_session'
      GROUP BY p.enrollment_id, mk
    ''');
    final perSessionPaid = <int, Map<String, int>>{};
    for (final r in sesPayRows) {
      final mk = r['mk'] as String?;
      if (mk == null || mk.isEmpty) continue;
      final eid = r['enrollment_id'] as int;
      perSessionPaid.putIfAbsent(eid, () => {})[mk] = (r['total'] as int?) ?? 0;
    }

    final hasCycleGroups = groups.any(
      (g) => g.sessionsPerCycle != null && g.sessionsPerCycle! > 0,
    );
    final groupSessionDates = <int, List<String>>{};
    if (hasCycleGroups) {
      final sesRows = await db.rawQuery('''
        SELECT group_id, session_date
        FROM sessions
        WHERE COALESCE(status, 'completed') != 'cancelled'
        ORDER BY session_date ASC
      ''');
      for (final r in sesRows) {
        final gid = r['group_id'] as int;
        final sd = (r['session_date'] as String?) ?? '';
        groupSessionDates.putIfAbsent(gid, () => []).add(sd);
      }
    }

    final List<OverdueItemView> items = [];

    for (final row in enrollRows) {
      final groupId = row['group_id'] as int;
      final group = groupById[groupId];
      if (group == null) continue;

      final enrollment = EnrollmentModel(
        id: row['e_id'] as int,
        studentId: row['student_id'] as int,
        groupId: groupId,
        customPaymentMode: row['custom_payment_mode'] == null
            ? null
            : PaymentMode.fromDb(row['custom_payment_mode'] as String),
        customPrice: row['custom_price'] as int?,
        isExempt: (row['is_exempt'] as int? ?? 0) == 1,
        enrolledOn: (row['enrolled_on'] as String?) ?? '',
      );
      if (enrollment.isExempt) continue;

      final student = StudentModel(
        id: row['s_id'] as int,
        fullName: row['full_name'] as String,
        parentName: row['parent_name'] as String,
        parentPhone: row['parent_phone'] as String,
        studentPhone: row['student_phone'] as String?,
        notes: (row['notes'] as String?) ?? '',
        level: (row['level'] as String?) ?? '',
        photoPath: row['photo_path'] as String?,
        enrollmentDate: (row['enrollment_date'] as String?) ?? '',
        isArchived: (row['is_archived'] as int? ?? 0) == 1,
      );

      final effectiveMode =
          enrollment.customPaymentMode ?? group.defaultPaymentMode;
      final effectivePrice = enrollment.customPrice ?? group.defaultPrice;
      if (effectivePrice <= 0) continue;

      if (effectiveMode == PaymentMode.monthly &&
          group.sessionsPerCycle != null &&
          group.sessionsPerCycle! > 0) {
        final target = group.sessionsPerCycle!;
        final ed = enrollment.enrolledOn.trim();
        final hasStartDate = RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(ed);
        final hasStartMonth = RegExp(r'^\d{4}-\d{2}$').hasMatch(ed);
        final String startDateFilter = hasStartDate
            ? ed.substring(0, 10)
            : (hasStartMonth ? '$ed-01' : '');

        final dates = groupSessionDates[groupId] ?? const [];
        final totalSes = startDateFilter.isNotEmpty
            ? dates.where((d) => d.compareTo(startDateFilter) >= 0).length
            : dates.length;
        final paidMap = monthlyPaid[enrollment.id] ?? const {};
        final totalPaid = paidMap.values.fold<int>(0, (a, b) => a + b);
        final dueCycles = (totalSes ~/ target) + 1;
        final due = dueCycles * effectivePrice;

        if (totalPaid < due) {
          items.add(
            OverdueItemView(
              group: group,
              studentView: EnrolledStudentView(
                enrollment: enrollment,
                student: student,
                effectiveMode: effectiveMode,
                effectivePrice: effectivePrice,
                paidThisMonth: totalPaid,
                dueThisMonth: due,
                cycleTargetSessions: target,
                cycleCompletedSessions: totalSes % target,
                totalCycleSessions: totalSes,
                dueCycles: dueCycles,
                paidCycles: totalPaid ~/ effectivePrice,
              ),
              monthKey: activeMonth,
            ),
          );
        }
      } else if (effectiveMode == PaymentMode.monthly) {
        String startMonth = activeMonth;
        final ed = enrollment.enrolledOn.trim();
        if (RegExp(r'^\d{4}-\d{2}').hasMatch(ed)) {
          startMonth = ed.substring(0, 7);
        } else if (earliestPayMonth.containsKey(enrollment.id)) {
          startMonth = earliestPayMonth[enrollment.id]!;
        }
        if (startMonth.compareTo(activeMonth) > 0) {
          continue; // Enrolled in a future month
        }

        final months = monthsBetween(startMonth, activeMonth);
        final paidMap = monthlyPaid[enrollment.id] ?? const {};

        for (final mk in months) {
          if (!isMonthOverdue(mk, asOfDate: now, graceDay: effectiveGraceDay)) {
            continue;
          }
          final paid = paidMap[mk] ?? 0;
          if (paid < effectivePrice) {
            items.add(
              OverdueItemView(
                group: group,
                studentView: EnrolledStudentView(
                  enrollment: enrollment,
                  student: student,
                  effectiveMode: effectiveMode,
                  effectivePrice: effectivePrice,
                  paidThisMonth: paid,
                  dueThisMonth: effectivePrice,
                ),
                monthKey: mk,
              ),
            );
          }
        }
      } else {
        final attKey = '${group.id}_${student.id}';
        final attMap = perSessionAtt[attKey] ?? const {};
        final paidMap = perSessionPaid[enrollment.id] ?? const {};

        final allMonths = {...attMap.keys, ...paidMap.keys}.toList()..sort();
        for (final mk in allMonths) {
          if (mk.compareTo(activeMonth) > 0) continue;
          final attendedCount = attMap[mk] ?? 0;
          final due = attendedCount * effectivePrice;
          final paid = paidMap[mk] ?? 0;
          if (due > paid) {
            final unpaidSessions = ((due - paid) / effectivePrice).ceil();
            items.add(
              OverdueItemView(
                group: group,
                studentView: EnrolledStudentView(
                  enrollment: enrollment,
                  student: student,
                  effectiveMode: effectiveMode,
                  effectivePrice: effectivePrice,
                  paidThisMonth: paid,
                  dueThisMonth: due,
                  unpaidSessionsCount: unpaidSessions,
                ),
                monthKey: mk,
              ),
            );
          }
        }
      }
    }

    // Sort oldest month first, then largest remaining amount first.
    items.sort((a, b) {
      final mc = a.monthKey.compareTo(b.monthKey);
      if (mc != 0) return mc;
      return b.remainingAmount.compareTo(a.remainingAmount);
    });
    return items;
  }

  /// Counts distinct students with at least one overdue item.
  static int countUniqueOverdueStudents(List<OverdueItemView> items) {
    return items.map((e) => e.studentView.student.id).toSet().length;
  }

  // ---------------- DASHBOARD & INCOME SUMMARY ----------------

  Future<DashboardKpis> getDashboardKpis({
    String? dateIso,
    String? monthKey,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final today = dateIso ?? AppFormatters.toIsoDate();
    final activeMonth = monthKey ?? today.substring(0, 7);

    final activeGroups = await getActiveGroups();
    final stuCountRes = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM students WHERE is_archived = 0',
    );
    final totalActiveStudents = (stuCountRes.first['c'] as int?) ?? 0;

    final sesCountRes = await db.rawQuery('''
      SELECT COUNT(*) AS c
      FROM sessions
      WHERE session_date = ? AND COALESCE(status, 'completed') != 'cancelled'
    ''', [today]);
    final todaySessionsCount = (sesCountRes.first['c'] as int?) ?? 0;

    int presentToday = 0;
    int absentToday = 0;
    for (final g in activeGroups) {
      if (g.id != null) {
        final c = await getSessionAttendanceCounts(g.id!, today);
        presentToday += c['present'] ?? 0;
        absentToday += c['absent'] ?? 0;
      }
    }

    final summaries = await getGroupSummaries(monthKey: activeMonth);
    int monthCollected = 0;
    int monthExpected = 0;
    for (final s in summaries) {
      monthCollected += s.collectedAmount;
      monthExpected += s.expectedAmount;
    }
    final monthDebts = (monthExpected - monthCollected).clamp(0, 1 << 30);
    final monthExpenses = await getTotalExpensesForMonth(activeMonth);

    return DashboardKpis(
      totalActiveStudents: totalActiveStudents,
      totalActiveGroups: activeGroups.length,
      todaySessionsCount: todaySessionsCount,
      todayPresentCount: presentToday,
      todayAbsentCount: absentToday,
      monthCollected: monthCollected,
      monthDebts: monthDebts,
      monthExpenses: monthExpenses,
    );
  }

  Future<IncomeSummary> getIncomeSummary(String monthKey) async {
    final db = await DatabaseHelper.instance.database;
    final summaries = await getGroupSummaries(monthKey: monthKey);

    int totalCollected = 0;
    int totalExpected = 0;
    for (final s in summaries) {
      totalCollected += s.collectedAmount;
      totalExpected += s.expectedAmount;
    }

    final monthlyRes = await db.rawQuery('''
      SELECT COALESCE(SUM(amount), 0) AS total
      FROM payments
      WHERE payment_type = 'monthly' AND month_key = ?
    ''', [monthKey]);
    final monthlyCollected = (monthlyRes.first['total'] as int?) ?? 0;

    final sessionRes = await db.rawQuery('''
      SELECT COALESCE(SUM(amount), 0) AS total
      FROM payments
      WHERE payment_type = 'per_session' AND month_key = ?
    ''', [monthKey]);
    final perSessionCollected = (sessionRes.first['total'] as int?) ?? 0;

    final totalExpenses = await getTotalExpensesForMonth(monthKey);

    final parts = monthKey.split('-');
    final baseYear = int.tryParse(parts[0]) ?? DateTime.now().year;
    final baseMonth = int.tryParse(parts[1]) ?? DateTime.now().month;

    final List<MonthlyBarPoint> bars = [];
    for (int offset = 5; offset >= 0; offset--) {
      final date = DateTime(baseYear, baseMonth - offset, 1);
      final key = AppFormatters.currentMonthKey(date);
      final barRes = await db.rawQuery('''
        SELECT COALESCE(SUM(amount), 0) AS total
        FROM payments
        WHERE month_key = ?
      ''', [key]);
      final exp = await getTotalExpensesForMonth(key);
      final fullName = AppFormatters.arabicMonths[date.month - 1];
      final shortLabel =
          fullName.length <= 3 ? fullName : fullName.substring(0, 3);
      bars.add(
        MonthlyBarPoint(
          monthKey: key,
          shortLabel: shortLabel,
          amount: (barRes.first['total'] as int?) ?? 0,
          expenses: exp,
        ),
      );
    }

    return IncomeSummary(
      monthKey: monthKey,
      totalCollected: totalCollected,
      totalExpected: totalExpected,
      monthlyCollected: monthlyCollected,
      perSessionCollected: perSessionCollected,
      totalExpenses: totalExpenses,
      groupSummaries: summaries,
      lastSixMonths: bars,
    );
  }

  Future<AnnualFinanceSummary> getAnnualFinanceSummary(int year) async {
    final db = await DatabaseHelper.instance.database;
    int totalCollected = 0;
    int totalExpenses = 0;
    final List<MonthlyBarPoint> months = [];

    for (int m = 1; m <= 12; m++) {
      final key = '$year-${m.toString().padLeft(2, '0')}';
      final payRes = await db.rawQuery('''
        SELECT COALESCE(SUM(amount), 0) AS total
        FROM payments
        WHERE month_key = ?
      ''', [key]);
      final paid = (payRes.first['total'] as int?) ?? 0;
      final exp = await getTotalExpensesForMonth(key);
      totalCollected += paid;
      totalExpenses += exp;
      final fullName = AppFormatters.arabicMonths[m - 1];
      final shortLabel =
          fullName.length <= 3 ? fullName : fullName.substring(0, 3);
      months.add(
        MonthlyBarPoint(
          monthKey: key,
          shortLabel: shortLabel,
          amount: paid,
          expenses: exp,
        ),
      );
    }

    return AnnualFinanceSummary(
      year: year,
      totalCollected: totalCollected,
      totalExpenses: totalExpenses,
      months: months,
    );
  }

  // ---------------- SETTINGS & TEMPLATES ----------------

  Future<String> getSetting(String key, {String fallback = ''}) async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query(
      'app_settings',
      where: 'setting_key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return fallback;
    return rows.first['setting_value'] as String;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await DatabaseHelper.instance.database;
    await db.insert(
      'app_settings',
      {'setting_key': key, 'setting_value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<MessageTemplateModel>> getMessageTemplates() async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query('message_templates', orderBy: 'id ASC');
    return rows.map(MessageTemplateModel.fromMap).toList();
  }

  Future<void> updateMessageTemplate(String key, String body) async {
    final db = await DatabaseHelper.instance.database;
    await db.update(
      'message_templates',
      {'body': body},
      where: 'template_key = ?',
      whereArgs: [key],
    );
  }

  Future<Map<String, int>> getAppCounts() async {
    final db = await DatabaseHelper.instance.database;
    Future<int> countTable(String table) async {
      final res = await db.rawQuery('SELECT COUNT(*) AS c FROM $table');
      return (res.first['c'] as int?) ?? 0;
    }

    return {
      'groups': await countTable('groups'),
      'students': await countTable('students'),
      'payments': await countTable('payments'),
      'sessions': await countTable('sessions'),
      'expenses': await countTable('expenses'),
    };
  }

  // ---------------- BACKUP & RESTORE (JSON v1 & v2) ----------------

  Future<String> exportBackupJson() async {
    final db = await DatabaseHelper.instance.database;
    final nowIso = DateTime.now().toIso8601String();
    final allSettings = await db.query('app_settings');
    final filteredSettings = allSettings
        .where((row) => !securitySettingKeys.contains(row['setting_key']))
        .toList();
    final payload = {
      'app': 'daftar_al_ustadh',
      'schema_version': DatabaseHelper.currentDbVersion,
      'exported_at': nowIso,
      'groups': await db.query('groups'),
      'students': await db.query('students'),
      'enrollments': await db.query('enrollments'),
      'sessions': await db.query('sessions'),
      'attendance': await db.query('attendance'),
      'attendance_meta': await db.query('attendance_meta'),
      'payments': await db.query('payments'),
      'expenses': await db.query('expenses'),
      'audit_logs': await db.query('audit_logs'),
      'message_templates': await db.query('message_templates'),
      'app_settings': filteredSettings,
    };
    await setSetting('last_backup_at', nowIso);
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  BackupPreview parseBackupPreview(String rawContent) {
    final decoded = jsonDecode(rawContent);
    if (decoded is! Map<String, dynamic> ||
        decoded['app'] != 'daftar_al_ustadh') {
      throw const FormatException('ملف النسخة الاحتياطية غير صالح.');
    }
    return BackupPreview(
      schemaVersion: (decoded['schema_version'] as int?) ?? 1,
      exportedAt: (decoded['exported_at'] as String?) ?? '',
      groupsCount: (decoded['groups'] as List?)?.length ?? 0,
      studentsCount: (decoded['students'] as List?)?.length ?? 0,
      sessionsCount: (decoded['sessions'] as List?)?.length ?? 0,
      paymentsCount: (decoded['payments'] as List?)?.length ?? 0,
      expensesCount: (decoded['expenses'] as List?)?.length ?? 0,
      rawJson: decoded,
    );
  }

  Future<void> restoreBackupJson(BackupPreview preview) async {
    final db = await DatabaseHelper.instance.database;
    final data = preview.rawJson;

    const deleteOrder = [
      'audit_logs',
      'attendance_meta',
      'expenses',
      'payments',
      'attendance',
      'sessions',
      'enrollments',
      'students',
      'groups',
      'message_templates',
    ];

    const insertOrder = [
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

    final securityPlaceholders =
        List.filled(securitySettingKeys.length, '?').join(', ');

    await db.transaction((txn) async {
      // 1. Delete children first (respecting active FOREIGN KEY constraints).
      for (final table in deleteOrder) {
        await txn.delete(table);
      }
      // Delete only non-security settings so local PIN/recovery/lockout remain intact.
      await txn.delete(
        'app_settings',
        where: 'setting_key NOT IN ($securityPlaceholders)',
        whereArgs: securitySettingKeys.toList(),
      );

      // 2. Insert parents first (respecting active FOREIGN KEY constraints).
      for (final table in insertOrder) {
        final hasTableInBackup = data.containsKey(table);
        if (!hasTableInBackup &&
            (table == 'audit_logs' ||
                table == 'attendance_meta' ||
                table == 'expenses')) {
          // Restoring a v1 backup: keep these empty cleanly without failing.
          continue;
        }
        final rows = (data[table] as List?) ?? const [];
        for (final row in rows) {
          if (row is Map<String, dynamic>) {
            await txn.insert(table, row);
          }
        }
      }

      // النسخ القديمة لا تحتوي enrolled_on.
      await txn.execute(DatabaseHelper.backfillEnrolledOnSql);

      // 3. Insert non-security settings without overwriting local PIN/security keys.
      final settingsRows = (data['app_settings'] as List?) ?? const [];
      for (final row in settingsRows) {
        if (row is Map<String, dynamic>) {
          final key = row['setting_key'];
          if (key is String && securitySettingKeys.contains(key)) {
            continue;
          }
          await txn.insert(
            'app_settings',
            row,
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
    });
  }

  // ---------------- OPTIONAL DEMO DATA ----------------

  Future<bool> loadDemoData() async {
    final db = await DatabaseHelper.instance.database;
    for (final table in ['groups', 'students', 'expenses']) {
      final res = await db.rawQuery('SELECT COUNT(*) AS c FROM $table');
      if (((res.first['c'] as int?) ?? 0) > 0) return false;
    }
    await setSetting('demo_mode_active', '1');

    final monthKey = AppFormatters.currentMonthKey();
    final todayIso = AppFormatters.toIsoDate();

    final g1 = await saveGroup(const GroupModel(
      name: 'فوج تجريبي 1 — رياضيات',
      subject: 'رياضيات',
      level: '3 ثانوي',
      scheduleText: 'الأحد، الثلاثاء • 17:00',
      defaultPaymentMode: PaymentMode.monthly,
      defaultPrice: 3000,
    ));
    final g2 = await saveGroup(const GroupModel(
      name: 'فوج تجريبي 2 — فيزياء',
      subject: 'فيزياء',
      level: '2 ثانوي',
      scheduleText: 'الثلاثاء، الخميس • 18:30',
      defaultPaymentMode: PaymentMode.perSession,
      defaultPrice: 600,
    ));

    await addOrUpdateStudentInGroup(
      groupId: g1,
      fullName: 'تلميذ 1',
      parentName: 'ولي التلميذ 1',
      parentPhone: '0550000001',
      level: '3 ثانوي',
    );
    await addOrUpdateStudentInGroup(
      groupId: g1,
      fullName: 'تلميذ 2',
      parentName: 'ولي التلميذ 2',
      parentPhone: '0550000002',
      level: '3 ثانوي',
    );
    await addOrUpdateStudentInGroup(
      groupId: g1,
      fullName: 'تلميذ 3',
      parentName: 'ولي التلميذ 3',
      parentPhone: '0550000003',
      level: '3 ثانوي',
      customPrice: 2500,
    );
    await addOrUpdateStudentInGroup(
      groupId: g2,
      fullName: 'تلميذ 4',
      parentName: 'ولي التلميذ 4',
      parentPhone: '0550000004',
      level: '2 ثانوي',
    );
    await addOrUpdateStudentInGroup(
      groupId: g2,
      fullName: 'تلميذ 5',
      parentName: 'ولي التلميذ 5',
      parentPhone: '0550000005',
      level: '2 ثانوي',
    );

    final g1Students = await getStudentsForGroup(
      GroupModel(
        id: g1,
        name: 'فوج تجريبي 1 — رياضيات',
        subject: 'رياضيات',
        level: '3 ثانوي',
        scheduleText: 'الأحد، الثلاثاء • 17:00',
        defaultPaymentMode: PaymentMode.monthly,
        defaultPrice: 3000,
      ),
      monthKey: monthKey,
    );
    if (g1Students.isNotEmpty) {
      await recordPayment(
        enrollmentId: g1Students[0].enrollment.id!,
        amount: 3000,
        paymentType: PaymentMode.monthly,
        monthKey: monthKey,
        note: 'اشتراك الشهر',
      );
      if (g1Students.length > 2) {
        await recordPayment(
          enrollmentId: g1Students[2].enrollment.id!,
          amount: 1500,
          paymentType: PaymentMode.monthly,
          monthKey: monthKey,
          note: 'دفعة جزئية',
        );
      }
    }

    final g2Model = GroupModel(
      id: g2,
      name: 'فوج تجريبي 2 — فيزياء',
      subject: 'فيزياء',
      level: '2 ثانوي',
      scheduleText: 'الثلاثاء، الخميس • 18:30',
      defaultPaymentMode: PaymentMode.perSession,
      defaultPrice: 600,
    );
    final rows = await loadAttendanceRows(g2Model, todayIso);
    if (rows.isNotEmpty) {
      rows[0].paidForThisSession = true;
      await saveAttendanceAndSessionPayments(
        group: g2Model,
        dateIso: todayIso,
        timeText: '18:30',
        rows: rows,
      );
    }

    await saveExpense(ExpenseModel(
      title: 'طباعة سلاسل التمارين',
      amount: 800,
      expenseDate: todayIso,
      category: ExpenseCategory.printing,
      note: 'سلاسل المراجعة الشهرية',
    ));

    if ((await getSetting('teacher_name')).isEmpty) {
      await setSetting('teacher_name', demoTeacherName);
    }
    return true;
  }

  static const String demoTeacherName = 'أستاذ تجريبي';

  Future<bool> isDemoModeActive() async =>
      await getSetting('demo_mode_active') == '1';

  /// يحذف كل بيانات الجداول ويبقي الإعدادات وقوالب الرسائل ورمز PIN.
  Future<void> exitDemoMode() async {
    final db = await DatabaseHelper.instance.database;
    await db.transaction((txn) async {
      for (final table in [
        'audit_logs',
        'attendance_meta',
        'expenses',
        'payments',
        'attendance',
        'sessions',
        'enrollments',
        'students',
        'groups',
      ]) {
        await txn.delete(table);
      }
      await txn.delete('app_settings',
          where: 'setting_key = ?', whereArgs: ['demo_mode_active']);
      await txn.update('app_settings', {'setting_value': ''},
          where: 'setting_key = ? AND setting_value IN (?, ?)',
          whereArgs: ['teacher_name', demoTeacherName, 'الأستاذ يوسف بن علي']);
    });
  }

  /// Deletes all user records and profile settings inside a single transaction.
  /// Preserves `privacy_accepted_version` and PIN/biometric security settings.
  Future<void> deleteAllData() async {
    final db = await DatabaseHelper.instance.database;
    await db.transaction((txn) async {
      for (final table in [
        'audit_logs',
        'attendance_meta',
        'expenses',
        'payments',
        'attendance',
        'sessions',
        'enrollments',
        'students',
        'groups',
      ]) {
        await txn.delete(table);
      }
      await txn.delete(
        'app_settings',
        where: 'setting_key IN (?, ?, ?, ?)',
        whereArgs: [
          'demo_mode_active',
          'teacher_name',
          'center_name',
          'last_backup_at',
        ],
      );
    });
  }
}
