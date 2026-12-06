# Events / log

Status: `Proposed`

## Purpose
Define the player-visible event/history feed.

## Confirmed / recorded rules
- Frontend should have an Events view (tab) in the v1 window.
- Events are display-facing records of things that happened.

## Open (`TODO(design)`)
- Which events are logged (birth, death, level-up, new building, market trade,
  starvation warning, etc.).
- Event text format/language.
- How many days/events to keep.
- Severity/categories for filtering.

## Needed data-contract fields
- The draft contract already includes a `GameEventView` and event kinds; review
  coverage before proposing any contract extension.
- Event timestamp/day, type, message/structured fields.

## Sources
- `roles/04-front-end-developer.md`: window tabs include Events
