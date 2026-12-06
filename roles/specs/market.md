# Market (proposal)

Status: `Proposed` (D-51), related D-04/D-33

## Rules
- Trading requires a market (D-33 existing).
- There is no market at game start. A first market is built automatically when
  enough resources are available; its exact construction conditions remain open
  (draft).
- Workers may stop by the market after work; the queen may also buy at markets.
- A buyer only buys when there is a seller offering something.
- Children cannot buy anything at the market (D-87).
- Selling takes a full day, buying takes no time, and sellers cannot sell what
  they do not have. Trading skill affects the seller's income (D-33).
- No market buying/selling at night.
- A worker's purchase increases the bought resource in the household storage
  and decreases its budget by the price (D-51, proposed). The queen's purchase
  destination and settlement details are not yet specified.
- Crafted tools are sold via markets, and prices for listed crafts are in
  [crafted-goods.md](crafted-goods.md) (D-79).
- Workers who want to buy have priority over the queen. She buys last and is
  likely to buy unsold goods at day end; she has no spending limit (D-86/D-91).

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
- Price determination for goods without listed prices, and interaction between
  listed prices and trading skill.
- Seller selection and stock allocation; sellers may offer items created by
  their trades, and the catalog includes market-sold tools (draft/D-79).
- Additional tradeable goods beyond the items and food already identified.
- "After work" timing window.
- D-86: How are workers ordered, which unsold items does the queen choose and
  with what probability and quantity? How does end-of-day shopping fit with
  the existing no-night-trading rule and seller availability?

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
