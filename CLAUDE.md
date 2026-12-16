# CLAUDE.md — ogera_crm_mobile

This file is loaded automatically when working on any file inside `ogera_crm_mobile/`.

## Commit rule

Use the `commit-with-log` skill for every commit. See `.claude/skills/commit-with-log/SKILL.md`.

---

## GPU buffer rule — apply to every new widget and UI change

### How the buffer queue overflows

Android's `BLASTBufferQueue` sits between the Flutter engine and
SurfaceFlinger (the system compositor). The pipeline is:

```
Flutter rasterizes a frame
  → acquires a buffer slot from the queue
  → GPU writes pixels into it
  → posts the buffer to SurfaceFlinger
  → SurfaceFlinger composites and displays it
  → releases the buffer back to the queue
```

The queue has **7 slots (5 + 2)**. A slot is held from the moment Flutter
starts rasterizing until SurfaceFlinger finishes compositing. If Flutter
produces the 8th frame before the 1st has been released, you get:

```
BLASTBufferQueue: acquireNextBufferLocked: Can't acquire next buffer.
Already acquired max frames 7 max:5 + 2
```

This app hit this limit during active tracking. The two ways it happens:

**Rate overflow** — Flutter produces frames faster than SurfaceFlinger can
consume them (e.g. a 1-second timer + GPS update + 3 tile loads all firing
within one 16 ms vsync window, each scheduling an independent rebuild).

**Cost overflow** — each frame takes longer than the display's budget
(16 ms @ 60 Hz) to raster because a repaint is too large or too expensive,
so slots are held longer, backing up the queue.

Both can happen simultaneously. Every rule below prevents one or more of
these mechanisms. **Read this before writing any new widget.**

---

### Cause group A — Frame rate: too many frames scheduled

#### A1. Timer rebuilding a large widget (fixed in this app — do not regress)

```dart
// BAD — entire card repaints every second
class _BigCard extends StatefulWidget { ... }
class _BigCardState extends State<_BigCard> {
  Timer.periodic(Duration(seconds: 1), (_) => setState(() {}));
  // build() contains a map, a list, and three containers
}

// GOOD — only the text node repaints
class _BigCard extends StatelessWidget { ... }   // no timer, no setState
class _ElapsedText extends StatefulWidget { ... } // timer here, one Text
```

Rule: a `Timer.periodic` may only call `setState` from the innermost widget
whose UI actually changes. The parent must be `StatelessWidget`.
Pause timers on app background via `WidgetsBindingObserver`:
`didChangeAppLifecycleState(paused/inactive)` → cancel; `resumed` → restart.

#### A2. Multiple `context.select` or `context.watch` on the same provider

```dart
// BAD — 6 independent subscriptions; one notifyListeners() fires 6 rebuilds
final a = context.select<P, bool>((p) => p.a);
final b = context.select<P, int>((p) => p.b);
// ... 4 more

// GOOD — one subscription; one notifyListeners() fires at most 1 rebuild
final snap = context.select<P, ({bool a, int b, ...})>(
  (p) => (a: p.a, b: p.b, ...),
);
```

Rule: **one `context.select` per provider per `build()` method.** Combine all
needed fields into a single Dart named record. `context.watch` is equivalent
to `context.select` returning the full provider object — only use it if you
genuinely need every field the provider can change.

#### A3. `context.watch` placed too high in the tree

If a `Scaffold` or the root widget calls `context.watch<FrequentProvider>()`,
every location update, every network tick, or every status change rebuilds
the entire widget tree below it, including map layers, lists, cards, overlays.

Rule: push `watch`/`select` calls **as deep as possible** — into the leaf
widget that actually uses the data, not into a parent that only passes it down.

#### A4. Back-to-back `setState` / `notifyListeners()` separated by an `await`

```dart
// BAD — two frames, 50–200 ms apart
setState(() => _fix = p);            // frame 1
final addr = await geocode(p);       // async gap
provider.updateAddress(addr);        // notifyListeners() → frame 2

// GOOD — one frame, both updates in the same synchronous block
final addr = await geocode(p);       // finish async work first
setState(() => _fix = p);            // }
provider.updateAddress(addr);        // } both run before next vsync
```

Rule: complete all async work before touching any state. `setState` and
`notifyListeners()` called synchronously one after another are batched by
Flutter into a single frame build.

#### A5. A provider calling `notifyListeners()` more than once per operation

