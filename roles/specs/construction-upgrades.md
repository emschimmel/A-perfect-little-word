# Construction and upgrades

Status: `Proposed`

## Purpose
Define how buildings are built/upgraded, costs, duration, and level limits.

## Confirmed / recorded rules
- Buildings can be upgraded by skilled workers (draft).
- Upgrade gets cheaper/faster with more skilled workers (building efficiency) (draft line 56).
- Efficiency skill threshold is 5 (draft line 96).
- Building max levels (D-28): houses max 10; gathering/crafting buildings max 20; main building no maximum.
- Only buildings that are built should appear on map (UI rule; implies build state exists).

## Open (`TODO(design)`)
- D-07 `blocking`: Per-level tables for worker slots, upgrade work-days, and resource cost for every building at every level.
- D-15 `v1`: Can a level 1 building work during construction/upgrade, or is it paused?
- D-19 `v1`: Exact ordering when a worker could both gather and build (skill vs house need vs building need).
- Which buildings are buildable in v1 and prerequisites.
- Farm construction rules/costs.

## Needed data-contract fields
- Building level (exists).
- `isBuilt` / construction state (proposed).
- Upgrade progress/time remaining (optional/TBD).

## Sources
- `roles/01-game-designer.md`: D-07, D-15, D-19, D-28
- `first-draft.md`: lines 54-57, 96-105
