# Farms (proposal)

Status: `Proposed` (D-52)

## Rules
- Multiple farms can exist.
- The original starting-building list contains no farm; farms are built later
  when the applicable construction conditions are met (draft).
- No farm field is shown until a farm is built.
- Each farm has a name (renameable) and a type.
- Farm types:
  - Livestock: cows, chickens, pigs, goats, sheep
  - Crops: grain, potatoes, corn
- Workers cannot hunt farm animals; their visual appearance is for
  entertainment and does not remove farm food production (D-76/D-89).
- Farm type determines map visual (field/pasture) and production behavior.
- Poppetjes decide themselves to become farmer / which farm to work (no manual add-farm or manual-care UI control).
- Each farm shows: production today, stock/inventory, days not cared for, and status.
- If animals/crops are not cared for for 2 days, they die/fail.
- If only one villager works farm 2, farm 1 is not cared for that day and produces no food that day.
- Farm building levels range from 1 to 20; worker slots increase by level
  (D-78). Each farmer produces food using their farming skill and the farm
  level, from 10 at skill/building 1 to 120 at skill 40/building 20. Calculate
  and round each worker's output separately, then combine (D-76; see
  [production-rates.md](production-rates.md) for the formula).
- Chicken farms do not use the standalone coop's D-83 broodiness rule (D-75).
- Farm upgrades above level 12 require fences; farms above level 14 need a
  grinding stone (D-79). Threshold timing and exact use remain open.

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

## Open (`TODO(design)`)
- How poppetjes choose/assign themselves to farms (linked to jobs/autonomy).
- Who chooses a farm's type in the finished game; the mockup's selector is not
  by itself a decision about player control (D-52).
- Whether farm type adds further modifiers to production.
- Storage and transfers for farm output; farm production yields food (D-76).
- Exact meaning of “not cared for” (any worker present that day?) and reset timing.
- How chicken farms relate to standalone coops and how farm care/failure
  interacts with other D-55 egg rules. The broodiness exception is decided
  (D-75).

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
