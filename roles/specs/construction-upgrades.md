# Construction and upgrades

Status: `Proposed`

## Purpose
Define how buildings are built/upgraded, costs, duration, and level limits.

## Confirmed / recorded rules
- Buildings can be upgraded by skilled workers (draft).
- A worker may build or upgrade the same building on consecutive days, but is
  not required to do so (D-85). Two idle days still lose upgrade progress.
- Upgrade gets cheaper/faster with more skilled workers (building efficiency) (draft line 56).
- Adults may work at skill level 1; children become adults at level 10 in any
  skill, including building efficiency (D-77).
- Building max levels: houses max 10 (D-46); gathering/crafting buildings and
  farms max 20 (D-78);
  main building no maximum (draft).
- Gathering/crafting buildings and farms have worker capacity 1 at levels 1–5,
  2 at 6–10, 3 at 11–15, 4 at 16–19 and 5 at level 20 (D-78).
- Crafting workers' actual skill-level gains from D-72 rolls share a counter per
  building. Every five gains trigger one automatic building level, with no
  extra construction time or resource costs; the counter resets. Existing
  building maximum levels still apply. This is distinct from builder upgrades.
- Bricks, rather than raw stone, are required to increase building levels;
  higher-level farm upgrades require fences and farms above level 14 need a
  grinding stone (D-79). Furniture can also raise a house's level (D-80).
- Only buildings that are built should appear on map (UI rule; implies build state exists).

## Open (`TODO(design)`)
- D-07 `blocking`: Worker slots for other building types, upgrade work-days and
  resource costs remain open. House slots by level are decided in D-142.
- Can a level 1 building work during construction/upgrade, or is it paused?
- D-12: Builder contribution and upgrade work-day calculations.
- D-25: Exact ordering when a worker could both gather and build (skill vs house need vs building need).
- Prerequisites and any buildable buildings beyond the types listed in the
  draft and subsequent design proposals.
- Farm construction rules/costs.
- D-72: Interaction with an ongoing builder upgrade or its accumulated
  progress, attribution of building-efficiency work, and counter behavior when
  a building is already at its maximum level.
- D-79/D-80: Exact upgrade material quantities, farm threshold transitions and
  interaction with cost-free D-72 upgrades and furniture upgrades.

## Needed data-contract fields
- Building level (exists).
- `isBuilt` / construction state (proposed).
- Upgrade progress/time remaining (optional/TBD).

## Sources
- `roles/01-game-designer.md`: D-07, D-12, D-25, D-46, D-72, D-85
- `first-draft.md`: lines 54-57, 96-105
