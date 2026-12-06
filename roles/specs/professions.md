# Professions / jobs (proposal)

Status: `Proposed` (D-10, D-25, D-41, D-54)

## Rules
- Workers perform jobs at workplaces (gathering, crafting, hunting, farming, teaching, selling etc.).
- Queen strictness influences assignment (D-54 confirmed; exact algorithm open).
- Job choice should consider skill/learning (D-25/D-10, details open).

## Open (`TODO(design)`)
- Complete profession list.
- Which building/type each profession uses.
- Assignment rules (autonomous vs queen-directed).
- Wage rules per profession.

## Needed data-contract fields
- current job/profession (already in worker snapshot)
- workplace assignment (already in worker/building snapshots)
- optional assignment source/reason (debug/UI later)

## Visual/assignment note (proposed)
- Each villager appears in only one place at a time (walking, working, at market, in school/playground, or inside house). Only jobless villagers walk around during the day.
