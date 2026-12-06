# Farms

Status: `Confirmed` for core farm rules (D-52/D-337–D-341). General
assignment, travel, interrupted work and construction placement remain
separate implementation dependencies.

## Rules
- Multiple farms can exist.
- The original starting-building list contains no farm; farms are built later
  when the applicable construction conditions are met (draft).
- No farm field is shown until a farm is built.
- Each farm has a name (renameable) and a type.
- The initiator chooses the type automatically; the queen may intervene under
  existing strictness rules. Residents can later change it automatically,
  directly and free of charge; only the new type applies afterwards (D-338).
- Farm types:
  - Livestock: cows, chickens, pigs, goats, sheep
  - Crops: grain, potatoes, corn
- Workers cannot hunt farm animals; their visual appearance is for
  entertainment and does not remove farm food production (D-76/D-89).
- Farm type determines map visual (field/pasture); all types use the same
  per-farmer food-yield formula without a type multiplier (D-303).
- Poppetjes decide themselves to become farmer / which farm to work (no manual add-farm or manual-care UI control).
- Each farm shows: production today, stock/inventory, days not cared for, and status.
- Actual work by a farmer counts as care; assignment or presence without work
  does not. A worked day resets the consecutive unused-day count. A type
  change alone is not work and does not reset it (D-341).
- After two consecutive calendar days without work, animals/crops die or fail
  and the farm collapses at the next 00:00, following D-283–D-285 including
  their deadline ordering (D-341).
- If only one villager works farm 2, farm 1 is not cared for that day and produces no food that day.
- Farm building levels range from 1 to 20; worker slots increase by level
  (D-78). Each farmer produces food using their farming skill and the farm
  level, from 10 at skill/building 1 to 120 at skill 40/building 20 when the
  main building is level 1. Higher main-building levels add a production bonus
  (D-342). Calculate and round each worker's output separately, then combine (D-76; see
  [production-rates.md](production-rates.md) for the formula).
- Chicken farms produce ordinary farm food, not separate collectible eggs.
  Standalone coops are separate and follow their own egg and broodiness rules
  (D-75/D-83/D-337).
- Each farmer's food belongs to that farmer's household and becomes available
  to the farmer at workday end. It enters household stock only when physically
  brought home; arrival at 18:00 is processed before dinner (D-174/D-175/D-339).
- Ordinary construction rules apply without additional animal, seed or land
  prerequisites (D-340); map placement and project selection remain separate.
- Farm upgrades targeting level 13 or higher require fences; upgrades targeting
  level 15 or higher also require a grinding stone, not needed for daily
  operation (D-79/D-300). Each builder-led upgrade consumes one fence and,
  from level 15, one grinding stone, with no skill discount on these items
  (D-313); base building materials and free automatic upgrades remain separate.

## UI / mockup presentation

The mockup opens a farm popup when the farm is clicked on the map or its name is
clicked in the farm table. The old separate name/type editor is replaced.

- Top left: editable farm name and the type selector, side by side.
- Top right: building level, produced today and stored amount.
- Livestock: the pasture by day, the barn at night. The barn door opens the barn
  by day; its stable door opens the empty pasture at night. The pasture has feed
  and water troughs. The barn has stalls, troughs, hay bales, a pitchfork,
  milking buckets for cows/goats and nests with eggs for chickens.
- Crops: a field whose crop visual follows the selected type.
- Bottom: every farmer working there with their current task and place, including
  deliveries to other buildings and market purchases. Farmers are drawn only in
  the matching scene and move over the day. The list also shows the farm status
  and days without care.
- Demo values: levels, production, stock, worker names/tasks and the scene split
  are presentation examples, not balance data. The type selector remains
  mockup-only and does not establish player control (D-52).

## Separate dependencies (`TODO(design)`)
- General job assignment, type-selection policy and queen interventions.
- Exact workday-end time, travel and production during interrupted work; see
  [travel-distances.md](travel-distances.md) for shared movement dependencies.
- Temporary workplace stock and exceptional transfers, including existing
  food not yet brought home if a farm collapses.
- General project selection and map placement.

## Needed data-contract fields
- Farm building/entity list (if farms become separate entities)
- `name` and farm `level` for the popup header
- `farmType`
- `producedToday`
- `storedAmount` / resource kind
- `careDaysMissed` / `workedToday`
- `farmStatus` (healthy/not-cared/dead-or-failed)
- Per-farmer current task and location (pasture, barn, field, away at the market)
  for the worker list and the scene drawing
