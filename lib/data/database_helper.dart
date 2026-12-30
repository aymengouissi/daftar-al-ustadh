import 'dart:io';

import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;

import '../utils/platform_info.dart';

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  static const String _dbName = 'daftar_al_ustadh.db';
  static const int currentDbVersion = 4;

  static bool _ffiInitialized = false;

  Database? _db;
  String? _overridePath;

  Future<String> _resolveDatabasePath() async {
    if (_overridePath != null) return _overridePath!;
    if (AppPlatform.isDesktop) {
      final supportDir = await getApplicationSupportDirectory();
      final dbDir = Directory(join(supportDir.path, 'databases'));
      if (!await dbDir.exists()) {
        await dbDir.create(recursive: true);
      }
      return join(dbDir.path, _dbName);
    }
    return join(await getDatabasesPath(), _dbName);
  }

  static void _ensureDesktopFfiInitialized() {
    if (_ffiInitialized) return;
    if (AppPlatform.isWindows || AppPlatform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    _ffiInitialized = true;
  }

  Future<Database> get database async {
    if (_db != null) return _db!;
    if (_overridePath == null) {
      _ensureDesktopFfiInitialized();
    }
    final fullPath = await _resolveDatabasePath();
    _db = await openDatabase(
      fullPath,
      version: currentDbVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    return _db!;
  }

  /// Opens a specific database path (used by automated migration & repository tests).
  Future<void> openForTesting(String path) async {
    await close();
    _overridePath = path;
    await database;
  }

  Future<void> close() async {
    if (_db != null) {
      await _db!.close();
      _db = null;
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE groups (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        subject TEXT NOT NULL,
        level TEXT NOT NULL,
        schedule_text TEXT NOT NULL,
        default_payment_mode TEXT NOT NULL CHECK(default_payment_mode IN ('monthly', 'per_session')),
        default_price INTEGER NOT NULL,
        sessions_per_cycle INTEGER,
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
        notes TEXT NOT NULL DEFAULT '',
        level TEXT NOT NULL DEFAULT '',
        photo_path TEXT,
        enrollment_date TEXT NOT NULL DEFAULT '',
        is_archived INTEGER NOT NULL DEFAULT 0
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
        enrolled_on TEXT NOT NULL DEFAULT '',
        UNIQUE(student_id, group_id),
        FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE,
        FOREIGN KEY (group_id) REFERENCES groups(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE sessions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        group_id INTEGER NOT NULL,
        session_date TEXT NOT NULL,
        session_time TEXT NOT NULL,
        end_time TEXT NOT NULL DEFAULT '',
        status TEXT NOT NULL DEFAULT 'completed',
        subject TEXT NOT NULL DEFAULT '',
        note TEXT NOT NULL DEFAULT '',
        FOREIGN KEY (group_id) REFERENCES groups(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE attendance (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        session_id INTEGER NOT NULL,
        student_id INTEGER NOT NULL,
        status TEXT NOT NULL CHECK(status IN ('present', 'absent', 'excused')),
        UNIQUE(session_id, student_id),
        FOREIGN KEY (session_id) REFERENCES sessions(id) ON DELETE CASCADE,
        FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE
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
        note TEXT NOT NULL DEFAULT '',
        FOREIGN KEY (enrollment_id) REFERENCES enrollments(id) ON DELETE CASCADE,
        FOREIGN KEY (session_id) REFERENCES sessions(id) ON DELETE SET NULL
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

    await _createV2TablesAndIndexes(db);
    await _seedDefaults(db);
  }

  /// Safe, non-destructive migration from v1 to v2.
  /// Never drops or recreates existing tables or loses user data.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _addColumnIfMissing(
        db,
        'students',
        'level',
        "TEXT NOT NULL DEFAULT ''",
      );
      await _addColumnIfMissing(
        db,
        'students',
        'photo_path',
        'TEXT',
      );
      await _addColumnIfMissing(
        db,
        'students',
        'enrollment_date',
        "TEXT NOT NULL DEFAULT ''",
      );
      await _addColumnIfMissing(
        db,
        'students',
        'is_archived',
        'INTEGER NOT NULL DEFAULT 0',
      );

      await _addColumnIfMissing(
        db,
        'sessions',
        'end_time',
        "TEXT NOT NULL DEFAULT ''",
      );
      await _addColumnIfMissing(
        db,
        'sessions',
        'status',
        "TEXT NOT NULL DEFAULT 'completed'",
      );
      await _addColumnIfMissing(
        db,
        'sessions',
        'subject',
        "TEXT NOT NULL DEFAULT ''",
      );

      await _createV2TablesAndIndexes(db);
      await _seedDefaults(db);
    }
    if (oldVersion < 3) {
      await _addColumnIfMissing(
        db,
        'enrollments',
        'enrolled_on',
        "TEXT NOT NULL DEFAULT ''",
      );
      await db.execute(backfillEnrolledOnSql);
    }
    if (oldVersion < 4) {
      await _addColumnIfMissing(
        db,
        'groups',
        'sessions_per_cycle',
        'INTEGER',
      );
    }
  }

  /// ينسخ تاريخ تسجيل التلميذ إلى تسجيلاته التي لا تملك تاريخاً.
  static const String backfillEnrolledOnSql = '''
    UPDATE enrollments
    SET enrolled_on = COALESCE(
      (SELECT enrollment_date FROM students
       WHERE students.id = enrollments.student_id), '')
    WHERE enrolled_on = ''
  ''';

  Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String definition,
  ) async {
    final cols = await db.rawQuery('PRAGMA table_info($table)');
    if (cols.isEmpty) return;
    final exists = cols.any((c) => c['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
    }
  }

  Future<void> _createV2TablesAndIndexes(Database db) async {
    // Sidecar table storing extended attendance metadata (e.g., `late` flag, notes)
    // without dropping or altering the legacy `attendance` table's CHECK constraint.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS attendance_meta (
        attendance_id INTEGER PRIMARY KEY,
        is_late INTEGER NOT NULL DEFAULT 0,
        note TEXT NOT NULL DEFAULT '',
        updated_at TEXT NOT NULL DEFAULT '',
        FOREIGN KEY (attendance_id) REFERENCES attendance(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        amount INTEGER NOT NULL,
        expense_date TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT 'other',
        note TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL DEFAULT ''
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS audit_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entity_type TEXT NOT NULL,
        entity_id INTEGER NOT NULL,
        action TEXT NOT NULL,
        details TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    // Performance indexes
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_enrollments_student ON enrollments(student_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_enrollments_group ON enrollments(group_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_sessions_group_date ON sessions(group_id, session_date)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_sessions_date ON sessions(session_date)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_attendance_session ON attendance(session_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_attendance_student ON attendance(student_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_payments_enrollment_month ON payments(enrollment_id, month_key)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_payments_month ON payments(month_key)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_payments_type_month ON payments(payment_type, month_key)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_expenses_date ON expenses(expense_date)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_students_archived ON students(is_archived)',
    );
  }

  Future<void> _seedDefaults(Database db) async {
    final templates = [
      {
        'template_key': 'monthly_reminder',
        'title': 'تذكير بالاشتراك الشهري',
        'body':
            'السلام عليكم {parent_name}، نذكّركم بأن مستحقات التلميذ(ة) {student_name} في فوج {group_name} لشهر {month} لم تُسدّد بعد والمقدّرة بـ {amount}. شكراً لتعاونكم.',
      },
      {
        'template_key': 'sessions_reminder',
        'title': 'تذكير بالحصص المتأخرة',
        'body':
            'السلام عليكم {parent_name}، لديكم {sessions_count} حصص غير مسدّدة للتلميذ(ة) {student_name} في فوج {group_name} بمجموع {amount}. بارك الله فيكم.',
      },
      {
        'template_key': 'absence_notice',
        'title': 'إشعار بغياب',
        'body':
            'السلام عليكم {parent_name}، نُعلمكم بتغيّب التلميذ(ة) {student_name} عن حصة {group_name} ليوم {date}. نرجو أن يكون المانع خيراً.',
      },
      {
        'template_key': 'debt_reminder',
        'title': 'تذكير بالدين المستحق',
        'body':
            'السلام عليكم {parent_name}، نود تذكيركم بأن المبلغ المتبقي للتلميذ(ة) {student_name} في فوج {group_name} هو {amount} (تاريخ الاستحقاق: {due_date}). شكراً لتفهمكم.',
      },
      {
        'template_key': 'session_reminder',
        'title': 'تذكير بموعد الحصة',
        'body':
            'السلام عليكم {parent_name}، نذكّركم بموعد حصة {group_name} للتلميذ(ة) {student_name} يوم {date}. بالتوفيق.',
      },
      {
        'template_key': 'payment_confirmation',
        'title': 'تأكيد استلام الدفع',
        'body':
            'السلام عليكم {parent_name}، نؤكد لكم استلام مبلغ {amount} للتلميذ(ة) {student_name} في فوج {group_name} لشهر {month}. جزاكم الله خيراً.',
      },
    ];

    for (final t in templates) {
      await db.insert(
        'message_templates',
        t,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    final settings = {
      'teacher_name': '',
      'center_name': '',
      'last_backup_at': '',
      'pin_hash': '',
      'pin_salt': '',
      'pin_recovery_hash': '',
      'pin_recovery_salt': '',
      'pin_failed_attempts': '0',
      'pin_lockout_until': '',
      'pin_lock_timeout_seconds': '30',
      'overdue_grace_day': '5',
      'biometric_enabled': '0',
      'teacher_photo_path': '',
      'center_logo_path': '',
      'notifications_enabled': '0',
      'weekly_backup_reminder': '1',
    };

    for (final entry in settings.entries) {
      await db.insert(
        'app_settings',
        {'setting_key': entry.key, 'setting_value': entry.value},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }
}
