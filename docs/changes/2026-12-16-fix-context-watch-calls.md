# Replace context.watch with context.select in HomeScreen + expand CLAUDE.md GPU rules

## What changed

**Files:**
- `lib/features/attendance/screens/home_screen.dart`
- `CLAUDE.md`

### home_screen.dart

Replaced three `context.watch` calls in `HomeScreen.build()` with
`context.select` calls that return only the fields the widget actually
uses:

- `context.watch<AuthProvider>()` → `context.select` returning `String? name`
- `context.watch<AttendanceProvider>()` → `context.select` returning a 7-field
  named record `({sessionStatus, checkinForbidden, isLoading, error,
  currentAddress, checkedInAt, lastPingSentAt})`
- `context.watch<LocationPermissionProvider>()` → `context.select` returning
  `({LocationPermissionLevel level, bool hasAnyLocation})`

Updated `_buildBody` parameter signature and all usage sites to use the
record field accessors (`att.sessionStatus`, `perm.level`, etc.).

**Why this matters for the buffer queue:** Each `context.watch` on a provider
that lacks `==` on its state object fires a rebuild on *every*
`notifyListeners()` call, including calls that change fields the widget does
not use. With three such watches, a single GPS update can trigger 3 independent
rebuilds of the entire `HomeScreen` subtree simultaneously.

### CLAUDE.md

Rewrote the GPU buffer overflow section from a 7-point checklist into a
comprehensive reference document that explains *why* the buffer overflows,
then enumerates all known causes grouped by mechanism:

- **Group A** (frame rate): timer scope, multiple selects, watch too high,
  async setState, duplicate notifyListeners, hidden animation repeat,
  StreamBuilder on high-frequency source, gesture callbacks on large widgets
- **Group B** (frame cost): missing RepaintBoundary, animated Opacity,
  BackdropFilter, ClipRRect on animated subtrees, CustomPainter without
  shouldRepaint guard, Image.network in rebuilding widget
- **Group C** (architecture): watch at wrong tree level, unnecessary GlobalKey,
  opaque Stack layers, MediaQuery.of at screen level, didUpdateWidget without
  equality guard, expensive build() work
- **Group D** (platform): multiple PlatformViews, keyboard-triggered rebuild,
  rotation on screens with no RepaintBoundary

Includes a quick decision table and two diagnostic questions to ask before
creating any widget.

## Access / data impact

None. UI-only change; no API contracts, database, or permissions affected.

## Verification

Code read and logic verified. Not run — no Flutter build environment available
in this session. The only changed behaviour is rebuild granularity, which is
safe-direction (fewer rebuilds, never more).

## Known issues or not done yet

- `app.dart` has an unrelated `google_fonts` removal in the splash screen
  that was not staged with this commit — left for a separate commit.
- `constants.dart` has a local dev IP (`192.168.0.106`) that must not be
  committed per project rules.
