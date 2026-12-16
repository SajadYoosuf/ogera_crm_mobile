# Show loading state in home screen footer while session loads

## What changed

**Files:** `lib/features/attendance/screens/home_screen.dart`

Added a `_LoadingFooter` widget that shows a green spinner and "Loading your
session…" text in the `LiveLocationCard` footer slot while `sessionStatus` is
`unknown` (the initial load phase). Previously the footer was `null` during
this period, leaving an empty gap for ~2 seconds before "Start your field day"
appeared — confusing for non-technical users who had no feedback that the app
was doing anything.

The `CircularProgressIndicator` is wrapped in a `RepaintBoundary` so its 60 Hz
animation does not repaint the surrounding card.

## Access / data impact

None.

## Verification

Code read and logic traced. Not run on a device — the change is a pure UI
addition to an existing conditional branch.

## Known issues or not done yet

None.