```dart
// BAD — two rebuilds of all watchers
state = state.copyWith(isLoading: true);
notifyListeners();                   // rebuild 1
final data = await fetch();
state = state.copyWith(isLoading: false, data: data);
notifyListeners();                   // rebuild 2 (fine here — await separated them anyway)

// ALSO BAD — two rebuilds with no await in between
state = state.copyWith(a: 1);
notifyListeners();                   // rebuild 1
state = state.copyWith(b: 2);
notifyListeners();                   // rebuild 2 — these should be one copyWith
```

Rule: batch all synchronous state mutations into a single `copyWith()` call
followed by a single `notifyListeners()`.

#### A6. `AnimationController.repeat()` running on a hidden widget

An animation controller with `repeat()` ticks at display frequency (60–120 Hz)
and calls all its listeners, each of which typically calls `setState`. If the
widget is offscreen (e.g. on a hidden tab) and the ticker is not paused,
Flutter still rasterizes the frame — `Offstage` suppresses *painting* but the
raster pass still happens before Flutter knows the result is invisible.

Rules:
- Use `TickerMode(enabled: active) + Offstage(offstage: !active)` for tab
  navigation (not bare `IndexedStack`). `TickerMode` pauses all tickers.
- Guard `repeat()` in `initState`: only start if the initial state requires it.
  Stop in `didUpdateWidget` when the condition becomes false.
- Always `dispose()` every `AnimationController`.

#### A7. `StreamBuilder` / `ValueListenableBuilder` on a high-frequency source

A GPS stream, a Bluetooth scan, a WebSocket feed, or a timer stream may emit
10–100 events per second. `StreamBuilder` and `ValueListenableBuilder` rebuild
their subtree on **every event** with no deduplication.

```dart
// BAD — rebuilds at GPS emission rate (up to 1 Hz, full location screen subtree)
StreamBuilder<Position>(
  stream: Geolocator.getPositionStream(),
  builder: (_, snap) => LocationCard(position: snap.data),
)

// GOOD — throttle or pull (poll at controlled intervals, like _LiveLocationCard does)
Timer.periodic(Duration(seconds: 15), (_) => _refreshFix());
```

Rules:
- Never bind a `StreamBuilder` to a stream faster than 1 event per second
  unless the rebuilding subtree is behind a `RepaintBoundary` and very cheap.
- Prefer polling at a controlled interval over streaming for GPS and sensor data.
- If you must use a stream, throttle it: `stream.throttleTime(Duration(seconds: 1))`.

#### A8. `GestureDetector.onPanUpdate` / `onScaleUpdate` calling setState on a large widget

Pan and scale callbacks fire at pointer sampling rate (60–120 Hz). Calling
`setState` from them on any widget larger than the draggable knob itself
produces 60–120 rebuilds per second.

```dart
// BAD — entire screen rebuilds on every touch sample
onPanUpdate: (d) => setState(() { _x += d.delta.dx; }),  // in a Scaffold child

// GOOD — only the knob widget rebuilds (see SlideToConfirm in this app)
onHorizontalDragUpdate: (d) => setState(() { _dx += d.delta.dx; }),
// widget is a small GestureDetector wrapping only the slider track
```

Rule: gesture callbacks that call `setState` must live in the smallest possible
`StatefulWidget` that contains only the UI that actually moves.

---

### Cause group B — Frame cost: each frame takes too long

A frame that takes > 16 ms to raster holds its buffer slot for more than one
vsync, backing up the queue even when the frame production rate looks normal.

#### B1. No `RepaintBoundary` around heavy or continuously-repainting widgets

Without a boundary, any `markNeedsPaint()` call propagates up to the nearest
existing boundary (often the root), causing the entire screen to re-raster.
Tile loads, video frames, and animations each trigger this.

Rule: wrap in `RepaintBoundary` any widget that:
- Repaints independently of its surroundings (maps, camera previews, WebViews,
  platform views, canvases that animate or update from a stream)
- Contains network-loaded images that arrive asynchronously
- Animates at display frequency (lottie animations, shimmer effects, progress
  indicators inside cards)

#### B2. `Opacity` animating a complex subtree

`Opacity` with a value that is not exactly `0.0` or `1.0` forces Flutter to
raster the child into an offscreen buffer (save-layer) before blending it.
Animating opacity on a card that contains a map or a list causes a save-layer
allocation + composite on every animation frame.

```dart
// BAD — save-layer on every frame of the fade
AnimatedOpacity(opacity: _visible ? 1.0 : 0.0, child: HeavyCard())

// GOOD — wrap only the card's surface in a RepaintBoundary first,
// or use AnimatedSwitcher which removes the widget at opacity 0
AnimatedSwitcher(
  duration: Duration(milliseconds: 300),
  child: _visible ? HeavyCard() : SizedBox.shrink(),
)
```

