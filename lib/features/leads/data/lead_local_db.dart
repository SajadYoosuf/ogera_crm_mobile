import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'lead_model.dart';

class LeadLocalDb {
  static Database? _db;

  Future<Database> get _database async {
    _db ??= await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final dbPath = await getDatabasesPath();
    return openDatabase(
      join(dbPath, 'lead_drafts.db'),
      version: 1,
      onCreate: (db, _) => db.execute('''
        CREATE TABLE lead_drafts (
          local_id         INTEGER PRIMARY KEY AUTOINCREMENT,
          phone            TEXT NOT NULL,
          first_name       TEXT NOT NULL,
          last_name        TEXT,
          source_id        INTEGER,
          branch_id        INTEGER,
          address          TEXT,
          latitude         REAL,
          longitude        REAL,
          address_resolved INTEGER NOT NULL DEFAULT 0,
          notes            TEXT,
          pending_sync     INTEGER NOT NULL DEFAULT 1,
          created_at       TEXT NOT NULL
        )
      '''),
    );
  }

  Future<int> insertDraft(LeadDraft draft) async {
    final db = await _database;
    return db.insert('lead_drafts', draft.toDbMap());
  }

  Future<List<LeadDraft>> getPendingDrafts() async {
    final db = await _database;
    final rows = await db.query(
      'lead_drafts',
      where: 'pending_sync = 1',
      orderBy: 'created_at ASC',
    );
    return rows.map(LeadDraft.fromDbMap).toList();
  }

  Future<List<LeadDraft>> getAllDrafts() async {
    final db = await _database;
    final rows = await db.query('lead_drafts', orderBy: 'created_at DESC');
    return rows.map(LeadDraft.fromDbMap).toList();
  }

  Future<void> updateDraftAddress(int localId, String address) async {
    final db = await _database;
    await db.update(
      'lead_drafts',
      {'address': address, 'address_resolved': 1},
      where: 'local_id = ?',
      whereArgs: [localId],
    );
  }

  Future<void> markSynced(int localId) async {
    final db = await _database;
    await db.update(
      'lead_drafts',
      {'pending_sync': 0},
      where: 'local_id = ?',
      whereArgs: [localId],
    );
  }

  Future<int> pendingCount() async {
    final db = await _database;
    final result = await db.rawQuery(
        'SELECT COUNT(*) as c FROM lead_drafts WHERE pending_sync = 1');
    return (result.first['c'] as int?) ?? 0;
  }
}

final leadLocalDb = LeadLocalDb();
