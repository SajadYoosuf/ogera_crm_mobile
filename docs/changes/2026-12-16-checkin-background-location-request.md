# Request background location immediately after foreground is granted on check-in

## What changed

**Files:** `lib/features/attendance/services/checkin_permission_flow.dart`

Previously, Step 2 of `runCheckinPermissionFlow` went straight to the "Check-in
is blocked" popup whenever the permission level was `foregroundOnly`. The user
had to read the popup, tap "Open Settings", navigate manually, and return before
background location could be granted.

Now, after the user grants foreground permission ("While using the app"), the
flow immediately calls `perm.requestBackground()` before showing any blocking
popup. The OS handles the rest:
- **Android 10 and below** — shows a native dialog that includes "Allow all the
  time" as an option.
- **Android 11+** — opens the app's Settings location screen directly, where the
  user can tap "Allow all the time".

The blocking popup is still shown if the user dismisses Settings or denies
background permission, so the fallback path is unchanged.

## Access / data impact

None. No API contracts, permissions stored server-side, or database columns are
affected. Only the client-side permission request sequence changed.

## Verification

Code read and logic traced. Not run on a device — Android permission dialogs
require a physical or emulated device to verify the OS behaviour.

## Known issues or not done yet

On Android 11+ the Settings redirect happens without any in-app explanation
shown immediately before it (the foreground sheet copy mentions "while you use
the app" only). Users may be briefly surprised when Settings opens. A follow-up
could add a brief rationale line to the foreground sheet explaining that
background access will also be needed.
