enum PaymentMode {
  monthly('monthly', 'شهري'),
  perSession('per_session', 'بالحصة');

  final String dbValue;
  final String label;
  const PaymentMode(this.dbValue, this.label);

  static PaymentMode fromDb(String value) {
    return value == 'per_session' ? PaymentMode.perSession : PaymentMode.monthly;
  }
}

enum AttendanceStatus {
  present('present', 'حاضر'),
  absent('absent', 'غائب'),
  excused('excused', 'مبرّر'),
  late('late', 'متأخر');

  final String dbValue;
  final String label;
  const AttendanceStatus(this.dbValue, this.label);

  static AttendanceStatus fromDb(String value, {bool isLate = false}) {
    if (value == 'late' || (value == 'present' && isLate)) {
      return AttendanceStatus.late;
    }
    switch (value) {
      case 'absent':
        return AttendanceStatus.absent;
      case 'excused':
        return AttendanceStatus.excused;
      default:
        return AttendanceStatus.present;
    }
  }

  /// Value stored in the legacy `attendance.status` column (preserves v1 CHECK constraint).
  String get legacyDbValue => this == AttendanceStatus.late ? 'present' : dbValue;

  /// Whether this status counts as present for per-session billing.
  bool get countsAsPresent =>
      this == AttendanceStatus.present || this == AttendanceStatus.late;
}

enum SessionStatus {
  scheduled('scheduled', 'مجدولة'),
  completed('completed', 'تمت'),
  postponed('postponed', 'مؤجلة'),
  cancelled('cancelled', 'ملغاة');

  final String dbValue;
  final String label;
  const SessionStatus(this.dbValue, this.label);

  static SessionStatus fromDb(String? value) {
    switch (value) {
      case 'scheduled':
        return SessionStatus.scheduled;
      case 'postponed':
        return SessionStatus.postponed;
      case 'cancelled':
        return SessionStatus.cancelled;
      default:
        return SessionStatus.completed;
    }
  }
}

enum ExpenseCategory {
  rent('rent', 'إيجار القاعة'),
  supplies('supplies', 'أدوات ومستلزمات'),
  printing('printing', 'نسخ وطباعة'),
  transport('transport', 'نقل وتنقل'),
  utilities('utilities', 'كهرباء وماء وإنترنت'),
  other('other', 'مصاريف أخرى');

  final String dbValue;
  final String label;
  const ExpenseCategory(this.dbValue, this.label);

  static ExpenseCategory fromDb(String? value) {
    for (final c in ExpenseCategory.values) {
      if (c.dbValue == value) return c;
    }
    return ExpenseCategory.other;
  }
}

class GroupModel {
  final int? id;
  final String name;
  final String subject;
  final String level;
  final String scheduleText;
  final PaymentMode defaultPaymentMode;
  final int defaultPrice;
  final int? sessionsPerCycle;
  final bool isArchived;

  const GroupModel({
    this.id,
    required this.name,
    required this.subject,
    required this.level,
    required this.scheduleText,
    required this.defaultPaymentMode,
    required this.defaultPrice,
    this.sessionsPerCycle,
    this.isArchived = false,
  });

  bool get isSessionCycleBilling =>
      defaultPaymentMode == PaymentMode.monthly &&
      sessionsPerCycle != null &&
      sessionsPerCycle! > 0;

  GroupModel copyWith({
    int? id,
    String? name,
    String? subject,
    String? level,
    String? scheduleText,
    PaymentMode? defaultPaymentMode,
    int? defaultPrice,
    int? sessionsPerCycle,
    bool clearSessionsPerCycle = false,
    bool? isArchived,
  }) =>
      GroupModel(
        id: id ?? this.id,
        name: name ?? this.name,
        subject: subject ?? this.subject,
        level: level ?? this.level,
        scheduleText: scheduleText ?? this.scheduleText,
        defaultPaymentMode: defaultPaymentMode ?? this.defaultPaymentMode,
        defaultPrice: defaultPrice ?? this.defaultPrice,
        sessionsPerCycle: clearSessionsPerCycle
            ? null
            : (sessionsPerCycle ?? this.sessionsPerCycle),
        isArchived: isArchived ?? this.isArchived,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'subject': subject,
        'level': level,
        'schedule_text': scheduleText,
        'default_payment_mode': defaultPaymentMode.dbValue,
        'default_price': defaultPrice,
        'sessions_per_cycle': sessionsPerCycle,
        'is_archived': isArchived ? 1 : 0,
      };

