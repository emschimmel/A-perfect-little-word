# Queen (proposal)

Status: `Decided` (D-44/D-54/D-86/D-90–D-93, D-398/D-493, D-935–D-936).

D-936 adds a saved player steering focus (`none`, `moreResidents`, `buildFarms`, `learnMore`), defaulting to `none`. D-958 applies the focus only when queen interest leads, except for teacher priority under D-978. `moreResidents` actively helps families obtain space and sufficient food within the queen's existing powers, without changing pregnancy chances or eligibility (D-961). It does not alter the player-controlled immigration setting or the 30–45-day interval (D-959). Under `learnMore`, the queen prefers broad learning and limits school-learned subjects per person from one at 0% queen influence to six at 100%, interpolated uniformly and rounded to the nearest whole subject. Skills acquired outside school do not count; for old saves count only subjects demonstrably learned at school since tracking began (D-961). Under `buildFarms`, she randomly chooses among one new-farm option and each existing farm's upgrade option, subject to feasibility; this can take priority over immediate food production even when it risks hunger (D-960). The farm choice and its skill-weighted leading interest are saved with the construction plan. `moreResidents` now has a saved household-interest draw, can prioritize an affordable household extension and applies its food target to market errands and purchases; comparison with child relocation and education, school limits and remaining focus interactions still need completion and verification. D-935 makes neutral the visible mood of a living person without an active boost or penalty; deceased residents remain moodless.

When the queen's interest leads a plan for more residents, D-945 compares ways
to create the necessary housing space, including moving a child, advancing a
nearly adult child and extending the house. The usual pregnancy chance and
conditions still apply once a slot is available; see
[`risk-level.md`](risk-level.md). D-90 powers and child safety are unchanged.
An already scheduled child transfer that can free a slot at the next birth
check takes priority over an additional extension. Contested destinations are
evaluated in the same order as the actual transfers. The extension planner
also projects an eligible family transfer on a copy of the current world;
actual midnight decisions and changed circumstances can still alter the move.
An extension is not prioritized for a birth slot when existing occupants and
reserved pregnancy slots already fill the maximum possible house capacity.
Under D-977, estimates also look ahead using existing production and school
rules when materials, a teacher or a suitable home are not yet available;
reconsider the plan when relevant circumstances change. School estimates
consider reachable eligible teachers and actual class capacity; a pregnant
teacher is projected as available after the due day. For equally advanced
subjects, remaining saved experience breaks the tie. These remain estimates,
not guarantees of future work, attendance or resources.
For food planning, the queen aims for one day's food for the current household
and a child; risk-adjusted birth eligibility remains unchanged.
For the school-subject limit, a skill initially acquired outside school counts
once the person also learns it at school (D-962).
With `moreResidents` selected and children present, appointing a suitable
teacher takes priority over urgent food work, regardless of which interest
leads a household plan (D-978). Existing availability, travel and school
rules still apply; without children the ordinary teacher rules remain.

## Rules
- Queen lives in the main building and cannot die (draft).
- She sleeps in the main building's bedroom from 22:00 until 07:00, then
  eats breakfast from 07:00 to 07:30. Breakfast food is allocated at 07:00;
  she cannot depart for a market before 07:30 (D-438/D-439/D-443).
- She eats breakfast and dinner in the main building's dining hall (D-444);
  dinner lasts from 18:00 to 18:30 (D-464).
- During the day, when not travelling or shopping, she moves autonomously
  between the throne room, balcony, treasury and other rooms (D-440). Without
  a scheduled meal or market visit, she changes rooms after a random period
  of 60–120 in-game minutes (D-441). The dungeon is a possible destination
  (D-442). After dinner she continues moving between rooms until bedtime
  (D-445).
- At 09:00 she considers visiting houses, schools and other workplaces, at most
  once per day if there is enough time, with a 50% chance on suitable days;
  these visits have no additional   gameplay effect. At least one resident or worker must be inside the visited
  building; she chooses randomly among eligible buildings. If nobody is inside on arrival, she returns home and the attempted
  visit counts for the day. A visit lasts a random 30–60 in-game minutes excluding
  travel. A conflicting market visit takes priority and cancels the non-market
  visit (D-454–D-461/D-463).
