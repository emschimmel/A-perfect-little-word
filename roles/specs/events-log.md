# Events / log

Status: `Proposed`

## Purpose
Define the player-visible event/history feed.

## Confirmed / recorded rules
- Frontend should have an Events view (tab) in the v1 window.
- Events are display-facing records of things that happened.

## Open (`TODO(design)`)
- D-25 `v1`: Which events are logged (birth, death, level-up, new building, market trade, starvation warning, etc.).
- Event text format/language.
- How many days/events to keep.
- Severity/categories for filtering.

## Needed data-contract fields
- Event list in snapshot or separate query model (TBD; current contract may need extension).
- Event timestamp/day, type, message/structured fields.

## Sources
- `roles/01-game-designer.md`: D-25
- `roles/04-front-end-developer.md`: window tabs include Events
