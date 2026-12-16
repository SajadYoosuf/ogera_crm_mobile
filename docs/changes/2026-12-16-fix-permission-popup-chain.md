# Fix back-to-back permission popups after check-in

## What changed

**Files:**
- `lib/features/attendance/services/location_tracking_service.dart`
- `lib/features/attendance/screens/home_screen.dart`

**`location_tracking_service.dart` — `requestKeepAlivePermissions()`:**
Previously the method chained notification permission then battery-optimization
permission unconditionally. When notification had not been granted yet, the user
saw: location dialog → notification bottom sheet (grants it) → "Let app always
run in background?" battery-optimization dialog immediately after.

Fixed by checking whether notification was already granted before the call. If
notification had to be requested in this call, we return early and skip battery
optimization. The user has already seen enough dialogs (location + notification);
the battery-optimization dialog will fire on the next check-in once notification
is already in place.

**`home_screen.dart` — `_promptIfAwaitingSettings()`:**
On Android 11+, granting background location sends the user to Settings. When
they return, `didChangeAppLifecycleState.resumed` fires a 600 ms delayed
`_promptIfAwaitingSettings()`. At that moment `_checkingIn` is still `true`
(the check-in flow is still awaiting the permission future) but
`awaitingSettingsReturn` is still `true` and `perm.state.level` hasn't updated
yet — causing `_promptIfAwaitingSettings` to fire `runStartupPermissionCheck()`
and show the red "Check-in is blocked" blocking dialog even though the user
just granted the permission.

Fixed by adding `if (_checkingIn) return;` — while the check-in flow is
actively running the prompt is a no-op; the flow itself handles the result.

## Access / data impact

None. No API contracts, database schema, or permissions changed. These are
UI/UX fixes to the Android permission request sequence.

## Verification

Code-reviewed only. The race condition in `_promptIfAwaitingSettings` and the
chained-dialog bug in `requestKeepAlivePermissions` were traced through the
call graph. Not device-tested in this session.

## Known issues or not done yet

- On Android 10 (SDK 29) the user still sees two native location dialogs
  (foreground then "Allow all the time") because Android requires them to be
  requested in separate steps. This is an Android API constraint, not a code
  bug.
- Battery optimization (`requestIgnoreBatteryOptimization`) will silently not
  fire on the first-ever check-in (when notification was not yet granted). It
  will fire on the second check-in. This is an intentional trade-off to avoid
  three consecutive system dialogs.
