# Economy / money

Status: `Proposed` (rules partially confirmed)

## Purpose
Define how currency enters, moves, and leaves the village.

## Confirmed / recorded rules
- Money is shared as a **household budget**; any resident may spend it (draft
  lines 77-82).
- The **queen** is the source of currency entering the world (D-44). She buys anything she likes and prefers people not starve.
- Storage capacity for currency/resources is infinite (D-47).
- Main building starts with 100 food (D-43). Every house starts with 30 food (D-42). (Food is not money, but starting economy context.)

## Open (`TODO(design)`)
- D-02 `blocking`: Where does money leave? Taxes/market fees sink, who receives tax, is it destroyed.
- D-05 `v1`: Queen shopping list, how much she buys per day, how main-building level raises cap.
- D-06 `v1`: Starting money per adult/starter house; whether equal; queen starting goods/money.
- Household budget details beyond any resident's ability to spend: limits and
  queen interactions. Inheritance is a separate open question (D-17).
- D-39/D-40/D-41 interaction: wage/income model vs produced goods.
- Prices for food/wood/iron/stone/luxury items.

## Needed data-contract fields
- Household budget (exists).
- Queen budget/spend amount (proposed).
- Price/trade fields if exposed (TBD).

## Sources
- `roles/01-game-designer.md`: D-01, D-02, D-05, D-06, D-17, D-42, D-43, D-44, D-47
- `first-draft.md`: lines 38-39, 58-60, 77-82
