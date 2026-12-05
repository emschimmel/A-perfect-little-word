# Population / lifecycle

Status: `Proposed`

## Purpose
Define birth, aging, adulthood, death, and adoption.

## Confirmed / recorded rules
- 4 starters: 2 male, 2 female, 4 random skills (draft line 42).
- Starter placement: 2 houses with 1 male + 1 female each (D-29).
- When a man and woman live in a house they can make a child (takes 1 day) (draft line 69, D-09 open for details).
- A child can never live without at least 1 adult in the home (D-37).
- If a child remains in a house without parents it dies after 1 day (D-45).
- Another house with a spare resident slot can adopt an orphan by paying 100 currency to the queen and having enough food to support the child (D-45).
- No house for 2 days -> worker death (D-36).
- No money and no food for 2 days -> death (D-36).
- Queen cannot die (D-20/D-44).

## Open (`TODO(design)`)
- D-09 `v1`: When does a couple try for a child (probability, cooldown, food/money/space conditions)?
- D-37 details: "adult in the home" exact rule during moves/deaths same tick.
- Aging/adulthood threshold (when child becomes adult worker).
- Gender representation details beyond draft (be respectful/consistent; follow design decisions).

## Needed data-contract fields
- Worker age kind (adult/child exists).
- Household adult/child counts (exist).
- Orphan/adoption state is likely internal sim state; may need event/log visibility.

## Sources
- `roles/01-game-designer.md`: D-09, D-20, D-29, D-36, D-37, D-45
- `first-draft.md`: lines 42-43, 69-76
