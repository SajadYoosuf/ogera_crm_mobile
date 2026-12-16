# Use theme font on splash screen instead of inline GoogleFonts call

## What changed

**Files:** `lib/app.dart`

Removed the inline `GoogleFonts.sora(...)` call in `_SplashScreen` and replaced
it with `Theme.of(context).textTheme.displayMedium?.copyWith(color: Colors.white)`.
The theme already declares `displayMedium` as Sora 26 px Bold, so the visual
result is identical. Removed the now-unused `google_fonts` import from the file.

## Access / data impact

None. UI-only change, no data or API contracts affected.

## Verification

Code read and confirmed correct. App not run; change is a one-line style swap
with no logic involved.

## Known issues or not done yet

None.
