import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';

/// Keys used to pass config from main isolate → task isolate.
class _Keys {
  static const token = 'tracking_token';
  static const baseUrl = 'tracking_base_url';
  static const attendancePath = 'tracking_attendance_path';
  static const locationPath = 'tracking_location_path';
}

/// Runs in the flutter_foreground_task isolate.
///
/// Responsibilities:
///  - Verify the session is still open before tracking starts.
///  - Every repeat event: get position, check ≥ 50 m from last sent point.
///  - POST /staff/location when threshold crossed; handle throttled: true silently.
///  - Offline: keep only the most-recent pending position, send on next online event.
///  - If location permission removed mid-session: stop quietly.
///  - If session closed (checkout): stop service.
class LocationTaskHandler extends TaskHandler {
  static const _distanceThreshold = 50.0; // metres

  late final Dio _dio;
  String _token = '';
  String _baseUrl = '';
  String _attendancePath = '';
  String _locationPath = '';

  // Last successfully sent position
  double? _lastSentLat;
  double? _lastSentLng;

  // Pending position to send when back online
  double? _pendingLat;
  double? _pendingLng;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    _token = await FlutterForegroundTask.getData<String>(key: _Keys.token) ?? '';
    _baseUrl = await FlutterForegroundTask.getData<String>(key: _Keys.baseUrl) ?? '';
    _attendancePath =
        await FlutterForegroundTask.getData<String>(key: _Keys.attendancePath) ?? '';
    _locationPath =
        await FlutterForegroundTask.getData<String>(key: _Keys.locationPath) ?? '';

    _dio = Dio(BaseOptions(
      baseUrl: _baseUrl,
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 10),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_token',
      },
    ));

    // Guard: only run if the session is still open.
    final open = await _isSessionOpen();
    if (!open) {
      await FlutterForegroundTask.stopService();
    }
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    _tick();
  }

  @override
  Future<void> onDestroy(DateTime timestamp) async {
    // Nothing to clean up — Dio and position state are in-memory only.
  }

  // ── Core tick ────────────────────────────────────────────────────────────

  Future<void> _tick() async {
    // 1. Confirm permission still granted.
    final permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      // Permission removed mid-session — stop quietly.
      await FlutterForegroundTask.stopService();
      return;
    }

    // 2. Get current position (balanced accuracy, 8s timeout).
    Position? pos;
    try {
      pos = await Geolocator.getCurrentPosition(
        locationSettings: AndroidSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: const Duration(seconds: 8),
        ),
      );
    } catch (_) {
      // Position unavailable this tick — try to flush the pending ping.
      await _flushPending();
      return;
    }

    // 3. Check 50 m threshold from last sent point.
    if (_lastSentLat != null && _lastSentLng != null) {
      final dist = Geolocator.distanceBetween(
        _lastSentLat!,
        _lastSentLng!,
        pos.latitude,
        pos.longitude,
      );
      if (dist < _distanceThreshold) {
        // Hasn't moved enough — flush any pending but don't add a new ping.
        await _flushPending();
        return;
      }
    }

    // 4. Device has moved enough — try to send.
    final sent = await _sendPing(pos.latitude, pos.longitude);
    if (sent) {
      _lastSentLat = pos.latitude;
      _lastSentLng = pos.longitude;
      _pendingLat = null;
      _pendingLng = null;
    } else {
      // Offline — keep only this position (no backlog per M3 spec).
      _pendingLat = pos.latitude;
      _pendingLng = pos.longitude;
    }
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  Future<void> _flushPending() async {
    if (_pendingLat == null || _pendingLng == null) return;
    final sent = await _sendPing(_pendingLat!, _pendingLng!);
    if (sent) {
      _lastSentLat = _pendingLat;
      _lastSentLng = _pendingLng;
      _pendingLat = null;
      _pendingLng = null;
    }
  }

  /// Returns true when the ping was accepted (200) or throttled (200 + throttled flag).
  /// Returns false on network errors — caller should retain position for retry.
  Future<bool> _sendPing(double lat, double lng) async {
    try {
      final res = await _dio.post(
        _locationPath,
        data: jsonEncode({'latitude': lat, 'longitude': lng}),
      );
      // throttled: true means the server accepted but won't store it yet.
      // We treat it as sent so we still advance the last-sent baseline.
      final throttled = (res.data as Map<String, dynamic>?)?['throttled'] == true;
      if (throttled) {
        // Notify the main isolate so the status bar can show "Throttled".
        FlutterForegroundTask.sendDataToMain({'throttled': true});
      } else {
        FlutterForegroundTask.sendDataToMain({'pingSent': true});
      }
      return true;
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.unknown ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        // Offline — caller will retry.
        return false;
      }
      if (e.response?.statusCode == 401 || e.response?.statusCode == 403) {
        // Token expired or session ended server-side — stop tracking.
        await FlutterForegroundTask.stopService();
      }
      return false;
    }
  }

  Future<bool> _isSessionOpen() async {
    try {
      final res = await _dio.get(_attendancePath);
      final data = res.data as Map<String, dynamic>?;
      if (data == null || data['session'] == null) return false;
      final session = data['session'] as Map<String, dynamic>;
      return session['check_out_time'] == null;
    } catch (_) {
      // On error (offline at startup) assume open — the next tick will re-verify.
      return true;
    }
  }
}
