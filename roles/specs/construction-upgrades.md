# Construction and upgrades

Status: `Proposed`

## Purpose
Define how buildings are built/upgraded, costs, duration, and level limits.

## Confirmed / recorded rules
- Buildings can be upgraded by skilled workers (draft).
- Upgrade gets cheaper/faster with more skilled workers (building efficiency) (draft line 56).
- Efficiency skill threshold is 5 (draft line 96).
- Building max levels: houses max 10 (D-46); gathering/crafting buildings max 20;
  main building no maximum (draft).
- Crafting workers' actual skill-level gains from D-72 rolls share a counter per
  building. Every five gains trigger one automatic building level, with no
  extra construction time or resource costs; the counter resets. Existing
  building maximum levels still apply. This is distinct from builder upgrades.
- Only buildings that are built should appear on map (UI rule; implies build state exists).

## Open (`TODO(design)`)
- D-07 `blocking`: Per-level tables for worker slots, upgrade work-days, and resource cost for every building at every level.
- Can a level 1 building work during construction/upgrade, or is it paused?
- D-12: Builder contribution and ambiguous one-day-in-a-row wording.
- D-25: Exact ordering when a worker could both gather and build (skill vs house need vs building need).
- Which buildings are buildable in v1 and prerequisites.
- Farm construction rules/costs.
- D-72: Interaction with an ongoing builder upgrade or its accumulated
  progress, attribution of building-efficiency work, and counter behavior when
  a building is already at its maximum level.

## Needed data-contract fields
- Building level (exists).
- `isBuilt` / construction state (proposed).
- Upgrade progress/time remaining (optional/TBD).

## Sources
- `roles/01-game-designer.md`: D-07, D-12, D-25, D-46, D-72
- `first-draft.md`: lines 54-57, 96-105
