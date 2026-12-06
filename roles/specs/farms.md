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

## Open (`TODO(design)`)
- How poppetjes choose/assign themselves to farms (linked to jobs/autonomy).
- Production rates per type/level.
- Storage/output resource mapping.
- Starting farm count/state.
- Exact meaning of “not cared for” (any worker present that day?) and reset timing.
- Whether a chicken farm and a chicken coop are the same entity, and how the
  farm care/failure rule interacts with D-55 egg and broody rules.

## Needed data-contract fields
- Farm building/entity list (if farms become separate entities)
- `farmType`
- `producedToday`
- `storedAmount` / resource kind
- `careDaysMissed` / `workedToday`
- `farmStatus` (healthy/not-cared/dead-or-failed)
