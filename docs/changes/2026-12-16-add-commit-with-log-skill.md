# Add commit-with-log skill to mobile project

## What changed

**Files:** `.claude/skills/commit-with-log/SKILL.md`

Added a project-scoped Claude Code skill that enforces writing a change note in
`docs/changes/YYYY-MM-DD-<slug>.md` before every git commit. The skill guides
through: detecting the right repo, deriving a slug, writing the note with
standard sections (What changed, Access/data impact, Verification, Known
issues), staging only the relevant files, and committing with the note path in
the message.

## Access / data impact

None. Tooling-only change — no code, API, or data affected.

## Verification

Skill file confirmed present at `.claude/skills/commit-with-log/SKILL.md`.

## Known issues or not done yet

Skill is project-scoped to `ogera_crm_mobile/` only. The same skill would need
to be added separately to `ogera_crm_backend-leads/` and `ogera_crm_web/` if
needed there.
