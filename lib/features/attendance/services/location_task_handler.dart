import 'package:dio/dio.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/net_log.dart';
import '../data/geo_math.dart';
import '../data/location_point.dart';
import '../data/location_queue_db.dart';
import '../data/location_queue_repository.dart';
import '../data/location_uploader.dart';
import '../data/today_session.dart';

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
  static const _heartbeatEvery = Duration(seconds: 60);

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
        await FlutterForegroundTask.getData<String>(
          key: _Keys.attendancePath,
        ) ??
        '';
    final locationPath =
        await FlutterForegroundTask.getData<String>(key: _Keys.locationPath) ??
        '';

    final dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 10),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ),
    );
    _dio = dio;
    dio.interceptors.add(NetLogInterceptor('bg'));
    logNet(
      'bg',
      'service started, base=$baseUrl location=$locationPath attendance=$_attendancePath',
    );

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
    } catch (error) {
      logNet('bg', 'GPS error: $error');
      pos = null;
    }

    if (pos == null) {
      logNet('bg', 'GPS: no fix this tick');
    } else if (pos.accuracy > _maxAccuracyM) {
      logNet(
        'bg',
        'GPS: fix dropped, accuracy ${pos.accuracy.toStringAsFixed(0)} m > $_maxAccuracyM m',
      );
    } else {
      final last = await repo.latest();
      final movedM = last == null
          ? double.infinity
          : haversineMeters(
              last.latitude,
              last.longitude,
              pos.latitude,
              pos.longitude,
            );
      logNet(
        'bg',
        'GPS fix lat=${pos.latitude} lng=${pos.longitude} accuracy=${pos.accuracy.toStringAsFixed(0)} m, moved ${movedM.isInfinite ? 'first point' : '${movedM.toStringAsFixed(1)} m'} since last saved',
      );
      // Heartbeat: when stationary, still save one point every 60 s so the
      // server can tell "standing still" from "phone offline".
      final heartbeatDue = last != null &&
          DateTime.now().toUtc().difference(last.recordedAt) >= _heartbeatEvery;
      if (movedM >= _distanceThresholdM || heartbeatDue) {
        await repo.add(
          LocationPoint.pending(
            latitude: pos.latitude,
            longitude: pos.longitude,
            accuracyM: pos.accuracy,
            recordedAt: DateTime.now().toUtc(),
          ),
        );
        logNet(
          'bg',
          movedM >= _distanceThresholdM
              ? 'saved to queue (moved)'
              : 'saved to queue (heartbeat, stationary)',
        );
      } else {
        logNet('bg', 'not saved: moved less than $_distanceThresholdM m, heartbeat not due');
      }
    }

    await _flush();
  }

  Future<void> _flush() async {
    final uploader = _uploader;
    if (uploader == null) return;
    try {
      final result = await uploader.flush();
      if (result.sent +
              result.rejected +
              (result.offline ? 1 : 0) +
              (result.unauthorized ? 1 : 0) >
          0) {
        logNet(
          'bg',
          'upload round: sent=${result.sent} rejected=${result.rejected} offline=${result.offline} unauthorized=${result.unauthorized}',
        );
      }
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
      return parseTodaySession(res.data)?.isOpen ?? false;
    } catch (_) {
      // Offline at startup: assume open. The next tick re-checks nothing
      // here, so the session is verified again on the next start.
      return true;
    }
  }
}
