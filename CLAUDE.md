# CLAUDE.md — ogera_crm_mobile

This file is loaded automatically when working on any file inside `ogera_crm_mobile/`.

## Commit rule

Use the `commit-with-log` skill for every commit. See `.claude/skills/commit-with-log/SKILL.md`.

---

## GPU buffer rule — apply to every new widget and UI change

Android's `BLASTBufferQueue` allows at most **7 frames in-flight** (5 + 2).
Exceeding this causes `acquireNextBufferLocked` errors and janky rendering.
This app hit the limit during active tracking. **Every new widget must be
written so it cannot contribute to a buffer-queue overflow.**

### Checklist — go through this before writing or reviewing any widget

#### 1. Timer scope
- **Never** call `setState(() {})` from a `Timer.periodic` on a large widget.
  A one-second tick that rebuilds a card, a screen, or anything with a map or
  list inside it stacks frames.
- Extract the time-varying piece into its own tiny `StatefulWidget` with its
  own timer. Only that node rebuilds; the parent is `StatelessWidget`.
- Pause the timer on app background: use `WidgetsBindingObserver` and cancel
  in `didChangeAppLifecycleState(paused/inactive)`.

#### 2. Provider subscriptions
- **Never** call `context.select<SameProvider, T>()` more than once per
  `build()` method on the same provider.
- Combine multiple fields into one Dart record and use a single `context.select`
  that returns the record. Record equality deduplicates rebuilds automatically.
  ```dart
  final q = context.select<MyProvider, ({bool a, int b})>(
    (p) => (a: p.a, b: p.b),
  );
  ```

#### 3. Async setState
- **Never** call `setState` mid-async and then trigger a provider
  `notifyListeners()` a few hundred ms later in the same function.
- Wait for all async work to complete first, then call `setState` and
  `notifyListeners()` synchronously one after the other. Flutter batches
  them into a single frame build.

#### 4. Maps and heavy render layers
- Wrap any `FlutterMap` (or other continuously-repainting widget such as a
  camera preview or WebView) in `RepaintBoundary`. This confines tile-load and
  pan repaints to their own compositing layer; the rest of the screen reuses
  its cached raster.
- Set `keepBuffer: 0` on `TileLayer` to avoid pre-fetching off-viewport tiles
  whose burst of concurrent completions all trigger repaints at once.

#### 5. Tab / page visibility
- **Never** use `IndexedStack` alone for tab navigation. It preserves state
  but does not pause `AnimationController` tickers on hidden tabs.
- Use `TickerMode(enabled: active) + Offstage(offstage: !active)` for each
  tab slot so animations pause when the tab is hidden:
  ```dart
  Widget _tab(int i, Widget child) => TickerMode(
    enabled: _index == i,
    child: Offstage(offstage: _index != i, child: child),
  );
  ```

#### 6. Animation controllers
- Always `dispose()` every `AnimationController`.
- Use `SingleTickerProviderStateMixin` / `TickerProviderStateMixin` — never
  create a ticker outside a `State`.
- Do not `repeat()` an animation unconditionally in `initState`. Guard it:
  only start repeating if the initial condition calls for it, and stop it in
  `didUpdateWidget` when the condition becomes false.

#### 7. Lists and maps with many items
- Do not rebuild a `ListView` or `GridView` from a provider update that
  changes unrelated fields. Use `context.select` to subscribe only to the
  specific slice the list depends on (e.g. the trail list, not the whole
  provider).
- For `MarkerLayer` and `PolylineLayer` inside `FlutterMap`: compute markers
  outside `build()` or cache them when the input list has not changed, to
  avoid recreating the marker list on every timer tick.
