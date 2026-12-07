# Construction and upgrades

Status: `Proposed`

## Purpose
Define how buildings are built/upgraded, costs, duration, and level limits.

## Confirmed / recorded rules
- Buildings can be upgraded by skilled workers (draft).
- A newly constructed building is completed at the end of the workday and
  opens for work the next calendar day; there are no half workdays (D-284).
  Automatic completion also opens it the next calendar day (D-291); exact
  workday-end timing remains open.
- **Funding (D-347, replaces prior D-315/D-321 assignment):** for a **house
  upgrade**, the household pays the coin cost and also pays/provides the
  materials needed for the build. For **constructing a new building**, costs
  come from the queen. For **upgrading a workplace building** (non-house
  building/project), costs come from the queen. Exact coin costs, what "costs"
  includes (coins/materials/both), and source/settlement rules are
  `TODO(design)`.
- A worker may build or upgrade the same building on consecutive days, but is
  not required to do so and may choose a different job the next day
  (D-85/D-346). Two idle days still lose upgrade progress; paid materials
  remain consumed and restarting requires payment again (D-322).
- Builder-led construction and upgrades targeting level `N` use base
  `min(N, 15)` workdays, `10N` wood, `5N` iron and `5N` stone for initial
  construction or bricks for upgrades; initial construction targets level 1
  (D-310/D-311). Consume these materials for the project; starter buildings
  are not charged retroactively.
- Apply the D-268 builder skill modifiers to this base work and materials.
  Represent each base workday by 100 work units; each full workday a builder
  contributes `100 + (s − 1)` units for effective skill `s` in 1–40, summing
  workers. At project start, take the highest effective skill `s` among the
  assigned builders and set each required material quantity to
  `ceil(base quantity × (100 − (s − 1)) / 100)`. The requirement is fixed at
  project start; later skill, tool or assignment changes do not recalculate it.
  Partial-day work remains open; 15 base workdays is not a guaranteed maximum
  elapsed calendar duration. These modifiers do not add costs or time to D-72
  automatic completions.
- Adults may work at skill level 1; children become adults at level 10 in any
  skill, including building efficiency (D-77).
- Building max levels: houses max 10 (D-46); gathering/crafting buildings and
  farms max 20 (D-78);
  main building no maximum (draft).
- Gathering/crafting buildings and farms have worker capacity 1 at levels 1–5,
  2 at 6–10, 3 at 11–15, 4 at 16–19 and 5 at level 20 (D-78).
- Crafting workers' actual skill-level gains from D-72 rolls share a counter per
  building. Every five gains trigger one automatic building level, with no
  extra construction time or resource costs, including bricks; the counter resets. Existing
  building maximum levels still apply. Worker rolls use stable worker-ID order,
  and every actual gain counts until the maximum is reached; a maximum-level
  building has no counter and workers may still gain skills (D-250). This is
  distinct from builder upgrades.
- An automatic upgrade during a builder upgrade completes that upgrade and
  clears its progress; if both complete the same upgrade simultaneously, the
  building gains only one level (D-251). Materials already paid stay consumed;
  no additional materials are charged (D-322).
- A builder's actual D-72 building-efficiency gain counts toward the building
  being constructed or upgraded (D-261). If the fifth gain occurs during
  initial construction, complete the building at level 1 and reset the counter
  without extra construction time or resources (D-262). A builder works on
  one building per day (D-263); interrupted tasks and committed materials
  remain open apart from paid-material treatment on automatic completion
  (D-322).
- If normal and automatic completion of initial construction coincide, finish
  it once at level 1, clear construction progress and reset the skill-gain
  counter; do not add a second level (D-291).
- Bricks, rather than raw stone, are required to increase building levels;
  farm upgrades targeting level 13 or higher require fences and those targeting
  level 15 or higher also require a grinding stone (D-79/D-300). Furniture
  can also raise a house's level (D-80). D-72 automatic crafting-building
  upgrades need no extra materials.
- Each builder-led farm upgrade consumes one fence at target level 13+ and
  one additional grinding stone at 15+; these fixed items are not reduced by
  builder skill (D-313).
- A furniture-driven house upgrade needs no builder time or extra materials.
  If it completes an ongoing builder upgrade of that same house, complete
  once and clear work progress (D-314); already paid materials remain consumed
  (D-322).
- Only buildings that are built should appear on map (UI rule; implies build state exists).

## Open (`TODO(design)`)
- Can a level 1 building work during construction/upgrade, or is it paused?
- D-12: Exact timing, exceptional interruptions and cancellation remain open;
  funding household, base costs and work are decided (D-310/D-311/D-321).
- D-25: Exact ordering when a worker could both gather and build (skill vs house need vs building need).
- Prerequisites and any buildable buildings beyond the types listed in the
  draft and subsequent design proposals.
- Farm construction has no additional animal, seed or land prerequisites
  (D-340); project selection and general map placement remain open.
- D-72/D-314: Extraordinary interrupted tasks and other simultaneous-event
  interactions remain open; paid-material handling for automatic completion
  and two idle days is decided (D-322).

## Needed data-contract fields
- Building level (exists).
- `isBuilt` / construction state (proposed).
- Upgrade progress/time remaining (optional/TBD).

## Sources
- `roles/01-game-designer.md`: D-07, D-12, D-25, D-46, D-72, D-85
- `first-draft.md`: lines 54-57, 96-105
