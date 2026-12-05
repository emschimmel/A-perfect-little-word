# Resources and items

Status: `Proposed`

## Purpose
Define resource types, produced items, and storage rules.

## Confirmed / recorded rules
- Core gatherable resources mentioned: wood, iron, stone, food (draft).
- Gatherers bring resources to their house (draft line 45).
- Storage capacity for currency and resources is infinite (D-47).
- Main building starts with 100 food (D-43). Every house starts with 30 food (D-42).

## Open (`TODO(design)`)
- D-03 `blocking`: What do forges, stone masons and wood workers produce? Raw resource -> finished item? names/values? sold to queen or consumed by building?
- D-14 `blocking`: House storage limits/caps (partially answered by D-47: infinite) but item/resource categories still need definition.
- Which resources/items exist (food types, luxury items, tools, building materials).
- Whether processed goods are separate item types from raw resources.

## Needed data-contract fields
- House/building resource inventories (some exist in contract; review when item types are decided).
- Farm output item/resource type (proposed).

## Sources
- `roles/01-game-designer.md`: D-03, D-14, D-42, D-43, D-47
- `first-draft.md`: lines 45-47, 49, 109-124
