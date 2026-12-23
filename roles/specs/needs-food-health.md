# Needs / food / health

Status: `Decided` (D-09, D-397).

## Purpose
Define daily needs, starvation, and death conditions.

## Confirmed / recorded rules
- Base food rates (D-39/D-43): adult eats 10 food/day, child eats 5 food/day, queen eats 20 food/day.
- There are morning and evening meals (D-158). Adults eat 5 at each meal and
  the queen eats 10 at each; children eat 2 in the morning and 3 in the evening
  to keep whole units (D-159). The baseline is meals at home from 06:00–06:30
  and 18:00–18:30 (D-164/D-166/D-293); households needing an earlier
  departure eat breakfast together earlier, not before 05:30 (D-719, early
  breakfast). The queen eats breakfast at 07:00 (D-439).
  The [restaurant rules](restaurants.md) add household dining out and a free
  meal for restaurant workers; the [feast rules](feast.md) add individual food
  stall meals and home fallback. These features remain unimplemented or
  partially implemented; see the build plan.
- Gathered food must be brought home first. Distant tasks can be chosen only
  when return by 18:00 is guaranteed; activities and travel cannot overrun
  this deadline (D-167). Travel: D-392.
- Food brought home exactly at 18:00 is added to household inventory before
  the evening meal is allocated (D-172).
- Shared return and reachability dependencies are tracked in
  [travel-distances.md](travel-distances.md).
- A farmer's food production belongs to that farmer's household and enters its
  inventory when physically brought home (D-174). An arrival exactly at 18:00
  is added before the evening meal (D-175).
- Food bought on a market becomes available to the buyer's household only
  when physically brought home (D-176). Arrival at 18:00 is processed before
  the evening meal (D-177).
- A teacher's or builder's food wage is added directly to their household
  stock at 18:00, before dinner is allocated (D-242/D-306); D-241 permits
  later payment if food becomes available.
- When the queen's meal and food wages compete for the same stock at 18:00,
  workers have priority from friendly through strict inclusive; the queen has
  priority at very strict and extremely strict (D-305). Wages are not reserved
  before breakfast, which the queen eats normally from available stock.
  Extremely strict wages come from other households, not the queen's meal
  stock (D-139/D-240).
- If food is insufficient to feed all household members at a meal, the
  household prioritizes the person with the longest consecutive run of meals
  with no food, choosing randomly among ties. Eating ends that person's run
  (D-160/D-161). Villagers receive only complete portions: skip a person if their
  portion cannot be supplied and continue to the next person; unserved food
  stays in the household (D-162).
- At game start, every starter house has food for 4 days for all its residents (2 adults = 80, D-429; was 30 in D-42); the main building starts with
  100 food (D-43). Houses built after game start begin with zero food (D-155).
- The queen eats from the main building's actual stock, not an unlimited
  source. If fewer than 10 units are available, she eats the available amount
  without consequences (D-173), an exception to the complete-portion rule.
- Ordinary food does not spoil at any storage location in v1 (D-156/D-157).
  Chickens cannot die and eggs do not expire (D-351/D-352).
- Each night a mouse seeks the nearest village house with at least 5 food,
  randomly choosing among equally near eligible houses. It eats 5, or nothing
  if no house qualifies. After two consecutive missed nights it dies; eating
  resets the count (D-178/D-179). D-203 resolves mouse-specific stock ordering;
  absolute travel speed and paths remain shared dependencies.
- At exactly 06:00, household breakfast is allocated before a mouse arriving
  for food; the mouse can eat only if at least 5 remains (D-187/D-293).
- A villager dies immediately after four consecutive missed meals, regardless
  of household money; a complete meal resets the run (D-165). The queen cannot
  die. Ordering: D-397.
- A homeless villager cannot eat until housed again; missed meals count toward
  D-165 separately from the two-day homelessness rule (D-168). Coincident deaths: D-397.
- Residents cannot be evicted, and normal moves require an available house;
  homelessness is exceptional and it has no rule-based cause in v1 (D-169/D-385).
- No house for 2 days -> worker death (draft line 74).
- Queen cannot die.
- A child normally needs an adult in the home (D-37). The queen-directed
  transfer exception has a two-day no-adult timer; the separate one-day
  parentless rule can also apply (D-104/D-105). See
  [population-lifecycle.md](population-lifecycle.md) for timer and adoption
  details.

## Closed questions (D-397)
- Ordering of meals, deaths and other same-time events: D-397.
- An assigned adult who leaves: D-389(a).
- There is no health or sickness system in v1.

## Needed data-contract fields
- Food in house storage (exists).
- Days-without-food / days-without-house counters likely internal; expose only if needed for UI/events.

## Sources
- `roles/01-game-designer.md`: D-09, D-37, D-39, D-42, D-43, D-45
- `first-draft.md`: lines 74-76

## D-431 food supply

- At zero risk, a household buys food before building materials, up to its
  2-day food reserve. Higher risk permits material purchases first with a
  risk-scaled food-money reserve; at maximum risk no food-money reserve
  remains (D-422/D-453).
- When the sum of household shortfalls below one day's food need exceeds the
  food currently offered by reachable market sellers, food-capable adults do
  not teach, study bricks or sell materials; they produce food. Offers reachable
  only with an early departure count when D-719/D-720 schedules that household.
- No rescue or charity rule. The last market never collapses (D-432), so food can always be traded. Row: D-431 in `roles/01-game-designer.md`.
- The engine prioritizes food production across the village during that shortage.
  If a food worker's hunting or farm workplace, or a market seller's market,
  is reachable only with an early departure, the household shares breakfast at
  05:30 and the worker leaves at 06:00 (D-719/D-720). Market sellers may arrive
  before 07:00, but the market remains closed until its decided opening time.
- During a shortage, adults without the minimum hunting or farming skill may
  take available beginner food work at effective skill 1. Normal experience
  from actual work output develops the relevant skill; no skill is granted
  without work and no workplace is created (D-763).
