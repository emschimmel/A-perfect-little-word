# Population / lifecycle

Status: `Proposed`

## Purpose
Define birth, aging, adulthood, death, and adoption.

## Confirmed / recorded rules
- 4 starters: 2 male and 2 female, with the gathering/hunting and building
  starting skills listed in the designer summary (draft).
- Starter placement: 2 houses (D-28); the composition of each house is open
  (D-16 recommends 1 male + 1 female per house).
- When a man and woman live in a house they can make a child (takes 1 day)
  (draft, D-15 open for details). A spare slot and enough food and currency
  to support the child are required (D-34/D-39).
- A child can never live without at least 1 adult in the home (D-37).
- If a child remains in a house without parents it dies after 1 day (D-45).
- Another house with a spare resident slot can adopt an orphan by paying 100 currency to the queen and having enough food to support the child (D-45).
- No house for 2 days -> worker death (draft line 74).
- No money and no food for 2 days -> death (draft lines 58-59).
- Queen cannot die (draft line 89).
- A child becomes an adult upon reaching level 10 in any skill, including
  building efficiency; adults can work with skill level 1 (D-77).

## Open (`TODO(design)`)
- D-15 `v1`: When does a couple try for a child (probability, cooldown,
  exact food/money conditions)?
- D-16: How are the starting adults assigned to the two houses?
- D-37 details: "adult in the home" exact rule during moves/deaths same tick.
- How do D-37 and D-45 interact when a child has no parents at home but another
  adult is present?
- Gender representation details beyond draft (be respectful/consistent; follow design decisions).

## Needed data-contract fields
- Worker age kind (adult/child exists).
- Household adult/child counts (exist).
- Orphan/adoption state is likely internal sim state; may need event/log visibility.

## Sources
- `roles/01-game-designer.md`: D-15, D-16, D-34, D-37, D-39, D-45
- `first-draft.md`: lines 42-43, 69-76
