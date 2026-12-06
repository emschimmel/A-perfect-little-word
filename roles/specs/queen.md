# Queen (proposal)

Status: D-44/D-54 confirmed; shopping details remain open (D-05/D-06).

## Rules
- Queen lives in the main building and cannot die (draft).
- Queen is the source of currency entering the world (D-44).
- Queen buys items she likes and prefers people not starve (D-44, details open).
- **Queen strictness** setting controls how much she directs villagers (D-54 confirmed):
  - Friendly/low: people decide jobs/tasks themselves.
  - Middle: queen sometimes assigns/steers, but tolerates own choices.
  - Strict/high: queen decides who works where and what everyone does.

## Open (`TODO(design)`)
- Shopping list, budget, buy frequency (D-05/D-06).
- Exact assignment algorithm per strictness level.
- Which decisions queen can override (job, learning, buying, building).
- UI/control location and default strictness.

## Needed data-contract fields
- `queenStrictness` (0-100 or enum)
- queen budget/spending fields (when D-05 resolved)