- She eats from the main building's actual food stock, initially 100; it is not
  unlimited. At a meal with fewer than 10 food units, she eats what is available
  without consequences (D-173), unlike villagers who receive only whole portions.
- Her initial stock contains no goods besides the 100 food; her money is
  unlimited (D-320/D-91).
- In v1 she has no staff and buys and fetches her own food (D-195), subject to
  the market-only and worker-first rules. Staff may be considered after v1.
  Her purchased food enters main-building stock only when she brings it home
  (D-196); delivery exactly at 18:00 is added before the evening meal.
- Queen injects currency into the world (D-44); gathering chests provide
  another source (D-84).
- The queen wants to spend heavily regardless of her own needs; she has
  unlimited money, no spending limit and no shopping list (D-91).
- The greedy, luxury-focused queen buys only from markets, after workers who
  want to buy. Workers may buy until 10 in-game minutes before market closing
  (D-354). The queen physically travels to markets in v1. She appears at a
  random market 1 in-game hour before it closes, waits, and starts shopping 10
  in-game minutes before closing (D-354). She shops only from sellers
  physically present at that moment (multiple sellers allowed), with no limit
  beyond existing rules. She evaluates remaining offered units in saved-seeded
  random order, but gives food priority when she has too little food (less than
  twice the amount needed to pay owed food wages and eat, D-355/D-360). If she
  can visit another market in time, she travels to the closest reachable
  market and starts shopping 10 in-game minutes before that market closes.
  If she arrives later but before closing, she shops immediately on arrival;
  travel and return-home deadlines still apply (D-354/D-435/D-436).
  She continues while further markets can be visited in time, visiting each
  market at most once per day (D-437).
  For each remaining offered unit, independently
  roll a seeded 75% chance (D-318). Unsold goods are goods physically offered at
  shopping time but not sold (D-354). Travel-feasibility details depend on DQ-01.
- **Queen strictness** defaults to friendly: workers decide autonomously.
  Higher strictness allows more queen influence (D-54/D-90).
- Initially and at every level from friendly through very strict the queen
  provides teachers and builders their fixed 15 food per worker per day. At extremely strict she demands it
  from other households, prioritizing the household with the most food even if
  it cannot then meet its own food needs (D-139/D-140).
- On a shortage, only extremely strict mode allows her to prohibit someone
  from exercising their profession; at all other levels she tries to obtain food at a market, then
  pays as many complete 15-food portions as possible if food is unavailable.
  Someone she decides not to pay is exempt from tax at 00:00; if she later
  pays their full 15-food wage, she also collects the 1-coin tax (D-241). At
  extremely strict she first demands food from households and prohibits a
  profession only if that is insufficient (D-240). D-308 selects unpaid
  workers by D-244's priority and specifies when the prohibition applies and
  can be lifted. A wage can draw from multiple other households under D-309.
- Food wages enter the worker's household stock directly at 18:00 before
  household dinner (D-242/D-306); the queen still physically brings her own
  market purchases to the main building.
- At 18:00 when her meal and wages need the same stock, workers have priority
  through strict inclusive; the queen has priority at very strict and
  extremely strict. She eats breakfast normally without wage reservations
  (D-305). Extremely strict wages are funded by other households (D-139).
- When food wages are insufficient, prioritize the worker with the longest
  consecutive run of missed meals; ties are broken using saved seeded
  randomness (D-244).
- The pre-00:00 wage decision uses food already available, not anticipated
  purchases; a worker dissatisfied with nonpayment can seek other work
  (D-245). Make the first-day decision after setup and before tax (D-246).

## Strictness scale (D-90/D-92)

These are seven named levels; the main-building popup uses a slider displaying
their names (D-493). Each level includes the powers of the lower levels, and the
queen intervenes in the morning choice for affected workers (D-398).

