import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import '../../../core/api_client.dart';
import '../../../core/constants.dart';
import '../../../core/permissions/location_permission_service.dart';
import '../../../core/permissions/location_permission_state.dart';
import 'location_task_handler.dart';

/// Top-level entrypoint for the foreground-task isolate.
/// Must be top-level and annotated so the AOT compiler keeps it.
@pragma('vm:entry-point')
void startLocationCallback() {
  FlutterForegroundTask.setTaskHandler(LocationTaskHandler());
}

/// Manages the GPS foreground service lifecycle.
/// Call [start] after a successful check-in, [stop] after check-out.
class LocationTrackingService {
  static const int _serviceId = 1001;

  static void _configure() {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'ogera_location_channel',
        channelName: 'Field session',
        channelDescription: 'Ogera CRM live location tracking.',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: false,
        playSound: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        // Poll every 15 s — balanced battery vs. freshness.
        eventAction: ForegroundTaskEventAction.repeat(15000),
        autoRunOnBoot: true,
        autoRunOnMyPackageReplaced: true,
        allowWakeLock: true,
        allowWifiLock: false,
      ),
    );
  }

  /// Start tracking. Must be called after a successful check-in.
  /// [employeeId] scopes the on-device queue to this staff member.
  ///
  /// Does nothing without "Allow all the time": Android 14+ throws when a
  /// location service starts without it. The permission is read live because
  /// the UI's copy can lag behind a return from Settings.
  static Future<void> start({required String employeeId}) async {
    if (await LocationPermissionService().currentLevel() !=
        LocationPermissionLevel.full) {
      return;
    }
    _configure();

    // Pass token + endpoints to the task-handler isolate via FlutterForegroundTask
    // shared storage (works across the isolate boundary).
    final token = await apiClient.getToken() ?? '';
    await FlutterForegroundTask.saveData(
        key: _TaskKeys.token, value: token);
    await FlutterForegroundTask.saveData(
        key: _TaskKeys.baseUrl, value: AppConstants.apiBaseUrl);
    await FlutterForegroundTask.saveData(
        key: _TaskKeys.locationPath, value: AppConstants.locationPingPath);
    await FlutterForegroundTask.saveData(
        key: _TaskKeys.employeeId, value: employeeId);

    if (await FlutterForegroundTask.isRunningService) {
      // Restart with fresh config (e.g. new token after re-login).
      await FlutterForegroundTask.restartService();
      return;
    }

    await FlutterForegroundTask.startService(
      serviceId: _serviceId,
      notificationTitle: 'Ogera CRM',
      notificationText: 'Field session active',
      callback: startLocationCallback,
    );
  }

  /// True while the service is sharing [employeeId]'s location.
  static Future<bool> isRunningFor(String employeeId) async {
    if (!await FlutterForegroundTask.isRunningService) return false;
    final owner =
        await FlutterForegroundTask.getData<String>(key: _TaskKeys.employeeId);
    return owner == employeeId;
  }

  /// Hands the running service the current token (it changes on sign-in).
  static Future<void> refreshToken(String employeeId) async {
    if (!await isRunningFor(employeeId)) return;
    final token = await apiClient.getToken();
    if (token == null) return;
    await FlutterForegroundTask.saveData(key: _TaskKeys.token, value: token);
  }

  /// Asks Android to show the tracking notification and to leave the service
  /// alone when the app is closed. Refusing either one does not block check-in.
  ///
  /// Battery optimization is skipped when notification permission was just
  /// requested in this call. The user has already seen a location dialog and
  /// a notification dialog; a third immediate system popup is disorienting.
  /// Battery optimization will fire on the next check-in once notification is
  /// already in place.
  static Future<void> requestKeepAlivePermissions() async {
    final hadNotification =
        await FlutterForegroundTask.checkNotificationPermission() ==
            NotificationPermission.granted;
    if (!hadNotification) {
      await FlutterForegroundTask.requestNotificationPermission();
      // Skip battery optimisation this time — don't chain a third dialog.
      return;
    }
    if (!await FlutterForegroundTask.isIgnoringBatteryOptimizations) {
      await FlutterForegroundTask.requestIgnoreBatteryOptimization();
    }
  }

  /// Stop tracking. Called only from the check-out slider.
  static Future<void> stop() async {
    if (await FlutterForegroundTask.isRunningService) {
      await FlutterForegroundTask.stopService();
    }
  }

  static Future<bool> get isRunning => FlutterForegroundTask.isRunningService;
}

// Mirror the task handler's key constants (avoids a circular import).
class _TaskKeys {
  static const token = 'tracking_token';
  static const baseUrl = 'tracking_base_url';
  static const locationPath = 'tracking_location_path';
  static const employeeId = 'tracking_employee_id';
}