  factory GroupModel.fromMap(Map<String, Object?> map) => GroupModel(
        id: map['id'] as int?,
        name: map['name'] as String,
        subject: map['subject'] as String,
        level: map['level'] as String,
        scheduleText: map['schedule_text'] as String,
        defaultPaymentMode:
            PaymentMode.fromDb(map['default_payment_mode'] as String),
        defaultPrice: map['default_price'] as int,
        sessionsPerCycle: map['sessions_per_cycle'] as int?,
        isArchived: (map['is_archived'] as int? ?? 0) == 1,
      );
}

class StudentModel {
  final int? id;
  final String fullName;
  final String parentName;
  final String parentPhone;
  final String? studentPhone;
  final String notes;
  final String level;
  final String? photoPath;
  final String enrollmentDate;
  final bool isArchived;

  const StudentModel({
    this.id,
    required this.fullName,
    required this.parentName,
    required this.parentPhone,
    this.studentPhone,
    this.notes = '',
    this.level = '',
    this.photoPath,
    this.enrollmentDate = '',
    this.isArchived = false,
  });

  StudentModel copyWith({
    int? id,
    String? fullName,
    String? parentName,
    String? parentPhone,
    String? studentPhone,
    String? notes,
    String? level,
    String? photoPath,
    String? enrollmentDate,
    bool? isArchived,
  }) =>
      StudentModel(
        id: id ?? this.id,
        fullName: fullName ?? this.fullName,
        parentName: parentName ?? this.parentName,
        parentPhone: parentPhone ?? this.parentPhone,
        studentPhone: studentPhone ?? this.studentPhone,
        notes: notes ?? this.notes,
        level: level ?? this.level,
        photoPath: photoPath ?? this.photoPath,
        enrollmentDate: enrollmentDate ?? this.enrollmentDate,
        isArchived: isArchived ?? this.isArchived,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'full_name': fullName,
        'parent_name': parentName,
        'parent_phone': parentPhone,
        'student_phone': studentPhone,
        'notes': notes,
        'level': level,
        'photo_path': photoPath,
        'enrollment_date': enrollmentDate,
        'is_archived': isArchived ? 1 : 0,
      };

  factory StudentModel.fromMap(Map<String, Object?> map) => StudentModel(
        id: map['id'] as int?,
        fullName: map['full_name'] as String,
        parentName: map['parent_name'] as String,
        parentPhone: map['parent_phone'] as String,
        studentPhone: map['student_phone'] as String?,
        notes: (map['notes'] as String?) ?? '',
        level: (map['level'] as String?) ?? '',
        photoPath: map['photo_path'] as String?,
        enrollmentDate: (map['enrollment_date'] as String?) ?? '',
        isArchived: (map['is_archived'] as int? ?? 0) == 1,
      );
}

class EnrollmentModel {
  final int? id;
  final int studentId;
  final int groupId;
  final PaymentMode? customPaymentMode;
  final int? customPrice;
  final bool isExempt;
  /// تاريخ تسجيل التلميذ في هذا الفوج (yyyy-MM-dd).
  final String enrolledOn;

  const EnrollmentModel({
    this.id,
    required this.studentId,
    required this.groupId,
    this.customPaymentMode,
    this.customPrice,
    this.isExempt = false,
    this.enrolledOn = '',
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'student_id': studentId,
        'group_id': groupId,
        'custom_payment_mode': customPaymentMode?.dbValue,
        'custom_price': customPrice,
        'is_exempt': isExempt ? 1 : 0,
        'enrolled_on': enrolledOn,
      };

  factory EnrollmentModel.fromMap(Map<String, Object?> map) => EnrollmentModel(
        id: map['id'] as int?,
        studentId: map['student_id'] as int,
        groupId: map['group_id'] as int,
        customPaymentMode: map['custom_payment_mode'] == null
            ? null
            : PaymentMode.fromDb(map['custom_payment_mode'] as String),
        customPrice: map['custom_price'] as int?,
        isExempt: (map['is_exempt'] as int? ?? 0) == 1,
        enrolledOn: (map['enrolled_on'] as String?) ?? '',
      );
}

class SessionModel {
  final int? id;
  final int groupId;
  final String sessionDate; // YYYY-MM-DD
  final String sessionTime; // HH:mm
  final String endTime; // HH:mm (optional)
  final SessionStatus status;
  final String subject;
  final String note;

