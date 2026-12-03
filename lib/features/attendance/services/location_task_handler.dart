import 'package:dio/dio.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';
import '../data/geo_math.dart';
import '../data/location_point.dart';
import '../data/location_queue_db.dart';
import '../data/location_queue_repository.dart';
import '../data/location_uploader.dart';

/// Keys used to pass config from main isolate → task isolate.
class _Keys {
  static const token = 'tracking_token';
  static const baseUrl = 'tracking_base_url';
  static const attendancePath = 'tracking_attendance_path';
  static const locationPath = 'tracking_location_path';
}

/// Runs in the flutter_foreground_task isolate.
///
/// Every tick (15 s):
///  1. Confirm location permission is still granted.
///  2. Read a position. Drop it if the accuracy is worse than 100 m.
///  3. Save it to the on-device queue if the device moved at least 50 m since
///     the last saved point. Saving happens whether or not there is a network.
///  4. Upload pending points, oldest first. Stop at the first network failure;
///     the rest stay saved for the next tick.
///
/// Stops itself when the session is closed or the token is rejected.
class LocationTaskHandler extends TaskHandler {
  static const _distanceThresholdM = 50.0;
  static const _maxAccuracyM = 100.0;

  String _attendancePath = '';
  Dio? _dio;
  LocationQueueRepository? _repo;
  LocationUploader? _uploader;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    final token =
        await FlutterForegroundTask.getData<String>(key: _Keys.token) ?? '';
    final baseUrl =
        await FlutterForegroundTask.getData<String>(key: _Keys.baseUrl) ?? '';
    _attendancePath =
        await FlutterForegroundTask.getData<String>(key: _Keys.attendancePath) ??
            '';
    final locationPath =
        await FlutterForegroundTask.getData<String>(key: _Keys.locationPath) ??
            '';

    final dio = Dio(BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 10),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    ));
    _dio = dio;

    final repo = LocationQueueRepository(await LocationQueueDb.open());
    _repo = repo;
    _uploader = LocationUploader(
      repo: repo,
      send: dioPointSender(dio, locationPath),
    );
    await repo.resetStaleSending();

    // Guard: only run if the session is still open.
    if (!await _isSessionOpen()) {
      await FlutterForegroundTask.stopService();
    }
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    _tick();
  }

  @override
  Future<void> onDestroy(DateTime timestamp) async {
    await _repo?.close();
  }

  // ── Core tick ────────────────────────────────────────────────────────────

  Future<void> _tick() async {
    final permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      await FlutterForegroundTask.stopService();
      return;
    }

    final repo = _repo;
    if (repo == null) return;

    Position? pos;
    try {
      pos = await Geolocator.getCurrentPosition(
        locationSettings: AndroidSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: const Duration(seconds: 8),
        ),
      );
    } catch (_) {
      pos = null;
    }

    if (pos != null && pos.accuracy <= _maxAccuracyM) {
      final last = await repo.latest();
      final movedM = last == null
          ? double.infinity
          : haversineMeters(
              last.latitude, last.longitude, pos.latitude, pos.longitude);
      if (movedM >= _distanceThresholdM) {
        await repo.add(LocationPoint.pending(
          latitude: pos.latitude,
          longitude: pos.longitude,
          accuracyM: pos.accuracy,
          recordedAt: DateTime.now().toUtc(),
        ));
      }
    }

    await _flush();
  }

  Future<void> _flush() async {
    final uploader = _uploader;
    if (uploader == null) return;
    try {
      final result = await uploader.flush();
      FlutterForegroundTask.sendDataToMain({
        'flush': {'offline': result.offline},
      });
      if (result.unauthorized) {
        await FlutterForegroundTask.stopService();
      }
    } catch (_) {
      // Database busy or similar. The next tick retries.
    }
  }

  Future<bool> _isSessionOpen() async {
    try {
      final res = await _dio!.get(_attendancePath);
      final data = res.data as Map<String, dynamic>?;
      if (data == null || data['session'] == null) return false;
      final session = data['session'] as Map<String, dynamic>;
      return session['check_out_time'] == null;
    } catch (_) {
      // Offline at startup: assume open. The next tick re-checks nothing
      // here, so the session is verified again on the next start.
      return true;
    }
  }
}
