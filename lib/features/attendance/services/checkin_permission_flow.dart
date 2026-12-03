import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import '../../../core/permissions/location_permission_provider.dart';
import '../../../core/permissions/location_permission_state.dart';
import '../widgets/permission_sheet.dart';

/// Result returned by [runCheckinPermissionFlow].
class CheckinLocationResult {
  final double? latitude;
  final double? longitude;

  /// True if the user has background permission — start the tracking service.
  final bool canTrackInBackground;

  const CheckinLocationResult({
    this.latitude,
    this.longitude,
    required this.canTrackInBackground,
  });

  bool get hasGps => latitude != null && longitude != null;
}

/// Full M0c permission flow, called at the moment the user taps "Check in".
///
/// 1. If foreground not granted → show rationale sheet → request OS dialog.
///    Denied → return null GPS. Never block check-in.
/// 2. Foreground granted → try to get current position.
/// 3. If background not granted → show background rationale sheet.
///    User accepts → openSettings() (Android 11+ redirect).
///    User skips → foreground-only tracking.
///
/// Returns [CheckinLocationResult] in all cases. The caller passes the
/// coordinates (nullable) to POST /attendance/checkin and uses
/// [canTrackInBackground] to decide how to start the tracking service.
Future<CheckinLocationResult> runCheckinPermissionFlow(
    BuildContext context) async {
  final permProvider = context.read<LocationPermissionProvider>();
  var level = permProvider.state.level;

  // ── Step 1: foreground ─────────────────────────────────────────────────
  if (level == LocationPermissionLevel.unknown ||
      level == LocationPermissionLevel.denied) {
    // Show rationale first
    final agreed = await showForegroundPermissionSheet(context);

    if (agreed == true) {
      level = await permProvider.requestForeground();
    }

    if (level == LocationPermissionLevel.denied ||
        level == LocationPermissionLevel.unknown) {
      // User denied — check in without GPS, show snackbar
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Location denied. Check-in recorded without GPS.'),
          ),
        );
      }
      return const CheckinLocationResult(
        canTrackInBackground: false,
      );
    }
  }

  // ── Step 2: get current position ───────────────────────────────────────
  Position? position;
  try {
    position = await Geolocator.getCurrentPosition(
      locationSettings: AndroidSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: const Duration(seconds: 8),
      ),
    );
  } catch (_) {
    // Position failed — still proceed; GPS is best-effort
  }

  // ── Step 3: background permission ─────────────────────────────────────
  if (level == LocationPermissionLevel.foregroundOnly) {
    if (context.mounted) {
      final agreed = await showBackgroundPermissionSheet(context);
      if (agreed == true && context.mounted) {
        level = await permProvider.requestBackground();
        // On Android 11+ requestBackground() opens Settings and returns
        // foregroundOnly until the user grants it. The lifecycle observer
        // in LocationPermissionProvider will update state on resume.
      }
    }
  }

  final canBackground = level == LocationPermissionLevel.full;

  return CheckinLocationResult(
    latitude: position?.latitude,
    longitude: position?.longitude,
    canTrackInBackground: canBackground,
  );
}
