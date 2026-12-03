# Android release audit fixes

## What changed

Six performance and reliability issues found during a pre-release audit were fixed
across six files plus a new asset directory.

### lib/core/api_client.dart + lib/features/auth/providers/auth_provider.dart
Added a central 401 interceptor: `ApiClient.onUnauthorized` is a static callback
registered by `AuthProvider` after every successful login/init and cleared at the
top of `logout()`. The interceptor only fires for authenticated requests (ones that
already carry an `Authorization` header) so a wrong-password 401 on the login
endpoint cannot accidentally trigger a logout.

### lib/features/attendance/data/location_queue_db.dart
Enabled SQLite WAL (Write-Ahead Logging) journal mode in both `onOpen` (upgrades
existing databases on first open) and at the top of `_onCreate` (new databases). WAL
allows the foreground-task isolate and the UI isolate to hold concurrent handles to
the same file without blocking each other.

### lib/features/attendance/providers/location_queue_provider.dart
Added `_trailDiffers()` guard in `refresh()`: the trail list reference is replaced
only when the content actually changed (different length or the last item's id/status
changed). This prevents `context.select` subscribers from rebuilding on every 5-second
tick when the user has not moved.

### lib/features/attendance/screens/home_screen.dart
Three changes in one file:

1. **context.select (fix #6)** — replaced `context.watch<LocationQueueProvider>()`
   with six individual `context.select` calls (`qOffline`, `qSyncing`, `qWaiting`,
   `qUploaded`, `qDistance`, `qTrail`). `_buildBody` now takes the same individual
   values instead of the whole provider. The build method no longer rebuilds the
   entire `HomeScreen` on every 5-second queue refresh; it rebuilds only the sub-tree
   whose select value changed.

2. **Remove triple GPS polling (fix #7)** — removed `_addressService`,
   `_addressTimer`, `_startAddressRefresh()`, and `_fetchAddress()` from
   `HomeScreen`. Address lookup now lives exclusively in `LiveLocationCard` (see
   below), co-located with the GPS fix that it needs. Removed geolocator and
   address_service imports from this file.

3. **_OnDutyCard background timer (fix #8)** — `_OnDutyCardState` now implements
   `WidgetsBindingObserver`. The 1-second `setState` timer is cancelled when the app
   goes to `paused` or `inactive` and restarted on `resumed`, so it no longer wakes
   the CPU while the app is backgrounded.

### lib/features/attendance/widgets/live_location_card.dart
Added `AddressService` and `AttendanceProvider` access. After each `_refreshFix`
succeeds, the card reverse-geocodes the fix and calls
`context.read<AttendanceProvider>().updateAddress(...)`. When polling stops (checkout
or permission revoked), it calls `updateAddress(null)`. GPS is no longer polled
separately by both `HomeScreen` and `LiveLocationCard`.

### pubspec.yaml + lib/main.dart + assets/google_fonts/ (fix #10)
Declared `assets/google_fonts/` in `pubspec.yaml`. Added
`GoogleFonts.config.allowRuntimeFetching = false` before `runApp` in `main.dart`.
Downloaded the seven TTF files (Sora 400/600/700, DM Sans 400/500/600/700) from
`https://fonts.gstatic.com/s/a/{hash}.ttf` to `assets/google_fonts/` using the
hashes from `google_fonts 6.3.3`. Fonts are now served from the bundle and never
downloaded at runtime.

## Access / data impact

No schema or API changes. No data is written or deleted.

## Verification

- Files were reviewed for correctness; `flutter analyze` has not been run (no Flutter
  SDK in this environment).
- The app has not been built or run; a full `flutter run --dart-define=API_BASE_URL=...`
  on a device is needed to confirm the GPS/address path and the font bundling.

## Known issues / not done yet

- Critical issue #1 (release signing key) and issue #3 (`usesCleartextTraffic`) were
  documented in the audit but not changed here. Both require manual steps or secrets
  the build environment must supply.
- Issue #2 (R8 minification) was not changed; it is a build configuration
  decision to revisit before the final APK.
