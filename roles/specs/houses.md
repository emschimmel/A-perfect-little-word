# Houses (proposal)

Status: `Proposed` (D-14, D-36, D-37, D-45, D-47)

## Rules
- House is a residence (not workplace).
- Resident capacity: levels 1–2: 2; 3–4: 3; 5–6: 4; 7–9: 5;
  level 10: 6. Maximum house level is 10 (D-46/D-142).
- Storage capacity for currency/resources is infinite (D-47).
- Housing tax is paid to the queen; its amount and collection rules remain open
  (D-02/D-138).
- A house collapses only when no workers live in it after 2 days with no one living in it (D-36).
- A house is empty when no people are assigned to live there, not merely when
  its residents are away; evaluate daily and on the stated events (D-88).
- A child-only house is not vacant and cannot collapse from vacancy solely
  because it has no adult resident (D-144); child-safety rules still apply.
- No house for 2 days -> worker death (draft line 74).
- A child normally cannot live without at least 1 adult in the home (D-37).
  After a queen-directed transfer to a house without an adult, the child can
  wait two in-game days for an adult to move in before dying (D-104), but the
  one-day parentless-child rule can still apply (D-105). Both timers start on
  entry; D-113/D-114 settle their specified simultaneous completion cases.
- At more strict, a house already containing two children cannot have another
  child added. Very and extremely strict handling of children and household
  payments is specified in D-92; transfer and timing details remain open.
- If a child remains in a house without parents it dies after 1 day; adoption
  costs 100 coins paid to the queen and requires one day's food for all
  residents, including the child and any incoming adopting adult
  (D-45/D-109/D-110).
- House names are renameable (D-53 proposed).
- When residents add at least five furniture items per current resident, the
  house gains one level and the counter resets. A woman's willingness to have
  another child and tolerance for food/money risk increase (D-80).
- House table columns: name, level, resident capacity, inventory, household
  budget, residents, cats, and an unlabeled cat-add action column. List resident
  and cat names on separate lines; sort houses by level descending.

## Open (`TODO(design)`)
- Household tax amount and collection rules, and spending limits (D-02);
  inheritance is separately open (D-17).
- Construction/upgrade costs per level (D-07).
- Move/adoption flow details.
- Vacancy counter boundaries and reset timing remain open (D-88).
- D-80: Furniture ownership and counter timing, household-size changes, maximum
  house level, material requirements and birth-risk interactions.

## Needed data-contract fields
- `emptyDays` (for collapse timing)
- resident/adult counts (already present)
- household budget/resources (already present)
