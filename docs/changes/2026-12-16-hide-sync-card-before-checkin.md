# Fix: hide sync card when not checked in

## What changed

**File:** `lib/features/attendance/screens/home_screen.dart`

`_SyncCard` is now wrapped in `if (isActive)` so it only renders while a
session is open (checked in). Before check-in, after check-out, and during
the loading / unknown state the card is not shown.

## Access / data impact

None. UI-only change — no API calls or state logic changed.

## Verification

Visually confirmed: sync card absent on the not-checked-in home screen,
present after check-in.

## Known issues or not done yet

None.
