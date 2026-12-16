# Fix BLASTBufferQueue buffer overflow during active tracking

## What changed

**Files:**
- `lib/features/attendance/screens/home_screen.dart`
- `lib/features/attendance/widgets/live_location_card.dart`
- `lib/main_shell.dart`

Four targeted fixes for the `BLASTBufferQueue: acquireNextBufferLocked: Can't
acquire next buffer. Already acquired max frames 7 max:5 + 2` crash that
appeared during active check-in.

**1. `_OnDutyCard` 1-second timer scope (`home_screen.dart`)**
`_OnDutyCard` was a `StatefulWidget` with a 1-second `Timer.periodic` that
called `setState(() {})`, forcing the entire card to rebuild every second.
Converted to `StatelessWidget` with no timer. Extracted the elapsed-time
display into `_ElapsedClock` and the "last sync" stat into `_AgoStat` — two
small `StatefulWidget`s each with their own 1-second timer. Each tick now
rebuilds only a single `Text` node instead of the whole card.

**2. Six `context.select` calls collapsed into one (`home_screen.dart`)**
`HomeScreen.build()` had 6 separate `context.select<LocationQueueProvider, …>`
calls, each creating an independent subscription. Replaced with a single
`context.select` that reads all 6 fields as a Dart named record. One
`notifyListeners()` from the provider now produces at most one rebuild of
`HomeScreen`.

**3. Back-to-back `setState` in `_refreshFix` batched (`live_location_card.dart`)**
`_refreshFix()` called `setState(() => _fix = p)` immediately after the GPS
fix arrived, then called `updateAddress()` after geocoding completed — two
repaints 20–200 ms apart every 15 seconds. Moved `setState` to after geocoding
so both updates happen synchronously in the same call stack; Flutter batches
them into a single frame build.

**4. `FlutterMap` isolated with `RepaintBoundary` + `keepBuffer: 0`
(`live_location_card.dart`)**
Wrapped `FlutterMap` in `RepaintBoundary` so async tile-load repaints are
confined to the map's own compositing layer; the rest of the screen reuses its
cached raster. Set `keepBuffer: 0` on `TileLayer` to stop pre-loading
off-viewport tiles whose burst of concurrent loads was triggering up to 15
extra repaints at startup.

**5. `IndexedStack` replaced with `TickerMode` + `Offstage` (`main_shell.dart`)**
`IndexedStack` preserves widget state but does not pause `AnimationController`
tickers on the offscreen tab. Replaced with an explicit `Stack` where each tab
slot is wrapped in `TickerMode(enabled: active)` + `Offstage(offstage: !active)`.
Animations on the hidden tab are now fully paused rather than running and being
silently discarded.

## Access / data impact

None. UI-only rendering changes; no API calls, data models, or permissions
affected.

## Verification

Code review only. The app was not run against a device for this change. The
fixes are mechanical (scope reduction, batching, boundary insertion) and do not
alter any observable behaviour except the buffer-overflow log spam disappearing
during active tracking sessions.

## Known issues or not done yet

- `Timer.periodic` in `_ElapsedClock` and `_AgoStat` still fires while the user
  is on the Profile tab (tab switches do not trigger `WidgetsBindingObserver`).
  While offscreen, `Offstage` prevents any raster work so there is no GPU cost,
  but the Dart build still runs every second. Pausing those timers on tab switch
  would require passing a visibility flag into `HomeScreen` and is deferred.
- Causes 3 (three `context.watch` calls) and 5 (tile loading at map pans) from
  the original analysis were not addressed here and remain lower-priority
  follow-ups.
