import 'package:dio/dio.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/net_log.dart';
import '../data/geo_math.dart';
import '../data/location_point.dart';
import '../data/location_queue_db.dart';
import '../data/location_queue_repository.dart';
import '../data/location_uploader.dart';

/// Keys used to pass config from main isolate → task isolate.
class _Keys {
  static const token = 'tracking_token';
  static const baseUrl = 'tracking_base_url';
  static const locationPath = 'tracking_location_path';
  static const employeeId = 'tracking_employee_id';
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
/// Never stops itself. Only the check-out slider stops the service. When the
/// permission or the token is lost, points wait on the phone until it is back.
class LocationTaskHandler extends TaskHandler {
  static const _distanceThresholdM = 50.0;
  static const _maxAccuracyM = 100.0;
  static const _heartbeatEvery = Duration(seconds: 60);
  static const _activeNotice = 'Field session active';
  static const _noPermissionNotice =
      'Location permission is off. Turn it on to keep sharing.';
  static const _signInNotice = 'Open the app and sign in to upload locations.';

  Dio? _dio;
  String _notice = _activeNotice;
  LocationQueueRepository? _repo;
  LocationUploader? _uploader;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    final token =
        await FlutterForegroundTask.getData<String>(key: _Keys.token) ?? '';
    final baseUrl =
        await FlutterForegroundTask.getData<String>(key: _Keys.baseUrl) ?? '';
    final locationPath =
        await FlutterForegroundTask.getData<String>(key: _Keys.locationPath) ??
        '';
    final employeeId =
        await FlutterForegroundTask.getData<String>(key: _Keys.employeeId);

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
    logNet('bg', 'service started, base=$baseUrl location=$locationPath');

    final LocationQueueRepository repo;
    try {
      // Own native connection: closing the UI's handle (logout) must not
      // close the one this service writes to.
      repo = LocationQueueRepository(
        await LocationQueueDb.open(
          employeeId: employeeId,
          singleInstance: false,
        ),
      );
    } catch (error) {
      logNet('bg', 'startup failed: cannot open location queue: $error');
      rethrow;
    }
    _repo = repo;
    _uploader = LocationUploader(
      repo: repo,
      send: dioPointSender(dio, locationPath),
    );
    await repo.resetStaleSending();
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    _tick().catchError((Object error) {
      logNet('bg', 'tick failed: $error');
    });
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
      logNet('bg', 'GPS skipped: location permission is $permission');
      await _showNotice(_noPermissionNotice);
      await _flush();
      return;
    }

    final repo = _repo;
    if (repo == null) {
      logNet('bg', 'tick skipped: location queue is not ready (startup failed?)');
      return;
    }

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
      // The app saves a new token after every sign-in.
      final token =
          await FlutterForegroundTask.getData<String>(key: _Keys.token);
      if (token != null) {
        _dio?.options.headers['Authorization'] = 'Bearer $token';
      }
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
        'flush': {
          'offline': result.offline,
          'unauthorized': result.unauthorized,
        },
      });
      if (result.unauthorized) {
        logNet('bg', 'token rejected, points are kept until the next sign-in');
        await _showNotice(_signInNotice);
      } else if (result.sent > 0) {
        await _showNotice(_activeNotice);
      }
    } catch (_) {
      // Database busy or similar. The next tick retries.
    }
  }

  Future<void> _showNotice(String text) async {
    if (_notice == text) return;
    _notice = text;
    await FlutterForegroundTask.updateService(notificationText: text);
  }
}
