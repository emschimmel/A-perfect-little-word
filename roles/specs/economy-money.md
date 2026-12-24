# Economy / money

Status: `Decided` (D-391)

## Purpose
Define how currency enters, moves, and leaves the village.

## Confirmed / recorded rules
- Money is shared as a **household budget** (draft lines 77-82); children cannot
  buy at markets (D-87).
- On a resident's death, household money and goods remain with the household;
  no personal inheritance is distributed (D-330). When a vacant house
  collapses, its remaining money and goods transfer to the queen's main
  building (D-331); other disappearance cases: D-389.
- Each of the four starting adults receives 100 coins, pooled into each
  household: 200 coins per starting house before initial tax (D-146/D-319).
- A newly adult child moving out for the first time transfers 100 food from
  the old household to the destination, waiting if it has less (D-781). Other
  movers take no food; movers take no money or materials (D-427 Q12).
- Starting budgets, the queen's purchases and gathering
  chests are the recorded sources of household money (D-146/D-44/D-84).
  The **queen** injects currency through purchases (D-44); she wants to spend
  heavily regardless of her needs and has no spending limit (D-91). Gathering
  chests give 1,000 coins on a successful 0.5% roll per object actually
  gathered; credit the finder's current household at collection, with ordinary
  debt repayment (D-84/D-296). A finder without a house: D-391.
- Workers earn coins by selling their goods at markets, not through additional
  coin wages. The buyer pays the seller's household, with ordinary debt
  repayment. Another household's purchase transfers existing money; a queen
  purchase injects money. There are no market sales before a market exists
  (D-295).
- The queen buys only at markets, after workers, and is likely to buy unsold
  goods at day end (D-86).
- Food bought at a market becomes available to the buyer's household only
  after the buyer physically brings it home (D-176); an arrival at 18:00 is
  processed before the evening meal (D-177). The D-781 moving-food transfer
  occurs when the newly adult child's move completes.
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
  D-714 permits a wage worth more than 15 points if whole food items cannot
  otherwise make exactly 15 without using protected previous wages. Settlement
  and wage forecasts use the same whole-item allocation; transferred food
  keeps its subtype and the entire paid amount remains protected.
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
  The queen uses a provisional work estimate that does not commit the
  workers' actual morning choices (D-480).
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
  immediately from that receipt before other spending (D-229); a mover brings
  no allowance (D-427 Q12). No interest is charged (D-231).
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
- At game start, the main building has 100 food (D-43) and each starter house has 4 days of
  food for its residents (2 adults = 80, D-429; was 30 in D-42). The queen starts with no other goods (D-320); her money remains
  unlimited. Houses built later start with zero food (D-155).

## Closed questions (D-391)
- Chest finder without a house: not possible through a rule in v1 (D-385); in
  an exceptional case the 1,000 coins go to the main building.
- Wage planning: the morning plan (D-307) reserves the food wage for teachers
  and builders from main-building stock; a shortage does not change the day's
  choice and follows D-139.
- The queen has no food sources beyond her finite stock and market purchases
  (D-173/D-195/D-196).
- Household spending limits: D-385. Goods ownership and settlement: D-388.
  Construction costs: D-386. Prices: D-79/D-317 (only named goods exist, D-380).
  Other household disappearance: D-389. Queen shopping: D-354/D-355/D-318.
- Same-time event ordering for meals, tax, wage and market is tracked under
  DQ-05.

## Needed data-contract fields
- Household budget (exists).
- Queen spending totals exist; the contract's obsolete `dailyBudget` needs a
  separately agreed revision (D-91).
- Price/trade fields if exposed (TBD).

## Sources
- `roles/01-game-designer.md`: D-01, D-02, D-05, D-06, D-17, D-42, D-43, D-44, D-47
- `first-draft.md`: lines 38-39, 58-60, 77-82

## D-431/D-453 purchase order

At zero risk, food up to the 2-day market reserve takes priority over upgrade
materials. At higher risk, households may buy housing materials first, subject
to the risk-scaled food-money reserve; at maximum risk no food-money reserve
remains (D-422/D-453).
