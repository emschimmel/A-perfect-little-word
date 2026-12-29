# Houses

Status: `Decided` (D-14, D-36, D-37, D-45, D-47, D-385). Strictness and
family-transfer details live in `population-lifecycle.md` (D-92); construction
project selection/cancellation lives in `construction-upgrades.md`.

## Rules
- House is a residence (not workplace).
- Resident capacity: levels 1–2: 2; 3–4: 3; 5–6: 4; 7–9: 5;
  level 10: 6. Maximum house level is 10 (D-46/D-142).
- Houses with capacity for two or three bedrooms have two above-ground
  floors; the third floor appears from four bedrooms (D-907).
- Bedroom presentation keeps the adult pair together and gives each child
  living at home a separate bedroom, including after adulthood (D-852/D-872).
  An additional attic floor contains bedrooms. This does not change resident
  capacity. Known parent-child relationships, the recorded birth or immigrant
  family home, and the recorded adoptive home identify grown children for this
  presentation even when their parents are absent. When an older save lacks
  those records, the relationship remains unknown.
- Storage capacity for currency/resources is infinite (D-47).
- Housing tax is 1 coin per adult per in-game day, paid from the household
  budget to the queen (D-138/D-226); children owe none (D-227). Assess at
  00:00 for adults assigned then, including initial day 1 after setup and after
  resolved simultaneous residence changes and receipts (D-232/D-238). If no one
  lives in the house (no assigned adults), no housing tax is due (D-349). If
  the household cannot pay in full, it pays what is available and owes the rest
  as debt; no eviction (D-169/D-228). Incoming money repays debt before other
  spending (D-229); debt has no interest (D-231) and remains with the house when
  residents move (D-233); remaining debt is forgiven when the house collapses
  (D-234).
- The queen decides wage-related tax exemptions before 00:00. They remain
  fixed despite later work or food changes; someone exempted who later receives
  a full food wage is charged against their 00:00 house under D-248. No tax is
  refunded if a non-exempt person later goes unpaid (D-241/D-249).
- A house collapses only when no workers live in it after 2 days with no one living in it (D-36).
- Measure two full consecutive in-game days from becoming vacant; assignment
  at or before the 48-hour deadline ends that vacant period, and a later
  vacancy starts a new one. At the deadline, process assignment first
  (D-281/D-282).
- When a vacant house collapses, its remaining household money and goods go
  to the queen's main building (D-331); its unpaid tax debt is forgiven
  (D-234) and cats follow D-199.
- A house is empty when no people are assigned to live there, not merely when
  its residents are away; evaluate daily and on the stated events (D-88).
- A child-only house is not vacant and cannot collapse from vacancy solely
  because it has no adult resident (D-144); child-safety rules still apply.
- No house for 2 days -> worker death (draft line 74).
- A resident cannot be evicted; normal moves require an available house and do
  not cause homelessness. There are no exceptional causes in v1 (D-385).
- A child normally cannot live without at least 1 adult in the home (D-37).
  After a queen-directed transfer to a house without an adult, the child can
  wait two in-game days for an adult to move in before dying (D-104), but the
  one-day parentless-child rule can still apply (D-105). Both timers start on
  entry. An assigned adult prevents the parentless death without adoption;
  an adult move at the one-day deadline is processed first (D-334). D-114
  specifies the two-day deadline.
- At more strict, a house already containing two children cannot have another
  child added. Very and extremely strict handling of children and household
  payments is specified in D-92; transfer and timing details are handled in `population-lifecycle.md`.
- If a child remains in a house without parents or another assigned adult the
  one-day parentless death rule can apply (D-45/D-334). Official adoption
  costs 100 coins paid to the queen and requires one day's food for all
  residents, including the child and any incoming adopting adult
  (D-45/D-109/D-110).
- House names are renameable (D-53 proposed).
- Seven newly added luxury items of any category give the house one level,
  subject to the level-10 maximum. Carry surplus additions toward the next
  level; items removed before contributing to an upgrade no longer count
  (D-717). At level 10 discard the upgrade counter and stop counting; the
  items remain and other D-80 effects are unchanged (D-292). A woman's
  willingness to have another child and tolerance for
  food/money risk increase (D-80).
- House table columns: name, level, resident capacity, inventory, household
  budget, residents, cats, and an unlabeled cat-add action column. List resident
  and cat names on separate lines; sort houses by level descending.

## Closed questions (D-385)
- Spending: no household spending limit; no property outside household stock in v1.
- House upgrade cost: the household pays 10 coins x the new level plus the D-310 materials; upgrades to levels 2 and 3 need wood only (D-520). Existing committed project requirements remain fixed.
- Moves: the queen assigns an available house; the move takes effect at 00:00. Adoption follows D-45/D-109/D-110 without extra steps.
- Furniture belongs to the house and stays when residents move. D-717 replaces
  the furniture-only upgrade threshold and counter-reset rule.
- Birth chance and risk tolerance (D-80) are evaluated at the daily check using current furniture and residents.
- Construction project selection and cancellation: see `construction-upgrades.md`.

## Needed data-contract fields
- `emptyDays` (for collapse timing)
- Housing-tax debt if displayed; request a versioned contract change. Debt is
  engine state regardless of whether the UI exposes it (D-228–D-234).
- resident/adult counts (already present)
- household budget/resources (already present)