| Relative level | Designer's specified influence |
|---|---|
| Friendly (default) | Workers make their own decisions. |
| Less easy | Override job choices and adults' learning choices. |
| Medium | Override building decisions and raise a woman's desire for a child. |
| More strict | No additional children may be added to a house that already has two; control where and on what people spend money on basic goods. |
| Strict | Decide what children learn. |
| Very strict | When a house has more than two children, place children in another house with a spare room; if none is available, do everything needed to help a child become an adult as soon as possible so they can leave (D-100). Control luxury purchases. |
| Extremely strict | When a house has more than two children (D-101), if a child cannot be moved to another house, kill the child and charge the former household 1,000 coins or all its money if it has less. Also, D-90 allows the queen to override a woman's wishes and force a child even when she is the only adult living in the house. |

D-389 resolves the interaction: extreme strictness overrides the woman's wish
and the two-child rule, but the D-326 chance, D-327 food requirement and a
free slot still apply; D-37 protects a child in a single-adult house. There is
no separate birth money minimum (D-327).

For D-92 intervention, the selected child is the one with the lowest sum of
all skill levels (D-94), choosing randomly among tied children (D-99). For relocation, prioritize the eligible house with a
spare room and the most food (D-95): money can buy food, but a child without
food risks dying. If food is equal, select the house with the most money
(D-96); if both are equal, choose the one with the fewest residents (D-97).
If still tied, choose randomly among the tied houses (D-98); full eligibility
requires a spare slot and fewer than two children. The queen does not require
an adult, food or money there (D-103). An adult who wants to save the child may
choose to move in. The child can wait two in-game days for an adult before
dying (D-104), but the one-day parentless-child rule can still apply (D-105).
An unrelated adult assigned there prevents the parentless death without formal
adoption, payment or an adoption food check (D-334). Formal adoption remains a
separate choice requiring 100 coins and one day's food for all residents
(D-45/D-109/D-110). The one-day parentless timer and two-day no-adult timer
start on entry when applicable (D-111/D-112); process a completed adult move
at either deadline before that deadline (D-114/D-334).

Evaluate the more-than-two-children trigger daily and immediately when
strictness changes or a child joins a house (D-102).

To accelerate adulthood, a child must reach level 10 in a skill at school.
Friendly autonomy can favor learning multiple skills to level 9 before
adulthood. At extremely strict, the queen favors rapid village and housing
growth, so a child will most likely focus on one skill to level 10, leave home
and produce (D-93). This is a tendency, not a guarantee or a new learning rate.

## Possible additions for designer review — not decided

| Suggested level | Proposed influence |
|---|---|
| Less easy | Suggest which shortage a worker should address or which workplace to join. |
| Medium | Prioritize a building upgrade, gathering assignment or workplace construction. |
| More strict | Direct basic food purchases or allocate gathered materials to a shared need. |
| Strict | Choose a teacher or prioritize which crafting goods should be produced. |
| Very strict | Direct the sale of luxury items or household spending on them. |

These suggestions do not add powers or replace existing household, market or
resource rules unless the designer confirms them.

## Closed questions (D-398)
- Shopping: D-354/D-355/D-360; travel D-392; food wages D-391.
- Scale: seven named levels in the D-90 order, each including the powers of
  lower levels; the UI shows names. She intervenes every morning on the D-387
  choice for all affected workers.
- Basic goods: food and raw wood/iron/stone. Luxury goods: all crafted goods.
- Conflicting directives: the higher scale level wins, then worker-ID order.
- Building and learning overrides have no limit beyond the D-387 score and
  the 18:00 rule.
- Extremely strict education (D-93): a child gets the skill closest to level
  10.
- Forced births, household limit and birth prerequisites: D-389(c). Newly adult
  children take 100 food when moving out, subject to D-781; other movers take
  nothing (D-427 Q12). Event ordering follows D-397.
- The proposed additions in this file are not v1 rules.

## Data contract
Contract v5 introduced the named `QueenStrictness` and removed the superseded
`dailyBudget`; see the current [data contract](../shared/data-contract.md).
