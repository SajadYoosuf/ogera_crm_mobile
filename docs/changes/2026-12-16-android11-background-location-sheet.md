# Show red "Go to Settings" sheet on Android 11+ before redirecting for background location

## What changed

**Files:**
- `lib/features/attendance/services/checkin_permission_flow.dart`
- `lib/features/attendance/widgets/permission_sheet.dart`
- `pubspec.yaml`, `pubspec.lock` (added `device_info_plus`)

Added `device_info_plus` package to detect the Android SDK version at runtime.

In `checkin_permission_flow.dart`, Step 2 now branches on Android version:

- **Android 11+ (SDK ≥ 30):** Shows a new red bottom sheet (`showAndroid11BackgroundSheet`)
  that clearly explains "Allow all the time" must be set in Settings, with a red warning
  banner, 4 numbered steps (red circles), and a red "Open Settings" button. Only after the
  user taps that button does the app call `requestBackground()`, which opens Android Settings.
- **Android ≤10:** Calls `requestBackground()` directly — the OS shows a native dialog
  that already includes "Allow all the time" as an option, so no extra sheet is needed.

In both cases, if the user still hasn't granted background permission after the above steps,
the existing "Check-in is blocked" blocking popup is shown as the final fallback.

The new `_Android11BackgroundSheet` widget and `_StepRow` helper are added at the bottom
of `permission_sheet.dart`. The existing `_SettingsStepRow` widget is kept for the other
dialogs already using it.

## Access / data impact

None. No API contracts, permissions stored server-side, or database columns affected.

## Verification

`flutter analyze` on both changed files — no issues. Not run on a physical device;
Android permission dialogs and SDK version detection require a device or emulator to verify.

## Known issues or not done yet

- `_isAndroid11Plus()` creates a new `DeviceInfoPlugin()` instance on every check-in tap.
  This is fast enough in practice but could be cached at app startup if needed.
- The startup permission check (`runStartupPermissionCheck`) does not use this new sheet —
  it still shows the original blocking popup. A follow-up could apply the same branching
  there for consistency.
