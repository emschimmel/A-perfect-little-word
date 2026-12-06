# Resources and items

Status: `Proposed`

## Purpose
Define resource types, produced items, and storage rules.

## Confirmed / recorded rules
- Gatherable objects include trees, iron, stones, edible wild animals and edible
  non-tree plants; their outputs include wood, iron, stone and food (D-71/D-74).
- The draft places gathered resources in the worker's house and checks the
  household for the raw resources needed for crafting. Exact transfer timing,
  other inventories and any exceptions remain open.
- Wood, iron and stone crafting use their respective raw materials (draft).
  Furniture, nails, bricks and other named products are distinct items (D-79).
- Storage capacity for currency and resources is infinite (D-47).
- At game start each house has 30 food (D-42), and the main building has 100
  food (D-43). Initial inventory for houses built later remains open.
- Crafts, prices, tool effects and upgrade materials are catalogued in
  [crafted-goods.md](crafted-goods.md) (D-79).

## Open (`TODO(design)`)
- D-03 `blocking`: Additional product inputs, random items, quantities and
  interactions with existing production rules remain open (D-79).
- D-14 `v1`: Workplace inventories, transfers, exceptions and whether there is a
  warehouse; capacity for money and resources is already infinite (D-47).
- Additional resources/items and food types beyond the named catalog.
- Initial food in a newly built house after game start (D-42).

## Needed data-contract fields
- House/building resource inventories (some exist in contract; review when item types are decided).
- Farm output item/resource type (proposed).

## Sources
- `roles/01-game-designer.md`: D-03, D-14, D-42, D-43, D-47
- `first-draft.md`: lines 45-47, 49, 109-124
