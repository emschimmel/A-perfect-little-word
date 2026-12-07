# Queen (proposal)

Status: D-44/D-54/D-86/D-90–D-93 recorded; exact scale mechanics remain open.

## Rules
- Queen lives in the main building and cannot die (draft).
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
  can make it to another market before it closes, she travels there and also
  starts 10 in-game minutes before that market closes, continuing until all
  markets are closed (D-354). For each remaining offered unit, independently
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

These are relative levels, not numeric slider thresholds. “Can override” does
not specify how often she does so or whether lower-level powers always carry
forward.

| Relative level | Designer's specified influence |
|---|---|
| Friendly (default) | Workers make their own decisions. |
| Less easy | Override job choices and adults' learning choices. |
| Medium | Override building decisions and raise a woman's desire for a child. |
| More strict | No additional children may be added to a house that already has two; control where and on what people spend money on basic goods. |
| Strict | Decide what children learn. |
| Very strict | When a house has more than two children, place children in another house with a spare room; if none is available, do everything needed to help a child become an adult as soon as possible so they can leave (D-100). Control luxury purchases. |
| Extremely strict | When a house has more than two children (D-101), if a child cannot be moved to another house, kill the child and charge the former household 1,000 coins or all its money if it has less. Also, D-90 allows the queen to override a woman's wishes and force a child even when she is the only adult living in the house. |

D-81 says that in very strict mode the queen never forces a woman with two
children to have another. Whether D-90's extreme forced-child rule overrides
D-92's household limit is unresolved. The single-adult case also needs a
decision on its interaction with D-34's partner, capacity and food/money
conditions and D-37's child-safety rule; do not assume further exceptions.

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

## Open (`TODO(design)`)
- D-354/D-355/D-360 set core shopping timing/access/order (1h before close, shop
  10 min before close, present sellers only, random market, continue to reachable
  markets; random offer evaluation with saved seeded RNG, but food priority when
  queen has too little food; market closes earlier so longest-travel seller gets
  home for dinner). "Too little food" means less than twice the amount needed to
  pay owed food wages and eat (D-360). Remaining: travel-feasibility calculation
  (DQ-01) and no-night/other event edge cases.
- D-139/D-308 food payments: exact planning sequence and extraordinary
  interruptions. Her own market purchases are delivered under D-195/D-196.
- Exact scale values, thresholds, cumulative behavior and frequency of
  interventions; representation as slider or named levels.
- Classification of basic versus luxury goods, ordering of conflicting
  directives, limits on building and learning overrides.
- D-102 event ordering and remaining interactions with D-37/D-45. The D-45
  adoption fee and the separate D-92 charge go to the queen (D-237). How does
  the household limit interact with extreme forced births and birth prerequisites?
- Ordering of purchases and consumption after a moving adult's allowance is
  transferred, subject to market rules. An assigned adult protects the child
  without formal adoption (D-129/D-334).
- Specific skill selection and how the extreme-strictness education goal
  interacts with other school rules; the learning formula is decided (D-259).
- Whether any proposed additions should become rules.

## Needed data-contract fields
- `queenStrictness` (0-100 or enum)
- Queen spending totals are already in the draft contract. Its `dailyBudget`
  field reflects the superseded spending cap and needs a separately agreed
  contract revision; it must not be used as a game rule (D-91).