Rule: never animate `Opacity` on a widget subtree that itself contains
maps, images, canvases, or lists. Use `AnimatedSwitcher` to add/remove
completely, or animate opacity only on a `RepaintBoundary`-isolated leaf.

#### B3. `BackdropFilter` / `ImageFilter` on large areas

`BackdropFilter` reads back the composited framebuffer and applies a shader.
On a full-screen card it can take 5–15 ms alone, consuming most of the 16 ms
frame budget. Multiple `BackdropFilter` widgets compound linearly.

Rule: do not use `BackdropFilter` on any widget taller than ~100 dp or wider
than ~300 dp without profiling on a mid-range device. Prefer a solid
semi-transparent color (`Colors.white.withOpacity(0.9)`) over a blur effect.

#### B4. `ClipRRect` / `ClipPath` on large subtrees that animate

Clipping forces a save-layer when the clip region changes (animation) or when
the clipped subtree is large. Nested clips compound.

Rule: apply `ClipRRect` only at the outermost container boundary, not inside
animated or frequently-rebuilding subtrees. Use `Container(decoration:
BoxDecoration(borderRadius: ...))` for static rounded corners — it does not
save-layer.

#### B5. `CustomPainter` with expensive drawing commands called too often

A `CustomPainter` that is not `const`, has no `shouldRepaint` guard, or is
called by an animation produces a full canvas redraw on every tick.

```dart
// BAD — repaints every animation frame, drawing 100 circles
class _TrailPainter extends CustomPainter {
  bool shouldRepaint(_) => true;  // always repaint
}

// GOOD — repaint only when the trail actually changed
bool shouldRepaint(_TrailPainter old) => old.points != points;
```

Rule: `shouldRepaint` must do a real equality check — never return `true`
unconditionally. For large point clouds, cache the `Path` object and only
rebuild it when the input list changes (not on every animation frame).

#### B6. `Image.network` without caching inside a frequently-rebuilding widget

Each rebuild of a widget that contains `Image.network` checks whether the
image is cached. If the parent rebuilds frequently (timer, provider) and the
widget is not `const` or keyed, Flutter may decode the image more than once.

Rule: use `cached_network_image` (already a common package) for any network
image. Never put `Image.network` inside a widget that calls `setState` on a
short interval.

---

### Cause group C — Render tree architecture

#### C1. Provider / `InheritedWidget` watched at the wrong level

```
App (watches LocationProvider — rebuilds everything on every GPS update)
└─ Scaffold
   └─ Column
      └─ MapCard      ← only this needs GPS data
      └─ StatsCard    ← rebuilds needlessly
      └─ ProfileCard  ← rebuilds needlessly
```

Rule: `context.watch` / `context.select` belong in the leaf widget that uses
the data, not in the nearest common ancestor that happens to be convenient.

#### C2. `GlobalKey` used unnecessarily

`GlobalKey` prevents Flutter from reusing the render object when the widget
moves in the tree. Overuse (e.g. giving a `GlobalKey` to every list item or
to a widget that is recreated on rebuild) forces full subtree remounts.

Rule: use `GlobalKey` only when you need to call methods on a child's `State`
from outside (e.g. `formKey.currentState!.validate()`). Never use it just to
preserve state — use `AutomaticKeepAliveClientMixin` or `PageStorage` instead.

#### C3. `Stack` with many opaque overlapping layers

Flutter paints all layers in a `Stack`, including fully-covered ones. A `Stack`
with 5 full-screen colored containers paints all 5, multiplying raster cost.

Rule: use `Positioned` widgets carefully. If a layer is fully opaque and covers
all layers below it, the layers below should be removed from the tree entirely,
not just hidden with `Opacity(opacity: 0)` or `Visibility(visible: false)` —
those keep the render objects alive and painted.

#### C4. `MediaQuery.of(context)` / `Theme.of(context)` watched at screen level

`MediaQuery` rebuilds its dependents on every system metric change: keyboard
appear/disappear, screen orientation, text scale factor change, status bar
height change. If a screen-level `build()` reads `MediaQuery.of(context)`,
keyboard appearance during a text field focus rebuilds the entire screen.

```dart
// BAD — entire HomeScreen rebuilds when keyboard appears
Widget build(BuildContext context) {
  final size = MediaQuery.of(context).size;

// GOOD — read only the specific metric, as deep as needed
final padding = MediaQuery.paddingOf(context);   // only padding changes
final size = MediaQuery.sizeOf(context);         // only size changes
```

Rule: use `MediaQuery.sizeOf`, `MediaQuery.paddingOf`, `MediaQuery.viewInsetsOf`
(the specific selectors added in Flutter 3.10) instead of
`MediaQuery.of(context)`. Each subscribes only to the metric it reads.

