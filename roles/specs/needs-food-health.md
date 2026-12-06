# Needs / food / health

Status: `Proposed`

## Purpose
Define daily needs, starvation, and death conditions.

## Confirmed / recorded rules
- Base food rates (D-39/D-43): adult eats 10 food/day, child eats 5 food/day, queen eats 20 food/day.
- At game start, every house has 30 food (D-42); the main building starts with
  100 food (D-43). Starting inventory for houses built later remains open.
- Each mouse close enough to a house consumes 5 food from that household every
  night (D-89); proximity, insufficient food and ordering are not yet defined.
- No money and no food for 2 days -> death (draft lines 58-59).
- No house for 2 days -> worker death (draft line 74).
- Queen cannot die.
- A child normally needs an adult in the home (D-37). The queen-directed
  transfer exception has a two-day no-adult timer; the separate one-day
  parentless rule can also apply (D-104/D-105). See
  [population-lifecycle.md](population-lifecycle.md) for timer and adoption
  details.

## Open (`TODO(design)`)
- D-09 covers food production and storage details beyond base rates.
- Exact timing: when in day is food consumed; when is death checked.
- Does "no money and no food" mean both missing for same 2-day window?
- How do D-37 and D-45 interact when a child has no parents at home but another
  adult is present?
- Health/sickness system (not mentioned; do not invent).

## Needed data-contract fields
- Food in house storage (exists).
- Days-without-food / days-without-house counters likely internal; expose only if needed for UI/events.

## Sources
- `roles/01-game-designer.md`: D-09, D-37, D-39, D-42, D-43, D-45
- `first-draft.md`: lines 74-76
