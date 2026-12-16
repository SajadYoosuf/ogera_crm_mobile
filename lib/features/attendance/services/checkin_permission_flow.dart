import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import '../../../core/permissions/location_permission_provider.dart';
import '../../../core/permissions/location_permission_state.dart';
import '../../auth/providers/auth_provider.dart';
import '../widgets/permission_sheet.dart';

Future<bool> _isAndroid11Plus() async {
  if (!Platform.isAndroid) return false;
  final info = await DeviceInfoPlugin().androidInfo;
  return info.version.sdkInt >= 30;
}

/// A check-in is allowed only with a live position and "Allow all the time".
class CheckinLocationResult {
  final double latitude;
  final double longitude;

  const CheckinLocationResult({
    required this.latitude,
    required this.longitude,
  });
}

/// Gate run when the user taps "Check in".
///
/// Returns a position only when location is "Allow all the time" and a fix is
/// available. Returns null in every other case, and the user has been told why:
///   - Foreground not granted: rationale sheet, then the OS dialog. If still
///     not granted, the warning popup.
///   - Only "while using the app": the warning popup, which opens Settings.
///   - Position unavailable: a snackbar asks the user to try again outdoors.
Future<CheckinLocationResult?> runCheckinPermissionFlow(
    BuildContext context) async {
  final perm = context.read<LocationPermissionProvider>();
  final companyName = context.read<AuthProvider>().state.companyName;
  var level = perm.state.level;

  // ── Step 1: foreground ─────────────────────────────────────────────────
  if (!level.hasAnyLocation) {
    final agreed = await showForegroundPermissionSheet(context,
        companyName: companyName);
    if (agreed == true) {
      level = await perm.requestForeground();
    }
    if (!context.mounted) return null;
    if (!level.hasAnyLocation) {
      return _block(context, perm,
          notGrantedAtAll: true, companyName: companyName);
    }
  }

  // ── Step 2: all the time ────────────────────────────────────────────────
  if (level != LocationPermissionLevel.full) {
    if (!context.mounted) return null;

    final android11 = await _isAndroid11Plus();
    if (!context.mounted) return null;

    if (android11) {
      // Android 11+: OS cannot show a native "Allow all the time" dialog —
      // it only redirects to Settings. Show our own red explanation sheet
      // first so the user knows exactly what to do there.
      final proceed = await showAndroid11BackgroundSheet(context,
          companyName: companyName);
      if (!context.mounted) return null;
      if (proceed == true) {
        level = await perm.requestBackground(); // opens Settings
      }
    } else {
      // Android ≤10: the OS shows a native dialog that includes
      // "Allow all the time" — trigger it directly without an extra sheet.
      level = await perm.requestBackground();
    }

    if (!context.mounted) return null;
    if (level != LocationPermissionLevel.full) {
      return _block(context, perm,
          notGrantedAtAll: false, companyName: companyName);
    }
  }

  // ── Step 3: live position ───────────────────────────────────────────────
  Position? position;
  try {
    position = await Geolocator.getCurrentPosition(
      locationSettings: AndroidSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: const Duration(seconds: 8),
      ),
    );
  } catch (_) {
    position = null;
  }

  if (position == null) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              "Couldn't get your location. Move to an open area and try again."),
        ),
      );
    }
    return null;
  }

  return CheckinLocationResult(
    latitude: position.latitude,
    longitude: position.longitude,
  );
}

Future<CheckinLocationResult?> _block(
  BuildContext context,
  LocationPermissionProvider perm, {
  required bool notGrantedAtAll,
  String? companyName,
}) async {
  if (!context.mounted) return null;
  final openSettings = await showAllTheTimeRequiredPopup(
    context,
    notGrantedAtAll: notGrantedAtAll,
    companyName: companyName,
  );
  if (openSettings == true) {
    await perm.requestBackground();
  }
  return null;
}

/// Called at startup (and on foreground resume) to proactively inform the user
/// that background location permission is required. Shows the same blocking
/// dialog as the check-in gate so the user can navigate to Settings immediately.
Future<void> runStartupPermissionCheck(BuildContext context) async {
  if (!context.mounted) return;
  final perm = context.read<LocationPermissionProvider>();
  final companyName = context.read<AuthProvider>().state.companyName;
  final level = perm.state.level;
  // Skip while the initial permission probe is still running, or if already granted.
  if (level == LocationPermissionLevel.unknown) return;
  if (level == LocationPermissionLevel.full) return;

  final openSettings = await showAllTheTimeRequiredPopup(
    context,
    notGrantedAtAll: !level.hasAnyLocation,
    companyName: companyName,
  );
  if (openSettings == true && context.mounted) {
    await perm.requestBackground();
  }
}
