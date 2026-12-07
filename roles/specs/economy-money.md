# Economy / money

Status: `Proposed` (rules partially confirmed)

## Purpose
Define how currency enters, moves, and leaves the village.

## Confirmed / recorded rules
- Money is shared as a **household budget** (draft lines 77-82); children cannot
  buy at markets (D-87).
- On a resident's death, household money and goods remain with the household;
  no personal inheritance is distributed (D-330). When a vacant house
  collapses, its remaining money and goods transfer to the queen's main
  building (D-331); other household disappearance cases remain open.
- Each of the four starting adults receives 100 coins, pooled into each
  household: 200 coins per starting house before initial tax (D-146/D-319).
- When an adult moves, old-household money stays there except for the
  food-related allowance in D-118 when sufficient food is unavailable. Money
  transferred for that allowance first repays the receiving household's
  housing-tax debt; any remainder is not reserved (D-131/D-230).
- Starting budgets, the queen's purchases and gathering
  chests are the recorded sources of household money (D-146/D-44/D-84).
  The **queen** injects currency through purchases (D-44); she wants to spend
  heavily regardless of her needs and has no spending limit (D-91). Gathering
  chests give 1,000 coins on a successful 0.5% roll per object actually
  gathered; credit the finder's current household at collection, with ordinary
  debt repayment (D-84/D-296). A finder without an assigned house remains open.
- Workers earn coins by selling their goods at markets, not through additional
  coin wages. The buyer pays the seller's household, with ordinary debt
  repayment. Another household's purchase transfers existing money; a queen
  purchase injects money. There are no market sales before a market exists
  (D-295).
- The queen buys only at markets, after workers, and is likely to buy unsold
  goods at day end (D-86).
- Food bought at a market becomes available to the buyer's household only
  after the buyer physically brings it home (D-176); an arrival at 18:00 is
  processed before the evening meal (D-177). Moving-food allowance interactions
  remain open.
- Only teachers and builders receive a fixed payment, of 15 food per worker
  per day. Initially and at every level from friendly through very strict, the
  queen provides it. In extremely strict mode, she demands it from other households, prioritizing the one with
  the most food even if that leaves it short of food for its own needs (D-139).
  Intermediate levels are decided in D-140. This payment is food, not coins;
  ordinary market sale income is separate.
- There is no separate skill-based wage bonus (D-272); a seller's trading
  skill still affects the sale price under D-267.
- A teacher with no students to teach that day chooses another activity and
  does not receive the teacher's food wage for that day (D-277).
- On a payment-food shortage, only in extremely strict mode the queen decides
  someone may no longer exercise their profession. At all other levels she
  tries to obtain food at a market; if unavailable, she pays as many complete 15-food portions as
  possible and the rest receive nothing that day (D-239). If she decides
  someone receives no food wage, that person is exempt from housing tax
  at 00:00; determine the unpaid people before assessment rather than refunding
  tax afterwards. If she later pays a wage, it is the full 15 food and she
  also collects the 1-coin tax (D-241). At extremely strict she first
  demands food from households and prohibits a profession only if that is
  insufficient (D-240). Unpaid workers are selected using D-244's priority;
  D-308 specifies prohibition timing and lifting.
- At extremely strict, the queen can take food for one whole wage from
  multiple other households, choosing the most available food first and using
  seeded randomness for ties. The recipient's household does not fund its own
  wage. Do not withdraw for a wage that cannot be fully funded or reuse food
  just paid as another wage (D-309).
- Food wages are added directly to the worker's household stock; neither the
  worker nor the queen carries the wage home (D-242). Physical delivery rules
  for purchased, gathered and farm-produced food still apply separately. Pay
  at 18:00 before household dinner (D-306), subject to later payment (D-241).
- At 18:00, when the queen's meal and wages compete for the same stock, workers
  have priority through strict inclusive; the queen has priority at very
  strict and extremely strict. Do not reserve wages before breakfast (D-305).
  At extremely strict, wages come from other households (D-139/D-240).
- If food wages are insufficient, prioritize the worker with the longest
  consecutive run of missed meals; resolve ties with saved seeded randomness
  (D-244).
