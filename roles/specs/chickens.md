# Chickens and chicken coops

Status: D-55/D-83 partially confirmed; D-351/D-352 simplify v1 (no owner, no
chicken death, eggs do not expire, broody hen hatches eggs, no egg-overflow,
everyone can collect, random timing, village-center placement). Remaining details
are `TODO(design)`.

## Animals and capacity
- There is no coop owner (D-351).
- In v1 chickens cannot die (D-351).
- Eggs do not expire. A hen will get broody and hatch eggs; an egg is gone
  after it is hatched (D-352). No egg-overflow is expected because eggs hatch
  before overflow (D-352). Detailed broody/hatch timing remains `TODO(design)`.
- Workers do not care for chicken coops; empty/unused-building collapse rules
  do not apply to them (D-286). Egg collection remains separate.
- A coop holds at most **15 animals total**, counting hens, chicks and its
  optional rooster. There is at most one rooster per coop; it lays no eggs (D-55).
- Workers cannot hunt chickens (D-89).
- Chickens live in a coop, are group animals (at least 3 per group), and go
  inside at night (D-49, proposed).
- A chick stays close to its own mother on the map. Hens, chicks and roosters
  have recognizably different appearances (D-55).
- When a coop has 15 animals total, they may forage in groups of three at
  random locations near the houses. Hens, chicks and the rooster all count;
  chicks remain near their mothers, including when groups separate (D-59).

## Eggs and collection (D-55/D-83/D-351/D-352)
- Each hen has a **33% chance per in-game day** to lay an egg.
- An egg can be laid at any time during the day (D-83).
- Eggs do not expire (D-352).
- Everyone can collect eggs (D-351). Collection timing may be random (D-351).
- Eggs being brooded by a hen cannot be collected (D-353).
- Collected eggs are free and only while stock lasts. The queen never collects eggs.
- Each collected egg adds **5 food points** to the collector's house.
- A broody hen hatches eggs; hatched eggs are gone (D-352). Detailed timing and
  capacity interaction remain `TODO(design)`.
- Chicken farms produce ordinary farm food and no separately collectible eggs;
  standalone coops follow the egg rules here (D-75/D-337).
- The coop table columns are name; counts of roosters, hens and chicks; eggs
  laid today and uncollected; status; rooster, hen and chick names; and an
  unlabeled actions column (mockup editing controls do not decide game rules,
  D-57). There is no separate coop detail block or manual egg-collection button.
- Coop placement is in the village center (exact position `TODO(design)`, D-351).

## Mockup interior (presentation only)
- The HTML mockup lets the player click the coop door to open a one-room
  interior. It shows a straw floor, four nest boxes, a roost, a feed trough and
  a water trough.
- The demo coop shows birds foraging outside by day and roosting/sleeping at
  night. The bottom list names every bird with its activity and, when outside,
  a nearby location. These positions are drawings, not a rule for where each bird
  must be.
- Brooding/incubation UI shown in older mockups is not an active v1 rule
  (D-351). Any incubating/broody display must not be read as gameplay.
- Coop editing in the table remains mockup-only (D-57); the interior has no
  collect-eggs or add-animal controls.

## Open (`TODO(design)`, D-57/D-351/D-352)
- ❓ Exact coop position within the village center, and are any coops present at
  game start?
- ❓ Broody/hatch timing and selection details (which hen, when broody starts,
  hatch duration), and how this interacts with the 15-animal coop cap while
  chickens cannot die in v1.
- ❓ Random collection timing: when in the day, how many eggs/food units can a
  collector take, and is extra time required?
- ❓ How are competing collectors ordered and how is food credited if a
  collector's home changes?
- ❓ D-59 establishes that the rooster and chicks count in three-animal
  foraging groups at a full coop. Does the proposed minimum group of three in
  D-49 use the same composition, and what happens if a group becomes too small?
- ❓ Are chicks present at start, and how are they assigned a mother / what
  happens if the mother is absent? (Chickens cannot die in v1 per D-351.)
- ❓ How are chickens fed, assigned a mother, aged or removed, and what happens
  to a chick if its mother is absent? Which adult dies at capacity, and what
  if none is present? Can food from multiple deaths accumulate?
- ❓ Are incubating eggs included in uncollected stock or available for
  collection? Until decided, the incubation count is unknown, not assumed zero.
- ❓ Proposed spring baby-animal increase ([`seasons.md`](seasons.md)): which
  animals, how much, and how does it fit D-55/D-57/D-75/D-83?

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
