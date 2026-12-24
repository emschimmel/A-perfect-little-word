# Construction and upgrades

Status: `Decided`

## Purpose
Define how buildings are built/upgraded, costs, duration, and level limits.

## Confirmed / recorded rules
- Different buildings, including multiple new buildings and house upgrades,
  may have projects underway concurrently. A building may have at most one
  upgrade project, with multiple builders permitted (D-780).
- Buildings can be upgraded by skilled workers (draft). Scarce wood goes to
  the person's own household upgrade before village construction (D-415);
  household and queen stocks remain separate under D-347.
- A newly constructed building is completed at the end of the workday and
  opens for work the next calendar day; there are no half workdays (D-284).
  Automatic completion also opens it the next calendar day (D-291); only
  whole workdays count (D-386).
- **Funding (D-347, replaces prior D-315/D-321 assignment):** for a **house
  upgrade**, the household pays the coin cost and also pays/provides the
  materials needed for the build. For **constructing a new building**, costs
  come from the queen. For **upgrading a workplace building** (non-house
  building/project), costs come from the queen. Exact coin costs, what "costs"
  includes (coins/materials/both), and source/settlement rules are
  settled by D-386.
- A worker may build or upgrade the same building on consecutive days, but is
  not required to do so and may choose a different job the next day
  (D-85/D-346). Two idle days still lose upgrade progress; paid materials
  remain consumed and restarting requires payment again (D-322).
- An additional school or workplace needed because a destination remains
  unreachable despite earlier breakfast may be built alongside other projects
  (D-721/D-780). Place it as close as possible to the first
  household concerned, subject to the other placement rules (D-722).
  Keep the existing food, housing and work priorities; after those, school and
  workplace demand are equal (D-723).
- Builder-led construction and upgrades targeting level `N` use base
  `min(N, 15)` workdays, `10N` wood, `5N` iron and `5N` stone for initial
  construction or bricks for upgrades; initial construction targets level 1
  (D-310/D-311). Exception D-520: house upgrades to levels 2 and 3 need
  wood only; existing committed projects retain their fixed requirements.
  Consume these materials for the project; starter buildings
  are not charged retroactively.
- Apply the D-268 builder skill modifiers to this base work and materials.
  Represent each base workday by 100 work units; each full workday a builder
  contributes `100 + (s − 1)` units for effective skill `s` in 1–40, summing
  workers. At project start, take the highest effective skill `s` among the
  assigned builders and set each required material quantity to
  `ceil(base quantity × (100 − (s − 1)) / 100)`. The requirement is fixed at
  project start; later skill, tool or assignment changes do not recalculate it.
  Partial-day work does not count (D-386); 15 base workdays is not a guaranteed maximum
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
  one building per day (D-263); interrupted days follow D-386 and paid materials stay consumed (D-322).
- If normal and automatic completion of initial construction coincide, finish
  it once at level 1, clear construction progress and reset the skill-gain
  counter; do not add a second level (D-291).
- Bricks, rather than raw stone, are required to increase building levels,
  except house upgrades targeting level 2 or 3 (D-520);
  farm upgrades targeting level 13 or higher require fences and those targeting
  level 15 or higher also require a grinding stone (D-79/D-300). Furniture
  can also raise a house's level (D-80). D-72 automatic crafting-building
  upgrades need no extra materials.
- Each builder-led farm upgrade consumes one fence at target level 13+ and
  one additional grinding stone at 15+; these fixed items are not reduced by
  builder skill (D-313).
- An automatic luxury-driven house upgrade needs no builder time or extra
  materials (D-314/D-717).
  If it completes an ongoing builder upgrade of that same house, complete
  once and clear work progress (D-314); already paid materials remain consumed
  (D-322).
- Only buildings that are built should appear on map (UI rule; implies build state exists).
- D-406: new houses stand directly beside an existing road; place new buildings
  on free road-adjacent grid cells without occupying the road or square.
  Placement is deterministic and seed-based (D-381).

## Closed questions (D-386)
- An existing building keeps operating during an upgrade; a new building
  opens the next calendar day (D-284).
- Only whole workdays count; an interrupted day yields 0 work units and
  progress stays. Idle-day loss follows D-322. There are no half workdays.
- Projects cannot be cancelled; they run until complete.
- Gather-or-build priority: own house upgrade, then queen build project, then
  gathering (D-25).
- Coins: the queen pays 10 coins x target level for a new building (level 1)
  or a workplace upgrade, plus the D-310 materials. Houses: D-385.
- The engine starts projects for the queen automatically in a fixed order,
  seeded by the world seed. D-716/D-780 permit a resident instruction to start
  an affordable house upgrade while other buildings have active projects.
- Farms have no extra prerequisites (D-340); placement follows D-381.

## Needed data-contract fields
- Building level (exists).
- `isBuilt` / construction state (proposed).
- Upgrade progress/time remaining (optional/TBD).

## Sources
- `roles/01-game-designer.md`: D-07, D-12, D-25, D-46, D-72, D-85, D-386
- `first-draft.md`: lines 54-57, 96-105
