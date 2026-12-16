# Add Leads and Contacts tabs to the bottom navigation shell

## What changed

**Files:**
- `lib/main_shell.dart`
- `lib/features/leads/screens/leads_screen.dart` (new)
- `lib/features/contacts/screens/contacts_screen.dart` (new)

The bottom navigation bar now has four tabs: Home, Leads, Contacts, Profile.
Two new placeholder screens (`LeadsScreen`, `ContactsScreen`) were created with
a "coming soon" empty state. Each is wired into the `TickerMode + Offstage` tab
pattern already used in `MainShell`. Nav label font size reduced from 12 → 11 so
all four labels fit without crowding.

## Access / data impact

None. Both new screens are read-only placeholders; no API calls or data access.

## Verification

Code read and logic verified; app not run. Compilation errors from wrong
`AppColors` names were caught via IDE diagnostics and fixed before staging.

## Known issues or not done yet

Leads and Contacts screens are stubs. Real list views with API integration are
not built yet.
