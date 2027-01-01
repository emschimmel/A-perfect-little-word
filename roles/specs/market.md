# Market

Status: `Decided` (D-51, D-388), related D-04/D-33

## Rules
- Trading requires a market (D-33 existing).
- Free newspaper gifts are an exception to market-only household transfers,
  limited to acute need; normal provisioning and income still require the
  market (D-800/D-803/D-809–D-811). See `weekly-newspaper.md`.
- A built, working market is present at the start of every new game (D-502).
  Existing saved games are unchanged.
- Workers may stop by the market after work; workers may buy until 10 in-game
  minutes before market closing (D-354). The queen may also buy at markets.
- A market closes when the first seller needs to leave so they can be home in
  time for dinner (D-354).
- A seller whose offered goods sell out leaves for home immediately, vacates
  their stall and does not return to sell that day (D-465). Recalculate closing
  from the remaining sellers; a queen already waiting waits until ten minutes
  before the new closing time (D-466). When the last seller sells out, the
  market closes immediately (D-467).
- A buyer only buys when there is a seller offering something.
- The seller chooses what to offer from goods available in their household,
  subject to existing queen-strictness rules (D-316). Competing sellers and
  stock allocation: D-355/D-388.
- A seller at the market may also buy there; spend money carried first, then
  household money, so they may return home without money (D-354).
- Children cannot buy anything at the market (D-87).
- Selling takes a full day, buying takes no time, and sellers cannot sell what
  they do not have. Trading skill affects the seller's income (D-33).
