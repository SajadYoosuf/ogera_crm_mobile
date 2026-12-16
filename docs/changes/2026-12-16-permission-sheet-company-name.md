# Permission sheet — dynamic company name

## What changed

- `lib/features/attendance/widgets/permission_sheet.dart` — `showForegroundPermissionSheet` and `showAllTheTimeRequiredPopup` now accept an optional `companyName` parameter. All user-visible strings that previously said "Ogera" now use that value, falling back to `'Ogera'` when it is null. `_SheetConfig` gains an `appName` field used by the background step row ("Return to … — it will update automatically").
- `lib/features/attendance/services/checkin_permission_flow.dart` — `runCheckinPermissionFlow` and `runStartupPermissionCheck` read `companyName` from `AuthProvider` and forward it to both sheet functions. The internal `_block` helper also accepts and forwards it.

## Access / data impact

None. Display text only; no data, permissions logic, or API calls changed.

## Verification

Built and reviewed in-editor. No runtime test was run; the dialogs appear only when location permission is missing, so manual testing requires revoking location access on-device.

## Known issues or not done yet

The foreground OS system dialog (shown by `perm.requestForeground()`) still shows the app name as configured in the Android/iOS manifest, not the tenant company name — that is controlled by the OS and cannot be changed at runtime.
