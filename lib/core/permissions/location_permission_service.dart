import 'package:permission_handler/permission_handler.dart';
import 'location_permission_state.dart';

/// Pure service — no Flutter state, no ChangeNotifier.
/// Call from LocationPermissionProvider which owns the UI lifecycle.
class LocationPermissionService {
  /// Read the current grant level without requesting anything.
  Future<LocationPermissionLevel> currentLevel() async {
    final foreground = await Permission.locationWhenInUse.status;
    if (!foreground.isGranted) {
      return LocationPermissionLevel.denied;
    }

    final background = await Permission.locationAlways.status;
    if (background.isGranted) {
      return LocationPermissionLevel.full;
    }

    return LocationPermissionLevel.foregroundOnly;
  }

  /// Request ACCESS_FINE_LOCATION ("while using the app").
  /// Returns the resulting level.
  Future<LocationPermissionLevel> requestForeground() async {
    final status = await Permission.locationWhenInUse.request();
    if (status.isGranted) {
      // Check if background was already granted (e.g. prior install)
      final bg = await Permission.locationAlways.status;
      return bg.isGranted
          ? LocationPermissionLevel.full
          : LocationPermissionLevel.foregroundOnly;
    }
    return LocationPermissionLevel.denied;
  }

  /// Request ACCESS_BACKGROUND_LOCATION ("all the time").
  ///
  /// On Android 11+ the system redirects to Settings instead of showing a
  /// dialog. This method still calls .request() — permission_handler handles
  /// the redirect — and returns whatever the OS resolves.
  Future<LocationPermissionLevel> requestBackground() async {
    final status = await Permission.locationAlways.request();
    if (status.isGranted) return LocationPermissionLevel.full;
    // User didn't grant yet (may still be in Settings)
    return LocationPermissionLevel.foregroundOnly;
  }

  /// Open app settings so the user can grant background manually.
  Future<void> openSettings() => openAppSettings();
}