#### C5. `didUpdateWidget` calling `setState` without an equality guard

If the parent rebuilds frequently (e.g. every location update), `didUpdateWidget`
fires on every parent rebuild. Calling `setState` inside without checking if
the relevant data actually changed produces a child rebuild on every parent
rebuild — cascading rather than isolating the update.

```dart
// BAD — child rebuilds every time parent rebuilds
@override
void didUpdateWidget(covariant MyWidget old) {
  super.didUpdateWidget(old);
  setState(() {}); // unconditional
}

// GOOD — child rebuilds only when its own data changes
@override
void didUpdateWidget(covariant MyWidget old) {
  super.didUpdateWidget(old);
  if (widget.relevantField != old.relevantField) setState(() {});
}
```

#### C6. Synchronous expensive work inside `build()`

`build()` runs on the UI thread. Any work that takes more than ~1 ms inside
`build()` contributes to frame overrun: sorting a large list, iterating a long
trail to build markers, or calling `RegExp.allMatches` on long text.

Rule: pre-compute expensive values outside `build()`. Cache in `initState` /
`didUpdateWidget` / in the provider. `build()` must only assemble widgets from
pre-computed data.

---

### Cause group D — Platform-specific triggers

#### D1. Platform views (WebView, native MapView, camera preview)

Each `PlatformView` has its own buffer queue that competes with Flutter's.
A screen with two platform views has three buffer queues all sharing the same
compositor deadline. This triples buffer pressure under load.

Rule: never put more than one `PlatformView` on the same screen. If you need
a map and a camera preview, one of them must be on a different screen.
Prefer Flutter-native alternatives (`flutter_map` over native MapView,
`flutter_camera` pure-Flutter rendering over `AndroidView`).

#### D2. System keyboard appearance rebuilding a large tree

When a `TextField` gains focus, `MediaQuery.viewInsetsOf` changes (keyboard
height), which rebuilds any ancestor that watched `MediaQuery.of(context)`.
If the nearest `RepaintBoundary` is the root, the entire screen re-rasters.

Rule: wrap content that is not affected by the keyboard (e.g. a map card, a
header) in `RepaintBoundary` so the keyboard-driven rebuild only rasters the
content area that actually moved.

#### D3. Screen rotation / window metric changes on foldables

Orientation change forces a full layout pass. If the app has no `RepaintBoundary`
at screen level, the entire tree re-rasters in one frame, often > 16 ms.

Rule: add a `RepaintBoundary` immediately below the `Scaffold` body on screens
with heavy content (maps, long lists) so the layout change only incurs one
raster of the boundary layer.

---

### Quick decision table

| You are writing… | Required action |
|---|---|
| A widget that shows a ticking clock or elapsed time | Extract to its own tiny `StatefulWidget` with its own timer |
| A widget that reads from a provider | One `context.select` per provider, record of only needed fields |
| A widget with an `AnimationController` | Guard `repeat()`, `dispose()` in `dispose()`, wrap parent in `TickerMode` if on a tab |
| A widget that shows a map, video, camera, or canvas | Wrap in `RepaintBoundary` |
| A widget that animates opacity on a complex child | Use `AnimatedSwitcher` instead |
| A widget that uses `BackdropFilter` | Profile on mid-range device; prefer solid semi-transparent color |
| A widget that reacts to GPS / sensor / WebSocket | Poll at controlled intervals; never stream unbuffered into `StreamBuilder` |
| A `CustomPainter` | `shouldRepaint` must check real equality, never return `true` |
| A tab page in a navigator shell | `TickerMode` + `Offstage`, not `IndexedStack` alone |
| A `GestureDetector` with `onPanUpdate` / `onScaleUpdate` | Put `setState` in the smallest possible `StatefulWidget` |
| A screen-level `build()` that reads `MediaQuery` | Use `MediaQuery.sizeOf` / `paddingOf` / `viewInsetsOf`, not `MediaQuery.of` |
| A `Stack` with overlapping layers | Remove fully-covered layers from the tree; don't hide with `Opacity: 0` |

---

### The two questions to ask before every new widget

1. **How often will this widget's `build()` run?** — trace every `Timer`,
   every provider subscription, every stream, every gesture callback that
   could trigger it. If the answer is "more than once per second", the subtree
   it rebuilds must be small enough that rasterizing it takes < 2 ms.

2. **Will this widget's repaint trigger a repaint outside itself?** — if there
   is no `RepaintBoundary` between this widget and the screen root, the answer
   is yes. Add one if the widget is heavy or repaints independently of its
   siblings.
