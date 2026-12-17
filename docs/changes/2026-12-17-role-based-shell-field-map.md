# Role-based shell: field map for sales/field executive, blank home for tele caller

## What changed

**Files:**
- `lib/features/auth/models/auth_state.dart`
- `lib/main_shell.dart`

`AuthState` now has three role helpers:
- `hasFieldMap` — `true` for `sales_executive` and `field_executive`; gates all GPS/check-in features
- `isFieldStaff` — now delegates to `hasFieldMap` (backward-compatible alias)
- `isTeleCaller` — `true` for `tele_caller`

`MainShell` reads `hasFieldMap` via a single `context.select` and swaps the Home tab:
- `sales_executive` / `field_executive` → `HomeScreen` (check-in button, GPS tracking, live location card)
- `tele_caller` → `_BlankHomeScreen` (green header with greeting + "your leads are in the Leads tab" message; no location or check-in widgets)

The Contacts tab was also removed from the nav bar (it was present in the previous shell but the ContactsScreen was not wired to any real data yet); the shell is now Home / Leads / Profile for all roles.

## Access / data impact

No API changes. No database changes. Role slug comes from `AuthState.roleSlug`, which is populated from `/auth/me` on login — no new backend work needed. The three allowed role slugs are `sales_executive`, `field_executive`, and `tele_caller`.

## Verification

Code-reviewed only. The app was not run against a device. The role check is a simple string comparison on the existing `roleSlug` field, which is already populated and tested in the auth flow.

## Known issues or not done yet

- The location picker button inside `AddLeadScreen` is still shown to tele callers; a future pass could hide it via `hasFieldMap`.
- Sprint 5 GPS foreground service work should guard its start call with `hasFieldMap` before launch.
