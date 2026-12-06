# Farms (proposal)

Status: `Proposed` (D-52)

## Rules
- Multiple farms can exist.
- No farm field is shown until a farm is built.
- Each farm has a name (renameable) and a type.
- Farm types:
  - Livestock: cows, chickens, pigs, goats, sheep
  - Crops: grain, potatoes, corn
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
- Chicken farms do not use the standalone coop's D-55 broodiness rule (D-75).

## Open (`TODO(design)`)
- How poppetjes choose/assign themselves to farms (linked to jobs/autonomy).
- Whether farm type adds further modifiers to production.
- Storage/output resource mapping.
- Starting farm count/state.
- Exact meaning of “not cared for” (any worker present that day?) and reset timing.
- How chicken farms relate to standalone coops and how farm care/failure
  interacts with other D-55 egg rules. The broodiness exception is decided
  (D-75).

## Needed data-contract fields
- Farm building/entity list (if farms become separate entities)
- `farmType`
- `producedToday`
- `storedAmount` / resource kind
- `careDaysMissed` / `workedToday`
- `farmStatus` (healthy/not-cared/dead-or-failed)