- Before 00:00, determine unpaid wages using food already available, not
  expected future purchases; extra food can still permit later payment.
  A dissatisfied worker can seek other work under the assignment rules
  (D-245). On day 1, decide after initial setup and before tax (D-246).
  The daily work choice is made once; post-choice shortages do not cause a
  same-day change of work (D-307).
- Collect a previously exempted 1-coin tax immediately if the full wage is
  later paid. Charge the house assigned at that day's 00:00, even if the
  worker has moved; use ordinary partial-payment and debt rules. Do not charge
  twice, or create tax or debt if there was no assigned house at 00:00 or it
  has since collapsed (D-248).
- The pre-00:00 exemption decision is fixed for the day: a change in work or
  food does not itself add or remove an exemption. Do not refund or cancel
  tax if someone not exempted is later unpaid. An exempt person who later
  receives the full wage is taxed under D-248 (D-249).
- A wage arriving exactly at 18:00 is added before the evening meal is
  allocated (D-247).
- Housing tax is 1 coin per adult per in-game day, paid from the household
  budget to the queen (D-226); children owe none (D-227). Assess at 00:00
  for adults assigned to the house then (D-232/D-238). Assess at the initial
  00:00 after starter households and budgets exist; at each assessment first
  apply resolved residence changes and receipts, including old-debt repayment,
  then assess once per surviving house (D-238). If the household cannot pay in full, pay what is available
  and record the remainder as debt (D-228). On receiving money, repay debt
  immediately from that receipt before other spending (D-229), including a
  moving adult's allowance (D-230); no interest is charged (D-231).
- Housing-tax debt belongs to the house and remains there when residents move
  (D-233); any remaining debt is forgiven when it collapses (D-234).
- Buyers and sellers pay no separate market fees in v1 (D-147/D-235); the
  buyer still pays the sale price to the seller.
- Money leaving a household is transferred to a recipient, not destroyed as a
  payment or fee (D-236). The queen's unlimited funds and currency sources
  remain unchanged.
- In D-92's extreme-strictness case, the child's former household is charged
  1,000 coins or all its available money if less, paid to the queen; the
  shortfall does not become debt (D-237).
- Storage capacity for currency/resources is infinite (D-47).
- At game start, the main building has 100 food (D-43) and each house has 30
  food (D-42). The queen starts with no other goods (D-320); her money remains
  unlimited. Houses built later start with zero food (D-155).

## Open (`TODO(design)`)
- D-02 monetary outflows and the wage-related tax exemption are decided
  (D-226–D-238/D-241/D-248/D-249). Wage planning, underlying same-time event
  ordering and property outside household stock remain separate questions
  (D-330/D-331).
- D-05 `v1`: Queen shopping timing, access and market/offer ordering;
  per-unit purchase chance is decided (D-318).
- Household budget spending limits outside the market and queen interactions.
  Household property on death and vacant-house collapse is decided
  (D-330/D-331); other disappearance cases remain open.
- D-139/D-308: Resolve the exact wage-planning sequence and extraordinary
  interruptions. The queen has finite food stock and buys/fetches food
  herself (D-173/D-195/D-196); food sources beyond existing rules remain open.
- D-04/D-295: Goods ownership, stock allocation and settlement details remain
  open. D-296: How a homeless finder receives chest coins remains open.
- D-347 funding change: exact coin costs for house upgrades; what "costs"
  include for queen-funded new buildings and workplace upgrades (coins,
  materials, or both); source/settlement timing; and reconciliation with
  D-310/D-311/D-314/D-315/D-321/D-322 remain open.
- Prices for any future goods not yet named in D-79/D-317 remain open. All
  currently named goods have base prices (food/raw wood/iron/stone D-317;
  crafted goods D-79/D-299), and D-267 specifies trading-skill effects on
  actual sale prices.

## Needed data-contract fields
- Household budget (exists).
- Queen spending totals exist; the contract's obsolete `dailyBudget` needs a
  separately agreed revision (D-91).
- Price/trade fields if exposed (TBD).

## Sources
- `roles/01-game-designer.md`: D-01, D-02, D-05, D-06, D-17, D-42, D-43, D-44, D-47
- `first-draft.md`: lines 38-39, 58-60, 77-82
