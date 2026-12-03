import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Opens the on-device location queue.
///
/// Each isolate (the UI isolate and the foreground-task isolate) opens its own
/// handle to the same file. SQLite transactions keep their claims consistent.
class LocationQueueDb {
  LocationQueueDb._();

  static const fileName = 'ogera_location_queue.db';
  static const version = 1;

  static Future<Database> open({
    String? path,
    DatabaseFactory? factory,
  }) async {
    final dbFactory = factory ?? databaseFactory;
    final dbPath = path ?? p.join(await getDatabasesPath(), fileName);
    return dbFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: version,
        onCreate: _onCreate,
        onOpen: (db) => db.execute('PRAGMA journal_mode=WAL'),
      ),
    );
  }

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('PRAGMA journal_mode=WAL');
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
