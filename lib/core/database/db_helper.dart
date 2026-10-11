import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

// Singleton SQLite database. Only one instance exists for the app's lifetime.
// All other files get the db via DbHelper.instance.db.
class DbHelper {
  DbHelper._();
  static final DbHelper instance = DbHelper._();

  Database? _db;

  Future<Database> get db async {
    _db ??= await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final dbPath = await getDatabasesPath();
    return openDatabase(
      join(dbPath, 'habitarc.db'),
      version: 2,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE habits (
        id              TEXT PRIMARY KEY,
        name            TEXT    NOT NULL,
        icon            TEXT,
        type            TEXT    NOT NULL,
        schedule_type   TEXT    NOT NULL,
        schedule_days   TEXT    NOT NULL DEFAULT '',
        target_frequency INTEGER,
        target_value    REAL    NOT NULL,
        unit            TEXT,
        time_preference TEXT    NOT NULL DEFAULT 'flexible',
        reminder_time   TEXT,
        reminder_time_end TEXT,
        reminder_type   TEXT,
        created_at      TEXT    NOT NULL,
        is_archived     INTEGER NOT NULL DEFAULT 0,
        daily_count     INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE habit_logs (
        id           TEXT PRIMARY KEY,
        habit_id     TEXT NOT NULL,
        date         TEXT NOT NULL,
        value        REAL NOT NULL,
        is_completed INTEGER NOT NULL DEFAULT 0,
        note         TEXT,
        updated_at   TEXT NOT NULL,
        UNIQUE (habit_id, date),
        FOREIGN KEY (habit_id) REFERENCES habits(id) ON DELETE CASCADE
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_logs_habit_date ON habit_logs (habit_id, date)',
    );
  }

  // Runs when the app is installed with a new DB version.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Add daily_count — how many times per day the habit should be done.
      await db.execute(
        'ALTER TABLE habits ADD COLUMN daily_count INTEGER NOT NULL DEFAULT 1',
      );
      // Timed target_value was stored in minutes; we now use seconds for
      // finer granularity. Multiply existing values by 60.
      await db.execute(
        "UPDATE habits SET target_value = target_value * 60 WHERE type = 'timed'",
      );
    }
  }
}
