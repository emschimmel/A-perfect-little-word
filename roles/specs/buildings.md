# Buildings / workplaces (proposal)

Status: `Proposed` (builds on D-07, D-28, D-31, D-36)

## Rules
- Building types include main building, houses, school, gathering offices, crafting workplaces, markets, farms, etc. (per draft/design).
- Buildings not built yet are not shown on the map (UI rule; game state should also expose built/existing state).
- Main building never collapses (existing).
- School never collapses from disuse; market collapses after 2 unused days (D-31).
- House collapse rule is separate (see `houses.md` / D-36).
- Workplaces have workers/capacity and status.

## UI/data needs (requested)
- Show in Buildings tab: type, level, workers, status, and **how long empty** or **how long in use** (days).

## Open (`TODO(design)`)
- Exact definition of "empty" and "in use" per building type.
- Counter reset rules (when does in-use/empty counter reset).
- Which additional building types are buildable and their prerequisites. The
  starting buildings are recorded in the designer summary / D-28.

## Needed data-contract fields
- `isBuilt` / existence in snapshot
- `emptyDays` / `inUseDays` (or equivalent counters)
- `status` display-ready enum/value
