import 'package:flutter/widgets.dart';
import 'location_permission_service.dart';
import 'location_permission_state.dart';

/// Owns the permission state and re-checks it whenever the app comes back
/// to the foreground (e.g. returning from Android Settings).
class LocationPermissionProvider extends ChangeNotifier
    with WidgetsBindingObserver {
  final _service = LocationPermissionService();

  LocationPermissionState _state = const LocationPermissionState();
  LocationPermissionState get state => _state;

  LocationPermissionProvider() {
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Called by the Flutter engine on lifecycle changes.
  @override
  void didChangeAppLifecycleState(AppLifecycleState appState) {
    if (appState == AppLifecycleState.resumed) {
      // User may have just returned from Settings — re-check silently.
      _refresh();
    }
  }

  Future<void> _refresh() async {
    final level = await _service.currentLevel();
    _emit(_state.copyWith(level: level, awaitingSettingsReturn: false));
  }

  void _emit(LocationPermissionState next) {
    _state = next;
    notifyListeners();
  }

  // ── Public API called by the check-in flow ──────────────────────────────

  /// Step 1: request foreground ("while using the app").
  /// Call this on first check-in tap.
  Future<LocationPermissionLevel> requestForeground() async {
    final level = await _service.requestForeground();
    _emit(_state.copyWith(level: level));
    return level;
  }

  /// Step 2: request background ("all the time").
  /// On Android 11+ this redirects to Settings; set [awaitingSettingsReturn]
  /// so the UI can show a "Waiting for you to grant access…" state.
  Future<LocationPermissionLevel> requestBackground() async {
    _emit(_state.copyWith(awaitingSettingsReturn: true));
    final level = await _service.requestBackground();
    _emit(_state.copyWith(level: level, awaitingSettingsReturn: false));
    return level;
  }

  /// Open Settings directly (shown when background is permanently denied).
  Future<void> openSettings() async {
    _emit(_state.copyWith(awaitingSettingsReturn: true));
    await _service.openSettings();
    // _refresh() will fire when the app resumes via didChangeAppLifecycleState
  }
}
