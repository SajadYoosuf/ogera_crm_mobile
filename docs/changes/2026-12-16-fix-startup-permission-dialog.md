# Fix: remove proactive startup permission dialog

## What changed

**`lib/features/attendance/screens/home_screen.dart`**
- Removed the automatic call to `runStartupPermissionCheck` at app startup (`_bootstrap`). The "Check-in is blocked" dialog was shown 400 ms after every cold start, putting a dark modal scrim over the home screen even when the user had not attempted anything.
- Replaced `_promptForPermission` with `_promptIfAwaitingSettings`. On lifecycle resume, the blocked dialog is now shown only when `awaitingSettingsReturn` is true (user previously tapped "Open Settings") **and** the permission level is still not `full`. If the user granted "Allow all the time" in Settings and returned, the dialog is skipped.
- Added import for `location_permission_state.dart` (needed for the `LocationPermissionLevel.full` guard).

**`lib/features/attendance/services/checkin_permission_flow.dart`**
- Removed the `if (perm.state.awaitingSettingsReturn) return` guard from `runStartupPermissionCheck`. That guard was self-defeating: our call site in `_promptIfAwaitingSettings` only reaches this function when `awaitingSettingsReturn` is true, so the guard would have always short-circuited it. The existing `LocationPermissionLevel.full` guard already covers the "already granted" case.

## Access / data impact

None. UI-only change, no API calls, no data written.

## Verification

Manually reviewed the call graph:
- Cold start: no dialog, no dark background.
- Tap "Slide to check in" with insufficient permission: `runCheckinPermissionFlow` still shows the dialog (unchanged path).
- Tap "Open Settings", grant "Allow all the time", return: `awaitingSettingsReturn` true + `level == full` → dialog skipped.
- Tap "Open Settings", do not grant, return: `awaitingSettingsReturn` true + level not full → dialog shows again.

Not run on device after this change (emulator/physical device test pending).

## Known issues / not done yet

- The pre-existing `use_build_context_synchronously` info warning in `runStartupPermissionCheck` (line ~160) is not addressed here; it is a carry-over from before this change.
