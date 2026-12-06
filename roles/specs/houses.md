# Houses (proposal)

Status: `Proposed` (D-14, D-36, D-37, D-45, D-47)

## Rules
- House is a residence (not workplace).
- Level 1 holds 2 residents; max 6 resident slots at max level; max house level 10 (D-46).
- Storage capacity for currency/resources is infinite (D-47).
- A house collapses only when no workers live in it after 2 days with no one living in it (D-36).
- No house for 2 days -> worker death (draft line 74).
- A child can never live without at least 1 adult in the home (D-37).
- If a child remains in a house without parents it dies after 1 day; another house with spare resident slot can adopt by paying 100 currency to the queen and having enough food to support the child (D-45).
- House names are renameable (D-53 proposed).
- House table columns: name, level, resident capacity, inventory, household
  budget, residents, cats, and an unlabeled cat-add action column. List resident
  and cat names on separate lines; sort houses by level descending.

## Open (`TODO(design)`)
- Household tax and spending limits (D-02); inheritance is separately open (D-17).
- Construction/upgrade costs per level (D-07).
- Move/adoption flow details.

## Needed data-contract fields
- `emptyDays` (for collapse timing)
- resident/adult counts (already present)
- household budget/resources (already present)
