# Sprint 5 — GPS foreground tracking service

## What changed

**New files**
- `lib/features/attendance/services/location_task_handler.dart` — `TaskHandler` that runs in the flutter_foreground_task isolate. Gets position every 15 s, enforces a 50 m movement threshold, POSTs to `/staff/location`, keeps one offline-pending position (no backlog), stops on 401/403 or permission revoked.
- `lib/features/attendance/services/location_tracking_service.dart` — lifecycle wrapper (`start` / `stop`). Defines the `@pragma('vm:entry-point') startLocationCallback()` top-level entrypoint. Passes token + endpoint paths to the task isolate via `FlutterForegroundTask.saveData`.

**Modified files**
- `lib/main.dart` — calls `FlutterForegroundTask.initCommunicationPort()` on startup; import cleaned up.
- `lib/features/attendance/screens/home_screen.dart` — registers `_onTaskData` callback via `FlutterForegroundTask.addTaskDataCallback`; calls `LocationTrackingService.start()` on successful check-in and `LocationTrackingService.stop()` on check-out. Task messages (`pingSent`, `throttled`) forwarded to `AttendanceProvider.markPingSent()` to update the status bar.

## Access / data impact

No schema or API changes. The service POSTs to `POST /staff/location` (existing endpoint) using the existing JWT. Android foreground service notification shown as "Field session active" (low priority).

## Verification

- `flutter analyze --no-fatal-infos` → no issues.
- Build and device test not yet run (requires backend B1 fix and a real Android device or emulator with GPS).

## Known issues / not done yet

- **Backend B1 pending**: `routes/attendance.py` and `routes/staff_locations.py` still use `get_db()` instead of `get_tenant_db()`. End-to-end location pings will return 500 until that is fixed.
- No unit tests for `LocationTaskHandler` yet (requires mocked `FlutterForegroundTask` and `Geolocator`).
- `autoRunOnMyPackageReplaced: true` requires Android 12+ permission; may show a warning on older devices.