  const SessionModel({
    this.id,
    required this.groupId,
    required this.sessionDate,
    required this.sessionTime,
    this.endTime = '',
    this.status = SessionStatus.completed,
    this.subject = '',
    this.note = '',
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'group_id': groupId,
        'session_date': sessionDate,
        'session_time': sessionTime,
        'end_time': endTime,
        'status': status.dbValue,
        'subject': subject,
        'note': note,
      };

  factory SessionModel.fromMap(Map<String, Object?> map) => SessionModel(
        id: map['id'] as int?,
        groupId: map['group_id'] as int,
        sessionDate: map['session_date'] as String,
        sessionTime: map['session_time'] as String,
        endTime: (map['end_time'] as String?) ?? '',
        status: SessionStatus.fromDb(map['status'] as String?),
        subject: (map['subject'] as String?) ?? '',
        note: (map['note'] as String?) ?? '',
      );
}

class AttendanceModel {
  final int? id;
  final int sessionId;
  final int studentId;
  final AttendanceStatus status;

  const AttendanceModel({
    this.id,
    required this.sessionId,
    required this.studentId,
    required this.status,
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'session_id': sessionId,
        'student_id': studentId,
        'status': status.legacyDbValue,
      };

  factory AttendanceModel.fromMap(Map<String, Object?> map) => AttendanceModel(
        id: map['id'] as int?,
        sessionId: map['session_id'] as int,
        studentId: map['student_id'] as int,
        status: AttendanceStatus.fromDb(
          map['status'] as String,
          isLate: (map['is_late'] as int? ?? 0) == 1,
        ),
      );
}

class PaymentModel {
  final int? id;
  final int enrollmentId;
  final int amount;
  final PaymentMode paymentType;
  final String? monthKey; // YYYY-MM for monthly payments
  final int? sessionId; // session id for per-session payments
  final String paidAt; // ISO date string
  final String note;

  const PaymentModel({
    this.id,
    required this.enrollmentId,
    required this.amount,
    required this.paymentType,
    this.monthKey,
    this.sessionId,
    required this.paidAt,
    this.note = '',
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'enrollment_id': enrollmentId,
        'amount': amount,
        'payment_type': paymentType.dbValue,
        'month_key': monthKey,
        'session_id': sessionId,
        'paid_at': paidAt,
        'note': note,
      };

  factory PaymentModel.fromMap(Map<String, Object?> map) => PaymentModel(
        id: map['id'] as int?,
        enrollmentId: map['enrollment_id'] as int,
        amount: map['amount'] as int,
        paymentType: PaymentMode.fromDb(map['payment_type'] as String),
        monthKey: map['month_key'] as String?,
        sessionId: map['session_id'] as int?,
        paidAt: map['paid_at'] as String,
        note: (map['note'] as String?) ?? '',
      );
}

class ExpenseModel {
  final int? id;
  final String title;
  final int amount;
  final String expenseDate; // YYYY-MM-DD
  final ExpenseCategory category;
  final String note;
  final String createdAt;

  const ExpenseModel({
    this.id,
    required this.title,
    required this.amount,
    required this.expenseDate,
    required this.category,
    this.note = '',
    this.createdAt = '',
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'title': title,
        'amount': amount,
        'expense_date': expenseDate,
        'category': category.dbValue,
        'note': note,
        'created_at':
            createdAt.isEmpty ? DateTime.now().toIso8601String() : createdAt,
      };

  factory ExpenseModel.fromMap(Map<String, Object?> map) => ExpenseModel(
        id: map['id'] as int?,
        title: map['title'] as String,
        amount: map['amount'] as int,
        expenseDate: map['expense_date'] as String,
        category: ExpenseCategory.fromDb(map['category'] as String?),
        note: (map['note'] as String?) ?? '',
        createdAt: (map['created_at'] as String?) ?? '',
      );
}

class AuditLogModel {
  final int? id;
  final String entityType;
  final int entityId;
  final String action;
  final String details;
  final String createdAt;

  const AuditLogModel({
    this.id,
    required this.entityType,
    required this.entityId,
    required this.action,
    required this.details,
    required this.createdAt,
  });

  factory AuditLogModel.fromMap(Map<String, Object?> map) => AuditLogModel(
        id: map['id'] as int?,
        entityType: map['entity_type'] as String,
        entityId: map['entity_id'] as int,
        action: map['action'] as String,
        details: (map['details'] as String?) ?? '',
        createdAt: (map['created_at'] as String?) ?? '',
      );
}

class MessageTemplateModel {
  final int? id;
  final String key;
  final String title;
  final String body;

  const MessageTemplateModel({
    this.id,
    required this.key,
    required this.title,
    required this.body,
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'template_key': key,
        'title': title,
        'body': body,
      };

  factory MessageTemplateModel.fromMap(Map<String, Object?> map) =>
      MessageTemplateModel(
        id: map['id'] as int?,
        key: map['template_key'] as String,
        title: map['title'] as String,
        body: map['body'] as String,
      );
}
