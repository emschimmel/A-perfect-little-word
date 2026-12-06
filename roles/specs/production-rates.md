# Production rates

Status: `Confirmed` for core rates (D-40/D-74/D-76/D-153/D-302–D-304/D-342).
Input allocation, travel and interrupted work remain separate
implementation dependencies.

## Purpose
Define how much work produces per day/tick and how inputs convert to outputs.

## Confirmed / recorded rules
- Wood, iron and stone gatherers get **20 resources per full working day**
  from two objects (D-40/D-62). Food-object yields are specified separately
  below.
- Two visible gatherable objects represent one gatherer's full daily base yield
  (D-62); do not treat each object as one inventory unit.
- Gathering or hunting skill and relevant tools improve discovery sight rather
  than yield per collected object (D-271/D-273/D-304). Gathering and hunting
  workplace levels do not change per-worker yield; their additional worker
  slots can increase total output (D-78/D-302).
- Each kind starts with four objects. A kind collected that day gains one;
  every uncollected kind gains a random 0–4. Exact replenishment timing remains
  open. These additions are available the
  following day, up to 50 map objects per kind (D-69). If fewer than two are available at the day's start, choose
  another occupation or learn instead; no partial gathering (D-62).
- Crafting consumes **10 input per worker/day**, if available. Output varies by
  skill and building level according to D-76 below; each output unit is one
  finished item (D-297).
- A craftsperson without the necessary inputs cannot exercise that craft that
  day and must choose another activity, such as study or gathering. There is
  no D-72 skill roll for crafting not performed (D-260).
- Wood, iron and stone crafting use wood, iron and stone respectively, from
  household resources. Woodworkers above skill 20 also consume one nail per
  item; insufficient nails for planned output prevent crafting that day.
  No other ingredients are needed (D-298). Allocation among workers remains open.
- Each hunted animal provides **20 food** to the hunter's household (D-74);
  two animals yield 40 food.
- Each collected edible plant yields **10 food** for the gatherer's household;
  two plants yield 20 (D-153/D-154). It enters the household inventory when
  brought home (D-171); treatment of already-gathered food when a villager
  becomes homeless remains open.
- Farm and crafting production are calculated **per worker** and combined
  (D-76), replacing the earlier D-75 farm formula and D-41 fixed output.
- All farm types use the same per-worker formula without a type multiplier
  (D-303). Chicken farms produce no separate collectible eggs; standalone
  chicken-coop eggs follow their own rules (D-55/D-83/D-337).
- Each farmer's food output goes to that farmer's household when physically
  brought home (D-174). It becomes available to the farmer at workday end
  (D-339); at 18:00 it is added before the evening meal (D-175).
- School exists at start and never collapses from disuse (D-31).

## Farm and crafting formulas (D-76/D-342)

For the worker's relevant effective work skill `s` from 1–40, including any
applicable tool boost, workplace level `b` from 1–20 (D-304), and main-building
level `m` of at least 1:

```
p = ((s - 1) / 39 + (b - 1) / 19) / 2
bonus = 1 + (m - 1) / 100
farm food per worker/day = round(10 × 12^p × bonus)
crafting output per worker/day = round(10 × 5^p × bonus)
```

`round` means nearest whole unit; skill and building progress have equal weight
in the exponent. At main-building level 1 and skill 1/workplace 1, each farmer makes 10 food and each
craftsperson converts 10 input into 10 output. At skill 40/building 20, each
farmer makes 120 food and each craftsperson converts 10 input into 50 output
at main-building level 1. Higher main-building levels increase the unrounded
output; whole-unit rounding can hide small increases. There is no separate bonus
cap (D-342). Compute and round each worker's output
once, after applying the bonus, before adding it to the building total.
Craft input stays 10 units per worker; nail requirements use final item count
(D-298). Gathering, hunting, school and construction do not receive this bonus.
An adult can work at skill 1 (D-77); capacity is limited by D-78.

## Open (`TODO(design)`)
- Wood/iron/stone gathering offices map to their respective resources; hunters
  and farmers produce food (D-71/D-74/D-76). Any other workplace-to-output
  mappings remain open.
- If inputs cannot cover all crafting workers, how and when are they
  allocated? What if inputs become unavailable after a craft is planned
  (D-260)?
- Tool availability and allocation, changes in effective skill during a
  workday, and production for interrupted work remain open (D-304).
- Which main-building level applies if it changes during a workday remains
  open (D-342).
- Resource competition and exact daily ordering remain open (D-63);
  population does not change replenishment rates (D-323).
- The relevant gathering skill increases sight distance and the chance of
  finding objects (D-67/D-273); discovery mechanics remain open (D-66).
- Market/trading throughput.

Detailed collection, replenishment and discovery questions are grouped in
[gathering-discovery.md](gathering-discovery.md); balance tables are in
[balance.md](balance.md).

## Needed data-contract fields
- Current output per workplace (not yet in the contract).
- Farm `producedToday` (proposed).

## Sources
- `roles/01-game-designer.md`: D-08, D-10, D-11, D-40, D-41, D-52, D-62, D-63
- `first-draft.md`: lines 45-49
