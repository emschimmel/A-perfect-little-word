# Professions / jobs (proposal)

Status: `Proposed` (D-10, D-25, D-41, D-54)

## Rules
- Workers perform jobs at workplaces (gathering, crafting, hunting, farming, teaching, selling etc.).
- Queen strictness influences assignment (D-54 confirmed; exact algorithm open).
- Job choice should consider skill/learning (D-25/D-10, details open).
- The draft identifies wood/iron/stone gatherers, hunters, farmers,
  wood/iron/stone crafters, builders, teachers and market sellers. Farming and
  hunting are food skills; trading and teaching are support skills (D-35).
- Only teachers and builders receive a fixed payment, of 15 food per worker
  per day. Its provider depends on queen strictness (D-139; see
  [economy-money.md](economy-money.md)).

## Open (`TODO(design)`)
- Any professions or workplace mappings beyond those already named.
- Assignment rules (autonomous vs queen-directed).
- Non-fixed income and the remaining food-payment mechanics (D-01/D-139).

## Needed data-contract fields
- current job/profession (already in worker snapshot)
- workplace assignment (already in worker/building snapshots)
- optional assignment source/reason (debug/UI later)

## Visual/assignment note (proposed)
- Each villager appears in only one place at a time (walking, working, at market, in school/playground, or inside house). Only jobless villagers walk around during the day.
