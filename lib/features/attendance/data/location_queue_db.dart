import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Opens the on-device location queue.
///
/// Each isolate (the UI isolate and the foreground-task isolate) opens its own
/// handle to the same file. SQLite transactions keep their claims consistent.
class LocationQueueDb {
  LocationQueueDb._();

  static const version = 1;

  /// Returns the filename for a specific employee, so each staff member gets
  /// their own isolated queue file and never sees another person's pending points.
  static String fileNameFor(String employeeId) =>
      'ogera_location_queue_$employeeId.db';

  static Future<Database> open({
    String? path,
    DatabaseFactory? factory,
    String? employeeId,
    bool singleInstance = true,
  }) async {
    final dbFactory = factory ?? databaseFactory;
    final fileName = employeeId != null
        ? fileNameFor(employeeId)
        : 'ogera_location_queue.db';
    final dbPath = path ?? p.join(await getDatabasesPath(), fileName);
    return dbFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: version,
        singleInstance: singleInstance,
        // WAL must be set before any transaction starts. Setting it inside
        // onCreate (which runs in a transaction) fails with SQLITE_ERROR.
        // rawQuery, not execute: this pragma returns a row, and sqflite on
        // Android rejects it through execute ("Queries can be performed using
        // SQLiteDatabase query or rawQuery methods only").
        onConfigure: (db) async {
          await db.rawQuery('PRAGMA journal_mode=WAL');
        },
        onCreate: _onCreate,
      ),
    );
  }

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE location_points (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        latitude    REAL    NOT NULL,
        longitude   REAL    NOT NULL,
        accuracy_m  REAL,
        recorded_at INTEGER NOT NULL,
        status      TEXT    NOT NULL
                    CHECK (status IN ('pending', 'sending', 'sent', 'rejected')),
        attempts    INTEGER NOT NULL DEFAULT 0,
        claimed_at  INTEGER,
        sent_at     INTEGER,
        last_error  TEXT
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_location_status_time ON location_points (status, recorded_at)',
    );
  }
}
