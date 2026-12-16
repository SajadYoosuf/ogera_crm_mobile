# Fix permission popup colour and Settings redirect

## What changed

**Files:**
- `lib/features/attendance/widgets/permission_sheet.dart`
- `lib/features/attendance/services/checkin_permission_flow.dart`

`showAllTheTimeRequiredPopup`: header banner background was `AppColors.accentGreen`; changed to `const Color(0xFFD32F2F)` (red) so the "Check-in is blocked" warning matches its urgency.

`_block()` in the check-in permission flow: "Open Settings" previously called `perm.requestBackground()` → `Permission.locationAlways.request()`. On a second attempt the OS silently ignores this call. Changed to `perm.openSettings()` → `openAppSettings()`, which always opens the app's settings page reliably.

## Access / data impact

None. UI-only change; no API, database, or permission logic altered.

## Verification

Code-reviewed only; not run on device. Changes are confined to two lines with no logic branching.

## Known issues or not done yet

None.
