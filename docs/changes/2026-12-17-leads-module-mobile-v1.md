# Leads Module — Mobile v1 (Sales Executive)

**Date:** 2026-12-17  
**Branch:** refactor/backend

## What changed

### New files (11)
- `lib/features/leads/data/lead_model.dart` — `LeadSource`, `LeadStatus`, `LeadBranch`, `LeadModel` (remote), `LeadDraft` (offline)
- `lib/features/leads/data/lead_local_db.dart` — SQLite `lead_drafts` table via sqflite
- `lib/features/leads/data/lead_lookup_cache.dart` — SharedPreferences cache for sources/statuses/branches with 1-hour TTL
- `lib/features/leads/data/lead_remote_api.dart` — Dio-based API calls; `LeadFilters` for list filtering
- `lib/features/leads/data/lead_repository.dart` — offline-first merge; `createOrQueue`; `syncPending` with deferred geocoding
- `lib/features/leads/providers/lead_list_provider.dart` — paginated list, search debounce, filter state, sync trigger
- `lib/features/leads/providers/lead_form_provider.dart` — lookup loading, submit/update with backend error extraction
- `lib/features/leads/widgets/lead_status_chip.dart` — color-coded chip per status slug
- `lib/features/leads/widgets/lead_card.dart` — list card with offline badge
- `lib/features/leads/widgets/lead_filter_sheet.dart` — modal bottom sheet; multi-select status/source + date range
- `lib/features/leads/widgets/location_picker_button.dart` — GPS permission + reverse geocode; deferred when offline

### Modified files
- `lib/features/leads/screens/add_lead_screen.dart` — full Add Lead form; `intl_phone_field` for phone
- `lib/features/leads/screens/lead_detail_screen.dart` — read-only detail + inline edit for status/notes/address
- `lib/features/leads/screens/leads_screen.dart` — replaced stub; list with search, filters, offline banner, FAB
- `lib/app.dart` — registered `LeadListProvider` and `LeadFormProvider` in `MultiProvider`
- `lib/core/constants.dart` — added `leadsPath`, `leadSourcesPath`, `leadStatusesPath`, `branchesPath`
- `pubspec.yaml` — added `intl_phone_field: ^3.2.0`, `shared_preferences: ^2.3.0`

## Bug fixes (same commit)

**Bug 1 — Add Lead screen showed full-screen spinner during lookup loading**  
Removed `CircularProgressIndicator` block. Form is now always visible immediately. Dropdowns swap to `_LoadingDropdown` placeholder while `lookupsLoading` is true; user can fill name/phone while they load.

**Bug 2 — Online submissions incorrectly showed "you are offline" message**  
`LeadRepository._isNetworkFailure()` now checks `e.response != null` first; server errors (4xx/5xx) always have a response so they return false and are rethrown, never queued as offline drafts. Only genuine network failures (connectionError, connectionTimeout, sendTimeout, receiveTimeout with no response) return true.

**Bug 3 — Backend validation errors displayed as generic "Failed" instead of the actual message**  
`LeadFormProvider` now catches `DioException` before the generic `catch`. `_extractDioError()` reads `response.data['detail']` (string or Pydantic list), falls back to status-code messages (409 duplicate phone, 422 invalid input, 403 forbidden), and finally falls back to a generic message. The extracted string is passed through to the SnackBar.

## Access / data impact

- New SQLite database (`lead_drafts` table) created on first launch with the leads screen. No remote schema changes.
- Reads tenant endpoints: `GET /leads`, `GET /lead-sources`, `GET /lead-statuses`, `GET /branches`, `POST /leads`, `PATCH /leads/{id}`.

## Verification

- `flutter analyze lib/features/leads lib/app.dart` — 2 info-level hints (DropdownButtonFormField `value` → future `initialValue` deprecation, v3.33+; harmless under SDK `^3.11.5`), no warnings or errors.
- UI not tested against a running device in this session (no emulator available). Screen logic and provider state machine reviewed manually.

## Known issues / not done

- Voice notes, delete lead, convert to contact — out of scope for v1
- Reverse geocoding uses a placeholder; a real geocoding service or backend endpoint needs to be wired in
- Filter sheet date pickers use `showDatePicker`; locale is system default
