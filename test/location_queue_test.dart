import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:ogera_crm_mobile/features/attendance/data/geo_math.dart';
import 'package:ogera_crm_mobile/features/attendance/data/location_point.dart';
import 'package:ogera_crm_mobile/features/attendance/data/location_queue_db.dart';
import 'package:ogera_crm_mobile/features/attendance/data/location_queue_repository.dart';
import 'package:ogera_crm_mobile/features/attendance/data/location_uploader.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

LocationPoint _point(int i, {DateTime? at}) => LocationPoint.pending(
      latitude: 11.0 + i * 0.001,
      longitude: 75.8,
      accuracyM: 8,
      recordedAt: at ?? DateTime.utc(2026, 12, 3, 4, i),
    );

void main() {
  sqfliteFfiInit();

  late LocationQueueRepository repo;

  setUp(() async {
    final db = await LocationQueueDb.open(
      path: inMemoryDatabasePath,
      factory: databaseFactoryFfi,
    );
    repo = LocationQueueRepository(db);
  });

  tearDown(() async {
    await repo.close();
  });

  test('claimBatch returns oldest pending points first and marks them sending',
      () async {
    for (var i = 0; i < 5; i++) {
      await repo.add(_point(i));
    }

    final batch = await repo.claimBatch(3);

    expect(batch.map((p) => p.recordedAt).toList(), [
      DateTime.utc(2026, 12, 3, 4, 0),
      DateTime.utc(2026, 12, 3, 4, 1),
      DateTime.utc(2026, 12, 3, 4, 2),
    ]);
    expect(batch.every((p) => p.status == PointStatus.sending), isTrue);
    expect(batch.every((p) => p.attempts == 1), isTrue);

    final counts = await repo.counts();
    expect(counts.sending, 3);
    expect(counts.pending, 2);
    expect(counts.waiting, 5);
  });

  test('a claimed point is not handed out twice', () async {
    await repo.add(_point(0));
    expect(await repo.claimBatch(10), hasLength(1));
    expect(await repo.claimBatch(10), isEmpty);
  });

  test('markSent removes a point from the waiting count and sets lastSentAt',
      () async {
    await repo.add(_point(0));
    final batch = await repo.claimBatch(1);
    final at = DateTime.utc(2026, 12, 3, 5);

    await repo.markSent(batch.single.id!, at);

    final counts = await repo.counts();
    expect(counts.waiting, 0);
    expect(counts.sent, 1);
    expect(counts.lastSentAt, at);
  });

  test('release puts a point back in the queue for retry', () async {
    await repo.add(_point(0));
    final batch = await repo.claimBatch(1);

    await repo.release(batch.single.id!, error: 'no network');

    final again = await repo.claimBatch(1);
    expect(again, hasLength(1));
    expect(again.single.attempts, 2);
  });

  test('rejected points are never claimed again', () async {
    await repo.add(_point(0));
    final batch = await repo.claimBatch(1);
    await repo.markRejected(batch.single.id!, 'bad payload');

    expect(await repo.claimBatch(10), isEmpty);
    expect((await repo.counts()).rejected, 1);
  });

  test('resetStaleSending only frees claims older than the limit', () async {
    await repo.add(_point(0));
    await repo.add(_point(1));
    final batch = await repo.claimBatch(2);
    expect(batch, hasLength(2));

    // Claimed "now". Checking 1 minute later with a 5-minute limit: untouched.
    final soon = DateTime.now().add(const Duration(minutes: 1));
    expect(await repo.resetStaleSending(now: soon), 0);

    // Checking 10 minutes later: both are stale and return to pending.
    final later = DateTime.now().add(const Duration(minutes: 10));
    expect(await repo.resetStaleSending(now: later), 2);
    expect((await repo.counts()).pending, 2);
  });

  test('purgeFinishedBefore keeps waiting points', () async {
    final old = DateTime.utc(2026, 11, 1);
    await repo.add(_point(0, at: old));
    await repo.add(_point(1, at: old));
    final batch = await repo.claimBatch(1);
    await repo.markSent(batch.single.id!, old);

    final removed =
        await repo.purgeFinishedBefore(DateTime.utc(2026, 11, 20));

    expect(removed, 1);
    expect((await repo.counts()).pending, 1);
  });

  group('LocationUploader', () {
    test('sends in order and marks each point sent', () async {
      for (var i = 0; i < 3; i++) {
        await repo.add(_point(i));
      }
      final seen = <DateTime>[];
      final uploader = LocationUploader(
        repo: repo,
        send: (p) async {
          seen.add(p.recordedAt);
          return UploadOutcome.sent;
        },
      );

      final result = await uploader.flush();

      expect(result.sent, 3);
      expect(result.offline, isFalse);
      expect(seen, [
        DateTime.utc(2026, 12, 3, 4, 0),
        DateTime.utc(2026, 12, 3, 4, 1),
        DateTime.utc(2026, 12, 3, 4, 2),
      ]);
      expect((await repo.counts()).waiting, 0);
    });

    test('stops at the first network failure and keeps the rest pending',
        () async {
      for (var i = 0; i < 4; i++) {
        await repo.add(_point(i));
      }
      var calls = 0;
      final uploader = LocationUploader(
        repo: repo,
        send: (p) async {
          calls++;
          return calls < 3 ? UploadOutcome.sent : UploadOutcome.offline;
        },
      );

      final result = await uploader.flush();

      expect(result.sent, 2);
      expect(result.offline, isTrue);
      final counts = await repo.counts();
      expect(counts.sent, 2);
      expect(counts.pending, 2);
      expect(counts.sending, 0);
    });

    test('a 4xx rejection does not block the points behind it', () async {
      await repo.add(_point(0));
      await repo.add(_point(1));
      var first = true;
      final uploader = LocationUploader(
        repo: repo,
        send: (p) async {
          if (first) {
            first = false;
            return UploadOutcome.rejected;
          }
          return UploadOutcome.sent;
        },
      );

      final result = await uploader.flush();

      expect(result.rejected, 1);
      expect(result.sent, 1);
      final counts = await repo.counts();
      expect(counts.rejected, 1);
      expect(counts.sent, 1);
    });

    test('unauthorized stops the flush and keeps points for later', () async {
      await repo.add(_point(0));
      final uploader = LocationUploader(
        repo: repo,
        send: (_) async => UploadOutcome.unauthorized,
      );

      final result = await uploader.flush();

      expect(result.unauthorized, isTrue);
      expect((await repo.counts()).pending, 1);
    });
  });

  group('per-employee isolation', () {
    test('two employees with separate DB files do not share points', () async {
      // Use real temp files so each employee gets a distinct SQLite file,
      // matching what happens on device (ogera_location_queue_<id>.db).
      final dir = Directory.systemTemp.createTempSync('ogera_queue_test_');
      final pathA = p.join(dir.path, LocationQueueDb.fileNameFor('staff_1'));
      final pathB = p.join(dir.path, LocationQueueDb.fileNameFor('staff_2'));

      final dbA = await LocationQueueDb.open(
        path: pathA,
        factory: databaseFactoryFfi,
      );
      final dbB = await LocationQueueDb.open(
        path: pathB,
        factory: databaseFactoryFfi,
      );
      final repoA = LocationQueueRepository(dbA);
      final repoB = LocationQueueRepository(dbB);

      await repoA.add(_point(0));
      await repoA.add(_point(1));

      // Staff B sees an empty queue — not Staff A's pending points.
      expect((await repoB.counts()).pending, 0);
      expect((await repoA.counts()).pending, 2);

      await repoA.close();
      await repoB.close();
      dir.deleteSync(recursive: true);
    });

    test('fileNameFor produces distinct names per employee', () {
      expect(LocationQueueDb.fileNameFor('42'), 'ogera_location_queue_42.db');
      expect(LocationQueueDb.fileNameFor('99'), 'ogera_location_queue_99.db');
      expect(
        LocationQueueDb.fileNameFor('42') ==
            LocationQueueDb.fileNameFor('99'),
        isFalse,
      );
    });
  });

  test('haversineMeters is about 111 km per degree of latitude', () {
    final d = haversineMeters(11.0, 75.0, 12.0, 75.0);
    expect(d, closeTo(111195, 300));
    expect(haversineMeters(11.0, 75.0, 11.0, 75.0), 0);
  });
}
