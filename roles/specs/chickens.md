# Chickens and chicken coops

Status: D-55 confirmed; D-49 group and night behavior proposed. This is a
requirements specification, not an implemented simulation.

## Animals and capacity
- Workers do not care for chicken coops; empty/unused-building collapse rules
  do not apply to them (D-286). Egg collection remains separate.
- A coop holds at most **15 animals total**, counting hens, chicks and its
  optional rooster. There is at most one rooster per coop; it lays no eggs (D-55).
- Workers cannot hunt chickens. Their visual appearance is for entertainment;
  eggs and the overflow-hatch food rule still provide backup food (D-83/D-89).
- Chickens live in a coop, are group animals (at least 3 per group), and go
  inside at night (D-49, proposed).
- A chick stays close to its own mother on the map. Hens, chicks and roosters
  have recognizably different appearances (D-55).
- When a coop has 15 animals total, they may forage in groups of three at
  random locations near the houses. Hens, chicks and the rooster all count;
  chicks remain near their mothers, including when groups separate (D-59).

## Eggs and autonomy (D-55/D-83)
- Each hen has a **33% chance per in-game day** to lay an egg.
- An egg can be laid at any time during the day (D-83).
- Villagers decide autonomously whether to collect available eggs, free of
  charge and only while stock lasts. The queen never collects eggs.
- A worker collects only at the end of their working day; household food
  shortage is a relevant motivation (D-83).
- Each collected egg adds **5 food points** to the collector's house.
- An individual egg left uncollected for **2 days** is incubated by a broody
  hen for **7 days**, even when the coop is full. This replaces the former
  all-hens broodiness trigger (D-83).
- If the hatch would exceed coop capacity, a hen or rooster dies. **20 food**
  is available at the coop for collection for **2 days**, then disappears
  (D-83).
- Chicken farms produce ordinary farm food and no separately collectible eggs;
  standalone coops follow the egg and broodiness rules here (D-75/D-337).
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

## Mockup interior (presentation only)
- The HTML mockup lets the player click the coop door to open a one-room
  interior. It shows a straw floor, four nest boxes, a roost, a feed trough and
  a water trough.
- The demo coop has a broody hen on a nest with eggs. By day the other birds
  are shown foraging outside; at night the rooster and non-broody hens roost
  and the chicks sleep on the straw near their mother or each other. The bottom
  list names every bird with its activity and, when outside, a nearby location.
  These positions are drawings, not a rule for where each bird must be.
- The top shows eggs laid today, uncollected eggs and incubating eggs. Because
  the brooding/incubation semantics and counts are still open (D-57), the
  broody hen and incubating count are demo values. The overlay must not be read
  as defining which hen broods, how many eggs she takes, or when they hatch.
- Coop editing in the table remains mockup-only (D-57); the interior has no
  collect-eggs or add-animal controls.

## Open (`TODO(design)`, D-57)
- ❓ How are the two days measured for each egg, and how are hatching,
  end-of-work collection and expiry ordered at day boundaries?
- ❓ How is an available hen selected, how many eggs can she incubate, and can
  she lay while broody? What happens if there is no available hen or the hen
  disappears?
- ❓ Which workers may collect, including homeless workers; how do they decide,
  how many eggs or food units can they collect and is extra time required?
- ❓ How are competing collectors ordered and how is food credited if a
  collector's home changes?
- ❓ Who owns, builds and places standalone coops, and are any present at game
  start? Their distinction from chicken farms is decided (D-337/D-341).
- ❓ D-59 establishes that the rooster and chicks count in three-animal
  foraging groups at a full coop. Does the proposed minimum group of three in
  D-49 use the same composition, and what happens if a group becomes too small?
- ❓ How are chickens fed, assigned a mother, aged or removed, and what happens
  to a chick if its mother is absent? Which adult dies at capacity, and what
  if none is present? Can food from multiple deaths accumulate?
- ❓ Are incubating eggs included in uncollected stock or available for
  collection? Until decided, the incubation count is unknown, not assumed zero.

## Data needed (requested, not yet in the contract)
- Stable coop and animal IDs, names, animal kind, coop membership and chick
  mother identity.
- Per coop: rooster, hen/chick counts and names, eggs laid today, uncollected
  stock, incubating egg count and broody status. The engine supplies these to
  the UI once their semantics are decided.
- Persist underlying stock, individual egg age/incubation, animal relationships,
  available meat and expiry and counters; persist RNG state for reproducibility.

Contract changes require agreement and a schema version bump; these fields are
not yet part of `shared/data-contract.md`.
