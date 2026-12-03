import 'package:sqflite/sqflite.dart';
import 'location_point.dart';

/// Counts of stored points by status, plus the last successful upload time.
class QueueCounts {
  final int pending;
  final int sending;
  final int sent;
  final int rejected;
  final DateTime? lastSentAt;

  const QueueCounts({
    this.pending = 0,
    this.sending = 0,
    this.sent = 0,
    this.rejected = 0,
    this.lastSentAt,
  });

  /// Points still to upload (waiting or in flight).
  int get waiting => pending + sending;
}

/// All reads and writes of the on-device location queue.
class LocationQueueRepository {
  LocationQueueRepository(this._db);

  final Database _db;

  static const _table = 'location_points';

  Future<void> close() => _db.close();

  /// Saves a new point. Returns its row id.
  Future<int> add(LocationPoint point) =>
      _db.insert(_table, point.toRow()..['status'] = PointStatus.pending);

  /// The most recently recorded point, whatever its status.
  Future<LocationPoint?> latest() async {
    final rows = await _db.query(
      _table,
      orderBy: 'recorded_at DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : LocationPoint.fromRow(rows.first);
  }

  /// Newest first.
  Future<List<LocationPoint>> recent({int limit = 40}) async {
    final rows = await _db.query(
      _table,
      orderBy: 'recorded_at DESC',
      limit: limit,
    );
    return rows.map(LocationPoint.fromRow).toList();
  }

  /// Oldest first, everything recorded at or after [start] (UTC).
  Future<List<LocationPoint>> since(DateTime start) async {
    final rows = await _db.query(
      _table,
      where: 'recorded_at >= ?',
      whereArgs: [start.toUtc().millisecondsSinceEpoch],
      orderBy: 'recorded_at ASC',
    );
    return rows.map(LocationPoint.fromRow).toList();
  }

  /// Atomically takes up to [limit] pending points, oldest first, and marks
  /// them `sending`. Two isolates can call this safely: a point is only ever
  /// claimed by one of them.
  Future<List<LocationPoint>> claimBatch(int limit) {
    return _db.transaction((txn) async {
      final rows = await txn.query(
        _table,
        where: 'status = ?',
        whereArgs: [PointStatus.pending],
        orderBy: 'recorded_at ASC',
        limit: limit,
      );
      if (rows.isEmpty) return <LocationPoint>[];

      final ids = [for (final r in rows) r['id'] as int];
      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      await txn.rawUpdate(
        'UPDATE $_table SET status = ?, claimed_at = ?, attempts = attempts + 1 '
        'WHERE id IN (${List.filled(ids.length, '?').join(',')})',
        [PointStatus.sending, now, ...ids],
      );

      return [
        for (final r in rows)
          LocationPoint.fromRow(<String, Object?>{
            ...r,
            'status': PointStatus.sending,
            'attempts': (r['attempts'] as int) + 1,
          }),
      ];
    });
  }

  Future<void> markSent(int id, DateTime at) => _db.update(
        _table,
        <String, Object?>{
          'status': PointStatus.sent,
          'sent_at': at.toUtc().millisecondsSinceEpoch,
          'claimed_at': null,
          'last_error': null,
        },
        where: 'id = ?',
        whereArgs: [id],
      );

  /// Gives a claimed point back so it is retried later (network failure).
  Future<void> release(int id, {String? error}) => _db.update(
        _table,
        <String, Object?>{
          'status': PointStatus.pending,
          'claimed_at': null,
          'last_error': error,
        },
        where: 'id = ?',
        whereArgs: [id],
      );

  /// The server refused this point (4xx). It is kept for diagnostics only.
  Future<void> markRejected(int id, String error) => _db.update(
        _table,
        <String, Object?>{
          'status': PointStatus.rejected,
          'claimed_at': null,
          'last_error': error,
        },
        where: 'id = ?',
        whereArgs: [id],
      );

  /// Returns points stuck in `sending` (the app or service died mid-upload)
  /// to `pending`. Only rows claimed longer than [olderThan] ago are touched,
  /// so a live uploader in the other isolate is left alone.
  Future<int> resetStaleSending({
    DateTime? now,
    Duration olderThan = const Duration(minutes: 5),
  }) {
    final cutoff = (now ?? DateTime.now())
        .toUtc()
        .subtract(olderThan)
        .millisecondsSinceEpoch;
    return _db.update(
      _table,
      <String, Object?>{'status': PointStatus.pending, 'claimed_at': null},
      where: 'status = ? AND claimed_at < ?',
      whereArgs: [PointStatus.sending, cutoff],
    );
  }

  /// Deletes sent and rejected points recorded before [cutoff].
  Future<int> purgeFinishedBefore(DateTime cutoff) => _db.delete(
        _table,
        where: "status IN ('sent', 'rejected') AND recorded_at < ?",
        whereArgs: [cutoff.toUtc().millisecondsSinceEpoch],
      );

  Future<QueueCounts> counts() async {
    final rows = await _db.rawQuery(
      'SELECT status, COUNT(*) AS n FROM $_table GROUP BY status',
    );
    final byStatus = <String, int>{
      for (final r in rows) r['status'] as String: r['n'] as int,
    };
    final last = await _db.rawQuery(
      'SELECT MAX(sent_at) AS last_sent FROM $_table WHERE status = ?',
      [PointStatus.sent],
    );
    final lastMs = last.first['last_sent'] as int?;
    return QueueCounts(
      pending: byStatus[PointStatus.pending] ?? 0,
      sending: byStatus[PointStatus.sending] ?? 0,
      sent: byStatus[PointStatus.sent] ?? 0,
      rejected: byStatus[PointStatus.rejected] ?? 0,
      lastSentAt: lastMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(lastMs, isUtc: true),
    );
  }
}
