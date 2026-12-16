# Fix: provider notifyListeners during build crash

## What changed

**Files:** `lib/features/attendance/providers/attendance_provider.dart`,
`lib/features/auth/providers/auth_provider.dart`

Both providers' `_emit()` methods now check `SchedulerBinding.schedulerPhase`
before calling `notifyListeners()`. If Flutter is mid-frame (build / layout /
paint), the notification is deferred via `addPostFrameCallback`. Outside a
frame it fires immediately as before.

## Access / data impact

None. Pure timing fix — no state shape, API call, or permission logic changed.

## Verification

Reproduced the crash by running the app on a device that could reach the local
backend. Both `/auth/me` and `/attendance/today` returned 200 at the same time,
triggering the race. After the fix, the app started without throwing
"setState() or markNeedsBuild() called during build."

## Known issues or not done yet

The same guard should be applied to any other `ChangeNotifier` providers that
do async work and are watched by the same screen (e.g. `LocationQueueProvider`,
`LocationPermissionProvider`) if the same crash reappears on those providers.
