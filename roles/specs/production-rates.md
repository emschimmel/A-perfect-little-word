# Production rates

Status: `Proposed`

## Purpose
Define how much work produces per day/tick and how inputs convert to outputs.

## Confirmed / recorded rules
- Gatherers get **20 resources/day** (D-40).
- Crafting consumes **10 input/day** and produces **40 output/day** if input is available (D-41).
- School exists at start (D-30). (Learning/teaching rates are separate but related.)

## Open (`TODO(design)`)
- D-08 `blocking`: Full per-building/per-level/per-skill production rate table.
- D-10: Learning rates (how fast adults/children learn, teacher effect).
- Which resource a gatherer produces (by workplace type).
- Whether rates are per worker, per building level, or both.
- Farm production rates per farm type/level (D-52 proposed).
- Market/trading throughput.

## Needed data-contract fields
- Current output per workplace (exists in contract as display field).
- Farm `producedToday` (proposed).

## Sources
- `roles/01-game-designer.md`: D-08, D-10, D-40, D-41, D-52
- `first-draft.md`: lines 45-49
