# Farms

Status: `Decided` (D-52/D-337–D-341, D-398, D-685).

## Rules
- D-687/D-693/D-694 add one wool per 10 food points of sheep-farm output,
  stored only in inventory for now. The per-farm remainder carries across
  days and type changes and is lost on collapse; the farmer brings wool home
  like farm food (D-695). Production, saved remainder, transport and household
  storage are implemented; running-app verification remains open.
- Multiple farms can exist.
- The original starting-building list contains no farm; farms are built later
  when the applicable construction conditions are met (draft).
- Plan the first farm before an immediate food shortage using expected food
  consumption and the time to acquire materials and build. At risk levels
  0, 3 and 6, estimate household food income as yesterday's production, the
  average of yesterday's production and available food workers' maximum,
  and that maximum, respectively; interpolate evenly between levels (D-785).
  Count household consumption on feast days, but not ordinary food production
  when businesses and normal work are closed (D-726).
  Until a household has a complete day of production history, use the
  existing current food-shortage assessment instead (D-785a).
- An adult with farming skill 0 may start working on a farm even without an
  immediate food shortage (D-785b).
- For the first farm, reserve a suitable builder when an attainable project
  can proceed; existing food, housing, workplace, material and reachability
  priorities still apply (D-910). A reachable eligible adult is reserved to
  start work on an unworked farm, subject to existing urgent food and seller
  priorities.
- No farm field is shown until a farm is built.
- Each farm has a name (renameable) and a type.
- The initial type is a seeded random choice from all eight types. Only the
  player may change it later, directly and free, including between crops and
  livestock. Legacy farms get a deterministic seeded type within their existing
  category (D-506).
- Farm types:
  - Livestock: cows, chickens, pigs, goats, sheep
  - Crops: grain, potatoes, corn
- Workers cannot hunt farm animals; their visual appearance is for
  entertainment and does not remove farm food production (D-76/D-89).
- Farm type determines map visual (field/pasture); all types use the same
  per-farmer food-yield formula without a type multiplier (D-303).
- Farm output remains ordinary food for every gameplay rule. Its displayed and
  stored subtype follows the selected type: cows milk, chickens chicken legs,
  pigs meat, goats cheese, sheep lamb, grain bread, potatoes potato and corn
  corn (D-685).
- Poppetjes decide themselves to become farmer / which farm to work (no manual add-farm or manual-care UI control).
- Each farm shows: production today, stock/inventory, days not cared for, and status.
- Actual work by a farmer counts as care; assignment or presence without work
  does not. A worked day resets the consecutive unused-day count. A type
  change alone is not work and does not reset it (D-341).
- After two consecutive calendar days without work, animals/crops die or fail
  and the farm collapses at the next 00:00, following D-283–D-285 including
  their deadline ordering (D-341).
- A farm's unfinished upgrade is cancelled if that farm collapses; materials
  already spent are lost (D-508).
- If only one villager works farm 2, farm 1 is not cared for that day and produces no food that day.
- Farm building levels range from 1 to 20; worker slots increase by level
  (D-78). Each farmer produces food using their farming skill and the farm
  level, from 70 at skill/building 1 to 840 at skill 40/building 20 when the
  main building is level 1. Higher main-building levels add a production bonus
  (D-342). Calculate and round each worker's output separately, then combine (D-76/D-776; see
  [production-rates.md](production-rates.md) for the formula).
- Chicken farms produce ordinary farm food, not separate collectible eggs.
  Standalone coops are separate and follow their own egg and broodiness rules
  (D-75/D-83/D-337).
- Food accumulates as farm stock proportionally to actual work time, rounded
  down, reaching the normal per-worker daily output at planned departure.
  Interrupted work leaves its accumulated food in farm stock, reserved for
  the producing farmer's household. A farmer from that household brings it
  home; it enters the household's inventory only on arrival, including before
  dinner at 18:00. Changing type preserves stored food. Unattributed stock in
  older saves retains the previous next-farmer collection behavior
  (D-174/D-175/D-507/D-779).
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

- Top left: editable farm name and the player type selector, side by side (D-506).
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
  are presentation examples, not balance data.

## Closed dependencies (D-398)
- Assignment and queen interventions: D-387/D-398. Travel: D-392.
- Interrupted farm work leaves accumulated stock (D-507); D-396 remains in
  effect for other production.
- Food not yet brought home when a farm collapses is lost.
- Project selection: D-386; placement: D-381.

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
