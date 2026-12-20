# Resources and items

Status: `Decided` (D-380/D-685); no open questions.

## Purpose
Define resource types, produced items, and storage rules.

## Confirmed / recorded rules
- Gatherable objects include trees, iron, stones, edible wild animals and edible
  non-tree plants; their outputs include wood, iron, stone and food (D-71/D-74).
- The draft places gathered resources in the worker's house and checks the
  household for the raw resources needed for crafting. Exact transfer timing
  and exceptions are closed by D-362/D-380: no other transfers or exceptions.
- Every profession (unless paid by the queen) carries resources home; currency
  is treated as another carried resource (D-357). Carry capacity is unlimited in
  v1; carried resources/currency are added to household stock on arrival home
  (D-362), with existing 18:00 meal-delivery ordering where relevant. Carried
  items stay with the carrier in transit; if the carrier dies they transfer
  without loss to that carrier's household stock (D-364). Queen-paid food wages
  remain direct household-stock delivery (D-242/D-306).
- Crafting buildings have no storage. Materials needed for crafting are taken
  from the household of the worker who needs them to craft the desired items
  (D-348).
- Households store resources and crafted goods; v1 has no separate shared
  warehouse (D-325). Queen stock, coop food, market offers and items in transit
  remain subject to their own rules. Goods offered for sale are reserved from
  household stock (D-358).
- Food from collected plants goes to the gatherer's household (D-154); gathered
  food becomes available in the household inventory when brought home (D-171).
  An exceptionally homeless villager cannot gather food
  until housed again (D-170); already-gathered food is lost (D-380).
- Farm food belongs to the producing farmer's household and enters its
  inventory when physically brought home (D-174).
- Wood, iron and stone crafting use their respective raw materials (draft).
  Furniture, nails, bricks and other named products are distinct items (D-79);
  each crafting output unit is one item, with inputs as in D-297/D-298.
- Storage capacity for currency and resources is infinite (D-47).
- Ordinary food does not spoil at any storage location in v1 (D-156/D-157);
  chickens cannot die and eggs do not expire (D-351/D-352).
- Food remains one gameplay resource; subtype amounts always sum to the existing
  food total and do not change consumption, eligibility, price or any other rule
  (D-685). Subtypes are shown only in fridges, market stalls, coop chests and
  farm stock. Elsewhere the UI continues to show food.

| Source | Food subtype |
|---|---|
| Cow farm | Milk |
| Collected eggs | Eggs |
| Chicken farm; coop chest, including surplus-hen food | Chicken legs |
| Pig farm; hunted wild animals | Meat |
| Goat farm | Cheese |
| Sheep farm | Lamb |
| Grain farm | Bread |
| Potato farm | Potato |
| Corn farm | Corn |
| Gathered plants | Vegetables |

- Food consumption removes random subtype units. The composition RNG is saved
  separately from gameplay randomness. Existing saves without subtype data are
  migrated deterministically; their aggregate food totals do not change (D-685).
- At game start each starter house has 4 days of food for its residents (2 adults = 80, D-429; was 30 in D-42), and the main building has 100
  food (D-43). Houses built after game start begin with zero food (D-155);
  they have no other initial inventory (D-380).
- Crafts, prices, tool effects and upgrade materials are catalogued in
  [crafted-goods.md](crafted-goods.md) (D-79).

## Closed questions
- D-03/D-14: decided by D-79, D-297–D-301, D-310, D-313, D-325, D-348, D-362 and D-380.
- Additional gameplay resources/items: none beyond the existing resource and
  `crafted-goods.md` catalogues. Food subtypes are storage/presentation details,
  not separate gameplay resources or trade items (D-380/D-685).
- Initial non-food inventory of a new house: none (D-380).

## Needed data-contract fields
- House/building resource inventories (some exist in contract; review when item types are decided).
- Farm output item/resource type (proposed).

## Sources
- `roles/01-game-designer.md`: D-03, D-14, D-42, D-43, D-47, D-685
- `first-draft.md`: lines 45-47, 49, 109-124
