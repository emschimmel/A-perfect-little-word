# Queen (proposal)

Status: D-44/D-54/D-86/D-90–D-93 recorded; exact scale mechanics remain open.

## Rules
- Queen lives in the main building and cannot die (draft).
- Queen injects currency into the world (D-44); gathering chests provide
  another source (D-84).
- The queen wants to spend heavily regardless of her own needs; she has
  unlimited money, no spending limit and no shopping list (D-91).
- The greedy, luxury-focused queen buys only from markets, after workers who
  want to buy. She is likely to buy unsold goods at the end of the day (D-86);
  this is not a guaranteed purchase of all stock.
- **Queen strictness** defaults to friendly: workers decide autonomously.
  Higher strictness allows more queen influence (D-54/D-90).
- Initially and at every level from friendly through very strict the queen
  provides teachers and builders their fixed 15 food per worker per day. At extremely strict she demands it
  from other households, prioritizing the household with the most food even if
  it cannot then meet its own food needs (D-139/D-140).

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
An unrelated adult who moves in can act as a parent to prevent that death
(D-106); the receiving household pays the existing 100-coin adoption fee to
the queen after the adult moves in (D-45/D-107/D-115); adoption cannot complete without the
full fee (D-116). The house must also have enough food
for all residents, including the child and incoming adult,
for one day (D-108–D-110). Check both conditions after the move and allowance
transfer, including the transferred food and money (D-128); money is not food.
If the house can afford the fee but lacks food, it can buy food and complete
adoption if all conditions are met in time (D-129). The fee is not reserved:
the household may spend the money and risk being unable to adopt (D-130).
The one-day parentless timer and two-day no-adult
timer each start when the child enters the new house (D-111/D-112); an
adoption completed exactly at the one-day deadline and an adult move
completed exactly at the two-day deadline are each processed first, so the child
survives that respective deadline (D-113/D-114). The separate one-day rule
still applies.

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
- Purchase probability, selection and quantity, exact shopping time and
  settlement (D-05/D-86/D-91).
- D-139 food payments: ties, shortages, ordering, delivery timing and the
  queen's food source.
- Exact scale values, thresholds, cumulative behavior and frequency of
  interventions; representation as slider or named levels.
- Classification of basic versus luxury goods, ordering of conflicting
  directives, limits on building and learning overrides.
- D-102 event ordering, the D-92 charge recipient
  and remaining interactions with D-37/D-45. The D-45 adoption fee is paid to
  the queen; the separate D-92 charge recipient is not specified. How does
  the household limit interact with extreme forced births and birth prerequisites?
- Ordering of purchases and consumption after a moving adult's allowance is
  transferred, subject to market rules and the child's deadline (D-129).
- The school learning formula (D-11), specific skill selection and how the
  extreme-strictness education goal interacts with other school rules.
- Whether any proposed additions should become rules.

## Needed data-contract fields
- `queenStrictness` (0-100 or enum)
- Queen spending totals are already in the draft contract. Its `dailyBudget`
  field reflects the superseded spending cap and needs a separately agreed
  contract revision; it must not be used as a game rule (D-91).
