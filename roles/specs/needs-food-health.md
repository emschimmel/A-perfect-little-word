# Needs / food / health

Status: `Proposed`

## Purpose
Define daily needs, starvation, and death conditions.

## Confirmed / recorded rules
- Base food rates (D-39/D-43): adult eats 10 food/day, child eats 5 food/day, queen eats 20 food/day.
- Starting food: every house starts with 30 food (D-42); main building starts with 100 food (D-43).
- No money and no food for 2 days -> death (D-36).
- No house for 2 days -> worker death (D-36).
- Queen cannot die.
- A child can never live without at least 1 adult in the home (D-37); orphan-without-adult dies after 1 day (D-45).

## Open (`TODO(design)`)
- D-08 includes "food need" table details beyond base rates.
- Exact timing: when in day is food consumed; when is death checked.
- Does "no money and no food" mean both missing for same 2-day window?
- Health/sickness system (not mentioned; do not invent).

## Needed data-contract fields
- Food in house storage (exists).
- Days-without-food / days-without-house counters likely internal; expose only if needed for UI/events.

## Sources
- `roles/01-game-designer.md`: D-08, D-36, D-37, D-39, D-42, D-43, D-45
- `first-draft.md`: lines 74-76
