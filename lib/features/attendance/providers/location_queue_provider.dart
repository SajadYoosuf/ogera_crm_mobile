import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../core/api_client.dart';
import '../../../core/constants.dart';
import '../data/geo_math.dart';
import '../data/location_point.dart';
import '../data/location_queue_db.dart';
import '../data/location_queue_repository.dart';
import '../data/location_uploader.dart';

/// UI view of the on-device location queue.
///
/// Reads the SQLite queue every 5 s, retries uploads of anything waiting, and
/// keeps the offline flag. The background task writes to the same queue and
/// reports its offline state through [reportBackgroundFlush].
class LocationQueueProvider extends ChangeNotifier {
  static const _refreshEvery = Duration(seconds: 5);
  static const _retryWhenOfflineEvery = Duration(seconds: 30);
  static const _retentionDays = 7;

  LocationQueueRepository? _repo;
  LocationUploader? _uploader;
  Timer? _timer;
  bool _started = false;
  bool _syncing = false;
  bool _disposed = false;

  QueueCounts _counts = const QueueCounts();
  List<LocationPoint> _trail = const []; // oldest first
  List<LocationPoint> _recent = const []; // newest first, 3 items
  double _distanceTodayM = 0;
  int _uploadedToday = 0;
  bool _offline = false;
  DateTime? _lastAttemptAt;

  QueueCounts get counts => _counts;
  List<LocationPoint> get trail => _trail;
  List<LocationPoint> get recent => _recent;
  double get distanceTodayM => _distanceTodayM;
  int get uploadedToday => _uploadedToday;
  bool get offline => _offline;
  bool get syncing => _syncing;

  Future<void> start(String employeeId) async {
    if (_started) return;
    _started = true;

    final repo = LocationQueueRepository(
      await LocationQueueDb.open(employeeId: employeeId),
    );
    _repo = repo;
    _uploader = LocationUploader(
      repo: repo,
      send: postPointSender(
        (path, data) => apiClient.post(path, data: data),
        AppConstants.locationPingPath,
      ),
    );

    await repo.resetStaleSending();
    await repo.purgeFinishedBefore(
      DateTime.now().toUtc().subtract(const Duration(days: _retentionDays)),
    );
    await refresh();
    _timer = Timer.periodic(_refreshEvery, (_) => _onTick());
  }

  Future<void> _onTick() async {
    await refresh();
    if (_counts.waiting == 0) return;
    final last = _lastAttemptAt;
    if (_offline &&
        last != null &&
        DateTime.now().difference(last) < _retryWhenOfflineEvery) {
      return;
    }
    await syncNow();
  }

  /// Uploads everything waiting now. Safe to call from the UI (e.g. "Sync now").
  Future<void> syncNow() async {
    final uploader = _uploader;
    if (uploader == null || _syncing) return;
    _syncing = true;
    _lastAttemptAt = DateTime.now();
    _safeNotify();
    try {
      final result = await uploader.flush();
      _offline = result.offline;
    } catch (_) {
      _offline = true;
    }
    _syncing = false;
    await refresh();
  }

  /// Saves one point at once and uploads it. Used at check-in so the live map
  /// shows the first position without waiting for the first background tick.
  Future<void> recordPoint(double latitude, double longitude) async {
    final repo = _repo;
    if (repo == null) return;
    await repo.add(LocationPoint.pending(
      latitude: latitude,
      longitude: longitude,
      recordedAt: DateTime.now().toUtc(),
    ));
    await refresh();
    syncNow();
  }

  void reportBackgroundFlush({required bool offline}) {
    _offline = offline;
    _lastAttemptAt = DateTime.now();
    refresh();
  }

  Future<void> refresh() async {
    final repo = _repo;
    if (repo == null) return;
    try {
      _counts = await repo.counts();
      final now = DateTime.now();
      final startOfDay = DateTime(now.year, now.month, now.day);
      // Today only. Yesterday's route must never show on the cards.
      final today = await repo.since(startOfDay.toUtc()); // oldest first
      final newTrail = today.length > 40 ? today.sublist(today.length - 40) : today;
      if (_trailDiffers(newTrail)) _trail = newTrail;
      _recent = today.reversed.take(3).toList(); // newest first
      _uploadedToday =
          today.where((p) => p.status == PointStatus.sent).length;
      _distanceTodayM = _pathLengthM(today);
    } catch (_) {
      // Database busy. Keep the last values.
    }
    _safeNotify();
  }

  bool _trailDiffers(List<LocationPoint> next) {
    if (next.length != _trail.length) return true;
    if (next.isEmpty) return false;
    final a = next.last;
    final b = _trail.last;
    return a.id != b.id || a.status != b.status;
  }

  static double _pathLengthM(List<LocationPoint> points) {
    var total = 0.0;
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1];
      final b = points[i];
      total += haversineMeters(a.latitude, a.longitude, b.latitude, b.longitude);
    }
    return total;
  }

  /// Close the current user's DB and reset state so the next login opens its
  /// own per-employee file cleanly. Call this when the user logs out.
  Future<void> reset() async {
    _timer?.cancel();
    _timer = null;
    await _repo?.close();
    _repo = null;
    _uploader = null;
    _started = false;
    _syncing = false;
    _counts = const QueueCounts();
    _trail = const [];
    _recent = const [];
    _distanceTodayM = 0;
    _uploadedToday = 0;
    _offline = false;
    _lastAttemptAt = null;
    _safeNotify();
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
