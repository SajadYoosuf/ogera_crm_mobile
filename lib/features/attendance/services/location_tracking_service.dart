import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import '../../../core/api_client.dart';
import '../../../core/constants.dart';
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
  /// [canTrackBackground] determines whether background permission is granted.
  static Future<void> start({required bool canTrackBackground}) async {
    _configure();

    // Pass token + endpoints to the task-handler isolate via FlutterForegroundTask
    // shared storage (works across the isolate boundary).
    final token = await apiClient.getToken() ?? '';
    await FlutterForegroundTask.saveData(
        key: _TaskKeys.token, value: token);
    await FlutterForegroundTask.saveData(
        key: _TaskKeys.baseUrl, value: AppConstants.apiBaseUrl);
    await FlutterForegroundTask.saveData(
        key: _TaskKeys.attendancePath, value: AppConstants.attendanceTodayPath);
    await FlutterForegroundTask.saveData(
        key: _TaskKeys.locationPath, value: AppConstants.locationPingPath);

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

  /// Stop tracking. Called on check-out.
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
  static const attendancePath = 'tracking_attendance_path';
  static const locationPath = 'tracking_location_path';
}
