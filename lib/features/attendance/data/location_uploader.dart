import 'package:dio/dio.dart';
import 'location_point.dart';
import 'location_queue_repository.dart';

/// What happened when one point was sent.
enum UploadOutcome {
  /// Server accepted it. Safe to delete from the phone's queue.
  sent,

  /// Server refused it (4xx other than auth). Never retried.
  rejected,

  /// No connection, timeout or server error. Retry later.
  offline,

  /// Token is no longer valid. Stop uploading.
  unauthorized,
}

typedef PointSender = Future<UploadOutcome> Function(LocationPoint point);

class FlushResult {
  final int sent;
  final int rejected;
  final bool offline;
  final bool unauthorized;

  const FlushResult({
    this.sent = 0,
    this.rejected = 0,
    this.offline = false,
    this.unauthorized = false,
  });
}

/// Sends the queued points to the server, oldest first.
///
/// Stops at the first network failure and leaves the rest pending, so nothing
/// is skipped and the order is kept. Each point is marked sent as soon as the
/// server accepts it, so a crash never causes a long re-send.
class LocationUploader {
  LocationUploader({required this.repo, required this.send});

  final LocationQueueRepository repo;
  final PointSender send;

  bool _running = false;

  Future<FlushResult> flush({int batchSize = 20, int maxBatches = 5}) async {
    // Guards against re-entry within one isolate.
    if (_running) return const FlushResult();
    _running = true;
    var sent = 0;
    var rejected = 0;
    try {
      for (var round = 0; round < maxBatches; round++) {
        final batch = await repo.claimBatch(batchSize);
        if (batch.isEmpty) break;

        for (var i = 0; i < batch.length; i++) {
          final point = batch[i];
          final id = point.id!;
          final UploadOutcome outcome;
          try {
            outcome = await send(point);
          } catch (_) {
            await _releaseFrom(batch, i);
            return FlushResult(sent: sent, rejected: rejected, offline: true);
          }

          switch (outcome) {
            case UploadOutcome.sent:
              await repo.markSent(id, DateTime.now().toUtc());
              sent++;
            case UploadOutcome.rejected:
              await repo.markRejected(id, 'Server rejected this point');
              rejected++;
            case UploadOutcome.offline:
              await _releaseFrom(batch, i);
              return FlushResult(sent: sent, rejected: rejected, offline: true);
            case UploadOutcome.unauthorized:
              await _releaseFrom(batch, i);
              return FlushResult(
                sent: sent,
                rejected: rejected,
                unauthorized: true,
              );
          }
        }
      }
    } finally {
      _running = false;
    }
    return FlushResult(sent: sent, rejected: rejected);
  }

  Future<void> _releaseFrom(List<LocationPoint> batch, int from) async {
    for (var j = from; j < batch.length; j++) {
      await repo.release(batch[j].id!);
    }
  }
}

/// Builds a sender from a POST function. The function must add the auth header.
PointSender postPointSender(
  Future<Response<dynamic>> Function(String path, Object? data) post,
  String path,
) {
  return (point) async {
    try {
      await post(path, {
        'latitude': point.latitude,
        'longitude': point.longitude,
        'accuracy_m': point.accuracyM,
        // Device time the fix was taken (UTC, ISO 8601). The server keeps this,
        // so a point uploaded late still lands at the right time on the route.
        'recorded_at': point.recordedAt.toUtc().toIso8601String(),
      });
      return UploadOutcome.sent;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 401 || code == 403) return UploadOutcome.unauthorized;
      if (code != null &&
          code >= 400 &&
          code < 500 &&
          code != 408 &&
          code != 429) {
        return UploadOutcome.rejected;
      }
      // No response (offline, timeout), 408, 429 or 5xx: try again later.
      return UploadOutcome.offline;
    }
  };
}

/// Sender for the background isolate, which has its own Dio with the token.
PointSender dioPointSender(Dio dio, String path) =>
    postPointSender((p, data) => dio.post(p, data: data), path);