- D-432 (supersedes D-359's "no limit"): a market has at most 10 sale places.
  D-433 assigns 4 priority places (one each for food, wood, stone and iron) and
  6 free places. A matching-kind seller has precedence for its priority place
  while present; if no matching seller is present, any other seller without a
  place may use it first-come, first-served. Free places are also first-come,
  first-served. When potential offers exceed all markets' places, another market
  is built (existing construction trigger). The last market never collapses from
  disuse; extra markets collapse after 2 unused days (D-31). D-434: every
  market trades. A seller goes to the market closest to their home (walking
  time, lowest ID on ties); the seller living closest to a market has
  precedence there; the 10 places / 4 priority places apply per market. The
  queen visits reachable markets sequentially under D-435–D-437.
- A seller who works at the market with goods offered qualifies for the
  day-end trading skill roll even if nothing sells; merely buying does not
  qualify (D-270/D-280). Closing the market and returning home does not
  erase a seller's work already performed that day.
- The market counts as used on a day when a seller works there offering goods,
  even if nothing sells (D-287).
- For each unit, multiply its base price by `(100 + max(0, t − 1)) / 100`
  where `t` is the seller's trading skill (0–40), then round to the nearest
  whole coin, rounding halves up (D-267). Listed crafted-goods prices are
  base prices. The buyer pays the resulting price to the seller.
- Food, raw wood, raw iron and raw stone each have a base price of 10 coins
  per unit (D-317).
- Food prices are per food point. Eggs, apples and pears are reserved and sold
  as whole five-point items; an offer never takes more than the household's
  saleable surplus. The queen's independent purchase roll applies once per
  offered item (D-318/D-698/D-712).
- Neither buyer nor seller pays a separate market fee; the buyer pays the sale
  price to the seller (D-235).
- The seller's household receives sale proceeds, with housing-tax debt repaid
  first. Sale money is received by the seller's household once the seller returns
  home (D-354). Workers earn coins through sales rather than additional coin
  wages; another household's purchase transfers existing money, while a queen
  purchase injects money (D-229/D-295). Goods belong to the seller's household (D-388).
- No market buying/selling at night.
- Food purchases enter the buyer's household or the queen's main-building
  inventory only on physical delivery; an arrival at 18:00 precedes dinner
  (D-176/D-177/D-196). Other purchased goods go to the buyer's household on arrival home (D-388).
- Crafted tools are sold via markets, and prices for listed crafts are in
  [crafted-goods.md](crafted-goods.md) (D-79).
- Workers who want to buy have priority over the queen. She buys last and is
  likely to buy unsold goods at day end; she has no spending limit (D-86/D-91).
  The queen physically travels to a random market 1 in-game hour before close,
  waits, and starts shopping 10 in-game minutes before close; she continues
  to the closest reachable market she can visit in time. On a subsequent market,
  arrival within the final 10 minutes means shopping immediately, before close;
  travel and return-home deadlines still apply (D-354/D-435/D-436). She visits
  each market at most once per day (D-437). She shops only from
  sellers physically present at that moment. Roll a seeded independent 75%
  purchase chance for each remaining offered unit (D-318). Unsold goods are
  goods physically offered at shopping time but not sold (D-354). Travel
  feasibility is tracked under DQ-01; ordering is D-355/D-360.

## Mockup interior (presentation only)
- The market is hidden in the starter village. A mockup-only "Voorbeeldgebouwen
  tonen" checkbox reveals the market and crafting huts without counting them as
  built.
- Clicking the market opens an overview with the number of stalls and the
  resources offered. Each stall names its seller, the amount offered and the
  amount sold; buyers animate from the edge to the relevant stall and leave.
- The queen visits at the end of the market day (D-86). A mockup button can show
  her visit immediately. Outside 07:00–19:00 the stalls remain as an overview
  but the overlay is marked closed, with no buyers or queen, matching the
  no-night- trading rule. The seller names, stock, sold amounts and queen timing
  are demo values.

## Closed questions (D-388)
- Before D-502, the first market was built automatically under D-388/D-404.
  Additional markets follow the construction rules and costs in D-386/D-310.
- Purchased non-food goods go to the buyer's household stock on arrival home;
  queen purchases go to the main building.
- Goods offered belong to the seller's household (D-316, D-358).
- Only goods in D-79/D-317 exist in v1 (D-380), so no further base prices.
- Travel feasibility is tracked under DQ-01 (travel model).

## Decided (recorded here for context)
- Base market prices for currently named goods are decided: food/raw
  wood/iron/stone 10 coins per unit (D-317), and crafted goods per D-79/D-299.
  Actual sale price applies the seller trading-skill formula D-267/D-361.
- Sellers choose what to offer from goods available in their household (D-316).
  Goods offered for sale are reserved from household stock when the seller
  commits the offer for that market day (departure/setup). Reserved goods are
  unavailable for other household use/other sellers. Unsold goods are released
  when the seller leaves market; if seller never reaches market, dies, or is
  interrupted, reservation is released immediately. Goods still at home remain
  household stock; goods already carried follow normal carry rules
  (D-358/D-362/D-363).
- Workers may buy until 10 in-game minutes before market close; queen arrives at
  a random market 1 hour before close and starts shopping 10 minutes before
  close, may continue to other reachable markets; present sellers only; sale
  money received by seller's household on seller return (D-354).
- Market closes earlier when needed so the seller with the longest travel can be
  home in time for dinner. Multiple sellers present: queen evaluates offers in
  completely random seeded order, but food has priority when she has too little
  food (<2x food needed to pay owed food wages and eat) (D-355/D-360).
- On return home, all carried money becomes household money. Carry capacity is
  unlimited in v1; carried resources/currency are added to household stock on
  arrival home (D-355/D-357/D-362). Carried goods stay with the carrier until
  arrival; if the carrier dies in transit they transfer without loss to that
  carrier's household stock, and if only interrupted the carrier keeps them
  (D-364).
- Market goods and proceeds remain the original household's property if their
  carrier moves before settlement, including on death (D-724). On collapse the
  household's property transfers to the queen (D-331). Older carried-property
  saves without an ownership ID are attributed to the carrier's household at
  load; an earlier move cannot be reconstructed if it was not recorded.
- Sellers may offer different quantities; market place limits and priority
  assignment follow D-432/D-433. Price uses D-267/D-361.
- Buyer choice: prefer lowest D-267 price; on a price tie use saved seeded RNG
  weighted by `1 + 0.01 * tradingSkill` per seller (D-356/D-362). Worker
  purchase ordering: first come, first served; ties random seeded (D-360).

## Data contract
Contract v15 exposes market opening status and, for each stall, its assigned
seller, item and price. The App also uses worker location and journey fields to
show sellers and goods only when the seller is present. Amounts offered and
sold, and a buyer's target stall, are not exposed; any addition needs the
agreed versioned contract process.

## D-433 priority places

Each market has 4 priority places (one each for food, wood, stone and iron) and 6
free places. A matching-kind seller has precedence for its priority place while
present. If no matching seller is present, another seller without a place may
use the unclaimed place first-come, first-served; free places are first-come,
first-served too. Do not invent an arrival-time tiebreaker.

The snapshot exposes the seller-to-place association through `MarketStallView`.
Assignments and physical presence are distinct: a seller travelling to or from
the market is not drawn at their assigned stall.
