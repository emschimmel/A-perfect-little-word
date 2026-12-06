# Market (proposal)

Status: `Proposed` (D-51), related D-04/D-33

## Rules
- Trading requires a market (D-33 existing).
- There is no market at game start. A first market is built automatically when
  enough resources are available; its exact construction conditions remain open
  (draft). A household with sufficient materials funds its construction
  (D-315); selection among eligible households and builder selection remain open.
- Workers may stop by the market after work; the queen may also buy at markets.
- A buyer only buys when there is a seller offering something.
- The seller chooses what to offer from goods available in their household,
  subject to existing queen-strictness rules (D-316). Competing sellers and
  allocation of shared stock remain open.
- Children cannot buy anything at the market (D-87).
- Selling takes a full day, buying takes no time, and sellers cannot sell what
  they do not have. Trading skill affects the seller's income (D-33).
- Seller slots follow D-312: one at levels 1–5, two at 6–10, three at
  11–15, four at 16–19 and five at 20 or higher.
- A seller who works at the market with goods offered qualifies for the
  day-end trading skill roll even if nothing sells; merely buying does not
  qualify (D-270/D-280).
- The market counts as used on a day when a seller works there offering goods,
  even if nothing sells (D-287).
- For each unit, multiply its base price by `(100 + max(0, t − 1)) / 100`
  where `t` is the seller's trading skill (0–40), then round to the nearest
  whole coin, rounding halves up (D-267). Listed crafted-goods prices are
  base prices. The buyer pays the resulting price to the seller.
- Food, raw wood, raw iron and raw stone each have a base price of 10 coins
  per unit (D-317).
- Neither buyer nor seller pays a separate market fee; the buyer pays the sale
  price to the seller (D-235).
- The seller's household receives sale proceeds, with housing-tax debt repaid
  first. Workers earn coins through sales rather than additional coin wages;
  another household's purchase transfers existing money, while a queen
  purchase injects money (D-229/D-295). Goods ownership and stock allocation
  remain open.
- No market buying/selling at night.
- Food purchases enter the buyer's household or the queen's main-building
  inventory only on physical delivery; an arrival at 18:00 precedes dinner
  (D-176/D-177/D-196). Other purchased goods' destination and trade settlement
  details remain open (D-51).
- Crafted tools are sold via markets, and prices for listed crafts are in
  [crafted-goods.md](crafted-goods.md) (D-79).
- Workers who want to buy have priority over the queen. She buys last and is
  likely to buy unsold goods at day end; she has no spending limit (D-86/D-91).
  Roll a seeded independent 75% purchase chance for each remaining offered
  unit (D-318); market access and offer order remain open.

## Mockup interior (presentation only)
- The market is hidden in the starter village. A mockup-only "Voorbeeldgebouwen
  tonen" checkbox reveals the market and crafting huts without counting them as
  built.
- Clicking the market opens an overview with the number of stalls and the
  resources offered. Each stall names its seller, the amount offered and the
  amount sold; buyers animate from the edge to the relevant stall and leave.
- The queen visits at the end of the market day (D-86). A mockup button can show
  her visit immediately. Outside 07:00–19:00 the stalls remain as an overview but
  the overlay is marked closed, with no buyers or queen, matching the no-night-
  trading rule. The seller names, stock, sold amounts and queen timing are demo
  values; they do not decide seller selection, prices, ordering or end-of-day
  trading (all still open above).

## Open (`TODO(design)`)
- Base-price determination for other goods without listed prices.
- Seller selection and stock allocation among competing sellers; sellers may
  offer items created by their trades, including tools (draft/D-79/D-316).
- Additional tradeable goods beyond the items and food already identified.
- "After work" timing window.
- D-86/D-318: How are workers and offers ordered? How does end-of-day shopping
  fit with travel, the no-night-trading rule and seller availability? Shared
  travel questions are in [travel-distances.md](travel-distances.md).

## Needed data-contract fields
- market seller present / offers
- active trade event or market activity state
- per stall: seller, resource, amount offered and amount sold, so the overview
  and bottom list can be filled
- buyer presence and target stall, plus whether the queen has visited (optional;
  the mockup animates these)
- household resource delta/money delta (via simulation)

These fields are not in `shared/data-contract.md` yet; propose a versioned
addition rather than reading market state in the view.
