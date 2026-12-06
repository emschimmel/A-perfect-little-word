# Skills (proposal)

Status: D-68/D-70–D-73 confirmed; detailed effects remain open.

## Rules
- A child becomes an adult upon reaching level 10 in any skill, including
  building efficiency. An adult can work in a profession at skill level 1
  (D-77); the former work thresholds in D-30 no longer apply.
- At the end of a day in which a gatherer actually collected a specific
  resource, roll once for that worker's corresponding skill: 1% chance of
  gaining one level. No resource collected means no roll (D-68). This is
  separate from studying at school.
- Every skill has a hard maximum of level 40 regardless of how it is learned;
  no increase can exceed it. A successful level-up roll at level 40 has no
  effect (D-70/D-73).
- At the end of a day spent working in a crafting-category profession, the
  worker has one 1% chance to gain a level in the relevant skill (D-72).
  Count actual skill levels gained from these rolls across all workers at the
  same building. On the fifth gain, that building automatically gains one level
  without extra construction time or resources, and its counter resets to zero.
  A successful roll at a capped skill is not a level gain and does not count.
  Existing building maxima still apply.
- Adults can learn in school instead of working (draft).
- Skills affect job fit and productivity (details open).
- The 11 listed skills are wood/iron/stone working and building efficiency
  (crafting); wood/iron/stone gathering (gathering); hunting and farming (food);
  trading and teaching (support). D-35 confirms the categories and display order.

## UI rules
- Worker table shows skills; when there are more skills than shown, `+N meer` is clickable and expands to show the rest.

## Open (`TODO(design)`)
- Effect per level (D-10 table).
- How skill match affects wages/output.
- Whether any skills beyond the 11 listed are needed.
- D-72: Does a crafting worker count as having worked when insufficient inputs
  prevent production? How is building-efficiency work associated with a
  building for the shared counter?
- D-72: How does automatic upgrading interact with simultaneous manual upgrades
  and their progress? What happens to the counter when the building is already
  at its maximum level? How are multiple workers' gains ordered?

## Needed data-contract fields
- full skill list per worker (already in contract as `skills`)
- optional UI can keep collapsed/expanded state client-side
- The per-building gain counter and RNG state are simulation/persistence state;
  decide separately whether the UI needs them before changing the contract.

See [gathering-discovery.md](gathering-discovery.md) for collection and discovery.
