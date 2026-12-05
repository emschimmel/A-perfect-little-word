# Market (proposal)

Status: `Proposed` (D-51), related D-04/D-33

## Rules
- Trading requires a market (D-33 existing).
- A buyer is a paid villager who may stop by the market after work.
- A buyer only buys when there is a seller offering something.
- No market buying/selling at night.
- Buying increases the bought resource in the buyer's household storage and decreases money by price (exact values TBD).

## Open (`TODO(design)`)
- Price determination.
- Seller selection and stock.
- Which resource is bought/sold.
- "After work" timing window.

## Needed data-contract fields
- market seller present / offers
- active trade event or market activity state
- household resource delta/money delta (via simulation)
