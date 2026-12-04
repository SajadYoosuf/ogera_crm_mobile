# Location sharing continues until the check-out slider

## What changed

Rule: after check-in, location sharing continues when the app is minimised or
closed. Only the check-out slider stops it.

- `location_task_handler.dart`: the service no longer stops itself. The session
  check at service start is removed. Without location permission it skips GPS and
  shows a notice in the notification. When the token is rejected it keeps saving
  points on the phone and reads the new token after the next sign-in. It opens its
  own SQLite connection so that logout cannot close it.
- `location_tracking_service.dart`: asks for the notification permission and the
  battery optimisation exemption after check-in. Passes a fresh token to a running
  service.
- `home_screen.dart`, `attendance_provider.dart`: if the server shows no open
  session but sharing is still on, a check-out slider is shown so it can be
  stopped. Check-out also stops sharing when the server answers that there is no
  open session. The unused "close yesterday's session" step is removed.
- `AndroidManifest.xml`: `POST_NOTIFICATIONS`,
  `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`.
- `profile_screen.dart`: the logout warning says sharing continues.

### Permission guard and recovery screen

- `location_tracking_service.dart`: `start` reads the permission live and does
  nothing without "Allow all the time".
- New `sharing_stopped_view.dart`: while checked in without that permission, the
  home content is replaced by "Location sharing stopped", an "Open Settings"
  button and the check-out slider. The "Check-in is blocked" popup is no longer
  shown to a user who is on duty.
- The guard covers starts made by the app only. Restarts made by the tracking
  plugin (after a kill or reboot) are native and not guarded; on Android 14+ they
  may crash without location permission. Not tested on a device.
- If the app is reopened offline, the session state is unknown, so the existing
  retry card is shown instead.

## Access / data impact

No API or schema change. Location is now shared after logout, after midnight and
after token expiry until the user checks out. `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`
is restricted by Google Play policy and may need a justification at review.

## Verification

- `flutter analyze`: 7 info messages, no errors or warnings.
- `flutter test`: 22 passed, 3 of them for the recovery screen. No test covers the
  foreground service or the home screen wiring.
- `flutter build apk --debug`: failed once after the last edit (error output was
  not captured), then succeeded on an immediate rerun.
- Not run on a device. Closing from recents, reboot, permission off and token
  expiry are unverified.

## Known issues / not done yet

- Android does not allow an app to continue after Force stop or power off.
  Sharing resumes when the app is opened again (or after reboot).
- Some phone makers (Xiaomi, Oppo, Vivo, Samsung) also need auto-start or
  unrestricted battery set by hand.
- Backend: `/attendance/today` and `/attendance/checkout` only see today's record.
  A session not checked out before midnight stays open on the server.
- Points uploaded after a token expires wait until the next sign-in. Tokens last
  5 days by default.
- If a second employee signs in on the same phone and does not check in, the first
  employee's sharing continues.
- iOS background tracking is not covered.
