# Chickens and chicken coops

Status: D-55 confirmed; D-49 group and night behavior proposed. This is a
requirements specification, not an implemented simulation.

## Animals and capacity
- A coop holds at most **15 animals total**, counting hens, chicks and its
  optional rooster. There is at most one rooster per coop; it lays no eggs (D-55).
- Chickens live in a coop, are group animals (at least 3 per group), and go
  inside at night (D-49, proposed).
- A chick stays close to its own mother on the map. Hens, chicks and roosters
  have recognizably different appearances (D-55).
- When a coop has 15 animals total, they may forage in groups of three at
  random locations near the houses. Hens, chicks and the rooster all count;
  chicks remain near their mothers, including when groups separate (D-59).

## Eggs and autonomy (D-55)
- Each hen has a **33% chance per in-game day** to lay an egg.
- Villagers decide autonomously whether to collect available eggs, free of
  charge and only while stock lasts. The queen never collects eggs.
- Each collected egg adds **5 food points** to the collector's house.
- After **2 days without eggs being collected**, all hens become broody and lay
  no eggs for **7 days**.
- This broodiness rule applies to standalone coops, not chicken farms (D-75).
- The coop table columns are name; counts of roosters, hens and chicks; eggs
  laid today, uncollected and incubating; status (normal or broody); rooster,
  hen and chick names; and an
  unlabeled actions column with buttons to add a rooster, hens and chicks and remaining
  capacity. Show names and counts on separate lines. There is no separate coop
  detail block or manual egg-collection button.
- In the HTML mockup, every rooster, hen and chick has a remove button; adding a
  rooster is available only if there is no rooster and the coop has room.
  Removing a mother leaves her chicks in the mockup without a mother, rather
  than assigning a different hen. A new mock chick requires a hen to be present.
  A coop can be removed from its actions column; after confirmation, its
  animals and eggs are removed with it.
  These editing controls do not decide the game's lifecycle rules (D-57).

## Open (`TODO(design)`, D-57)
- ❓ Does the two-day no-collection counter run when there are no eggs available,
  and when exactly does it start or reset?
- ❓ When does the seven-day broody period start and end relative to daily
  laying and collection? Can it restart immediately after seven days?
- ❓ Which villagers may collect, including children or homeless villagers;
  how do they decide, how many eggs can they collect, and does it take time or
  conflict with their daily task?
- ❓ How are competing collectors ordered and how is food credited if a
  collector's home changes?
- ❓ How do coops relate to chicken farms and their two-day care/failure rule
  (D-52)? The broodiness exception is decided (D-75). Who owns, builds and
  places coops, and are any present at game start?
- ❓ D-59 establishes that the rooster and chicks count in three-animal
  foraging groups at a full coop. Does the proposed minimum group of three in
  D-49 use the same composition, and what happens if a group becomes too small?
- ❓ How are chickens fed, reproduced, assigned a mother, aged or removed, and
  what happens to a chick if its mother is absent? What happens at capacity?
- ❓ How are eggs selected for incubation, are they included in uncollected
  stock or available for collection, and when do they hatch? Until decided,
  the incubation count is unknown, not assumed to be zero.

## Data needed (requested, not yet in the contract)
- Stable coop and animal IDs, names, animal kind, coop membership and chick
  mother identity.
- Per coop: rooster, hen/chick counts and names, eggs laid today, uncollected
  stock, incubating egg count and broody status. The engine supplies these to
  the UI once their semantics are decided.
- Persist underlying stock, animal relationships and counters needed to resume
  the daily rules; persist the RNG state for reproducibility.

Contract changes require agreement and a schema version bump; these fields are
not yet part of `shared/data-contract.md`.
