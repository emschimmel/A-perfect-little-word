# Economy / money

Status: `Proposed` (rules partially confirmed)

## Purpose
Define how currency enters, moves, and leaves the village.

## Confirmed / recorded rules
- Money is shared as a **household budget** (draft lines 77-82); children cannot
  buy at markets (D-87).
- Each of the four starting adults receives the same amount of starting money;
  its amount remains open (D-146).
- When an adult moves, old-household money stays there except for the
  food-related allowance in D-118 when sufficient food is unavailable. Money
  transferred for that allowance is not reserved in the new household (D-131).
- The **queen** injects currency through purchases (D-44); she wants to spend
  heavily regardless of her needs and has no spending limit (D-91). Gathering
  chests are another source: 1,000 coins when found
  (D-84); exact ownership remains open.
- The queen buys only at markets, after workers, and is likely to buy unsold
  goods at day end (D-86).
- Only teachers and builders receive a fixed payment, of 15 food per worker
  per day. Initially and at every level from friendly through very strict, the
  queen provides it. In extremely strict mode, she demands it from other households, prioritizing the one with
  the most food even if that leaves it short of food for its own needs (D-139).
  Intermediate levels are decided in D-140. This payment is food, not coins;
  ordinary market sale income is separate.
- Housing taxes go to the queen. If market fees are introduced, they also go
  to the queen (D-138). This does not establish a market fee or redirect the
  ordinary sale price from the seller.
- Sellers pay no market fee to the queen when selling goods in v1 (D-147).
- In D-92's extreme-strictness case, the child's former household is charged
  1,000 coins or all its available money if less. The payment recipient is
  not yet specified.
- Storage capacity for currency/resources is infinite (D-47).
- At game start, the main building has 100 food (D-43) and each house has 30
  food (D-42). Initial food for houses built later remains open.

## Open (`TODO(design)`)
- D-02 `blocking`: Whether other market fees exist and their amount; housing tax
  amount, collection and treatment when a household cannot pay; whether money
  is destroyed elsewhere. Recipients are decided in D-138.
- D-05 `v1`: Queen purchase probability, quantity, selection and timing.
- D-06 `v1`: Starting money amount per adult/starter house; queen
  starting goods apart from the decided 100 food. Her funds are unlimited (D-91).
- Household budget spending limits outside the market and queen interactions.
  Inheritance is a separate open question (D-17).
- D-01/D-139: What happens when food is insufficient or households tie? How
  are multiple recipients ordered and payments delivered and timed? What is
  the queen's food source? Other workers' income and its interaction with
  produced goods remain open.
- Prices for food, raw wood/iron/stone and goods without listed prices; D-79
  gives prices for specific crafts, with trading-skill interaction still open.

## Needed data-contract fields
- Household budget (exists).
- Queen spending totals exist; the contract's obsolete `dailyBudget` needs a
  separately agreed revision (D-91).
- Price/trade fields if exposed (TBD).

## Sources
- `roles/01-game-designer.md`: D-01, D-02, D-05, D-06, D-17, D-42, D-43, D-44, D-47
- `first-draft.md`: lines 38-39, 58-60, 77-82
