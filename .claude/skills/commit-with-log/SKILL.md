---
name: commit-with-log
description: >
  Use this skill EVERY time the user asks to commit, push, or says "commit this",
  "save this", "git commit", or anything that implies making a git commit.
  This skill enforces writing a change note in docs/changes/ before committing,
  then stages and commits the note together with the code. Never skip the change
  note step, even for small fixes. Works for ogera_crm_backend-leads/,
  ogera_crm_web/, and ogera_crm_mobile/.
---

# commit-with-log

Every commit in this project must include a change note. This is a hard rule —
small fixes included. The only exception is a purely cosmetic change (a typo in
a comment or a whitespace-only edit) where you can commit with a short message
and no note, but you must state explicitly that you are skipping the note and why.

## Step-by-step

### 1 — Find the right repo

Determine which sub-repo the changed files belong to:

| Changed files start with… | Run git from… |
|---|---|
| `ogera_crm_backend-leads/` | `c:\ogera_softwares\ogera_crm\ogera_crm_backend-leads` |
| `ogera_crm_web/` | `c:\ogera_softwares\ogera_crm\ogera_crm_web` |
| `ogera_crm_mobile/` | `c:\ogera_softwares\ogera_crm\ogera_crm_mobile` |

If files span more than one repo, write one change note per repo and make one
commit per repo.

### 2 — Inspect the staged / unstaged diff

Run `git diff HEAD` (and `git diff --cached` if anything is already staged) to
understand exactly what changed. This tells you what to write in the note and
which files to stage.

### 3 — Derive a slug

Pick a short kebab-case slug that names the feature or fix — e.g.
`hide-sync-card-before-checkin`, `fix-provider-notify-during-build`,
`add-lead-status-filter`. If the user named the change, use their words.

### 4 — Create the change note

Today's date in `YYYY-MM-DD` format goes in the filename.

**Path:** `docs/changes/YYYY-MM-DD-<slug>.md`

Use this template exactly:

```markdown
# <Title: one plain sentence>

## What changed

**Files:** list the files that changed, comma-separated or one per line.

Plain-English description of what the code does differently now.

## Access / data impact

Who is affected? Does this change any permissions, API contracts, database
columns, or stored data? If none, write "None."

## Verification

What was run to confirm the change works? Be honest — if you only read the code
and did not run it, say so.

## Known issues or not done yet

Anything left out, broken, or worth watching. If nothing, write "None."
```

### 5 — Stage files

Stage only the files that belong to this change plus the new change note.
Do NOT stage unrelated files (e.g. a local dev IP in constants.dart, .env
files, log files, build artefacts).

```bash
git add <file1> <file2> ... docs/changes/YYYY-MM-DD-<slug>.md
```

Double-check with `git status` that nothing unexpected is staged.

### 6 — Commit

```bash
git commit -m "$(cat <<'EOF'
<type>(scope): <short imperative summary>

<Optional: 1-2 sentences of context if the summary is not self-evident.>

Change note: docs/changes/YYYY-MM-DD-<slug>.md

Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>
EOF
)"
```

**Commit message types:** `feat`, `fix`, `chore`, `refactor`, `docs`, `style`, `test`

**Scope examples:** `mobile`, `backend`, `web`, `mobile/attendance`, `web/leads`

### 7 — Confirm

Print the one-line `git log --oneline -1` output so the user can see the commit
hash and message.

---

## What NOT to stage

- `lib/core/constants.dart` changes that only update a local dev IP/URL
- `.env`, `*.log`, `bg_capture.txt`, `release_*.txt`, `release_logcat.txt`
- Any file in `node_modules/`, `.dart_tool/`, `build/`, `__pycache__/`

If you notice any of these are modified, mention it to the user but do not stage them.

---

## Example

User says: *"commit this"* after fixing a Flutter widget visibility bug.

1. Detect repo: `ogera_crm_mobile/`
2. Diff shows `home_screen.dart` changed — `_SyncCard` now wrapped in `if (isActive)`
3. Slug: `hide-sync-card-before-checkin`
4. Write `docs/changes/2026-12-16-hide-sync-card-before-checkin.md`
5. Stage: `git add lib/features/attendance/screens/home_screen.dart docs/changes/2026-12-16-hide-sync-card-before-checkin.md`
6. Commit with message `fix(mobile): hide sync card when not checked in`
7. Print `git log --oneline -1`
