# Chickens and chicken coops

Status: D-55/D-83 partially confirmed; D-351/D-352 establish no owner,
non-expiring eggs, brooding and collection. D-668–D-670 change chicken
lifecycle and excess capacity; D-554 confirms extra-coop limits and removal.

## Animals and capacity
- There is no coop owner (D-351).
- Surplus hens are converted to food under D-668; other chicken death is not
  specified.
- Eggs do not expire. A hen can get broody and hatch an egg; it is gone
  after hatching (D-352/D-395). Collection and hatching do not guarantee
  that eggs cannot accumulate.
- Workers do not care for chicken coops; empty/unused-building collapse rules
  do not apply to them (D-286). Egg collection remains separate.
- Players can add an animal only while the coop has fewer than **15 animals**
  in total, counting hens, chicks and its optional rooster. Hatching is not
  blocked by capacity, but excess birds are reconciled immediately (D-668).
  There is at most one rooster per coop; it lays no eggs (D-55).
- Chicks become hens exactly seven in-game days after hatching or manual
  addition. Existing chicks without saved ages start those seven days at load;
  existing hens without ages have equal unknown age (D-669).
- Above 15 birds, convert surplus hens to 20 food each in the coop chest.
  Prefer non-broody hens without living chicks, then non-broody hens, then
  any hen; select the oldest in each group. Never select roosters. If no hen
  is available, a chick immediately becomes a hen and selection continues
  (D-668).
- The coop chest continues to hold ordinary food; its displayed subtype is
  chicken legs, including food from surplus hens (D-685).
- Workers cannot hunt chickens (D-89).
- Chickens live in a coop, are group animals and go inside at night (D-49).
  Groups contain at most three animals, except that a hen and all her chicks
  remain one group even when their family is larger (D-395/D-470).
- A chick stays close to its own mother on the map. Hens, chicks and roosters
  have recognizably different appearances (D-55).
- Chickens may forage during the day even when a coop has fewer than 15
  animals (D-501), in groups at
  random locations near the houses. Hens, chicks and the rooster all count;
  chicks remain near their mothers, including when groups separate (D-59).

## Eggs and collection (D-55/D-83/D-351/D-352)
- Each hen has a **33% chance per in-game day** to lay an egg.
- An egg can be laid at a seeded random time anywhere in the 24-hour day,
  including at night (D-475, overriding D-83's daytime restriction).
- A laying hen occupies a nest box for a 30-minute visit and lays her egg at
  the end of it (D-651).
- Preserve the seeded random laying time as the egg-laying moment; start the
  visit 30 minutes earlier, on the previous day when needed (D-653).
- A hen travelling from outside leaves early enough to reach the nest before
  that 30-minute visit begins (D-656).
- On a new game or existing save where a complete preceding nest visit
  cannot be recorded, start immediately and lay after a full 30-minute visit
  (D-658).
- A broody hen due to lay uses her current nest and keeps brooding her
  original egg while laying the new egg (D-652).
- If all four nest boxes are occupied, another hen waits for a free box and
  lays after a complete 30-minute visit (D-659).
- A hen starting to brood may share an occupied nest box if all four boxes
  are occupied (D-660).
- When all four boxes are occupied, an additional broody hen shares the
  lowest-numbered occupied box (D-681).
- When several hens are waiting for an available box, the earliest scheduled
  laying time is served first; ties go to the lowest hen ID (D-682).
- A hen needing her nest during group feeding or drinking goes there
  immediately; the other chickens finish feeding or drinking (D-661).
- A manually added hen receives the same roll immediately and can lay that day
  if her chosen laying time is still in the future (D-497).
- If her selected laying time is less than 30 minutes after addition, a newly
  added hen starts her visit immediately and lays 30 minutes after addition
  instead (D-654), even if that falls on the next day.
- Eggs do not expire (D-352).
- Everyone can collect eggs (D-351). Collection timing may be random (D-351).
- Eggs being brooded by a hen cannot be collected (D-353).
- A collector takes all available eggs not being brooded or blocked by a hen
  (D-965). Working adults may use the existing one-hour work errand, including
  both journeys, and return to work with a full workday (D-956/D-965). Market
  stallholders do not leave work to collect eggs (D-967). Teachers, pupils
  and restaurant workers do not interrupt school or work to collect eggs,
  even on days combining school and restaurant work. Children also collect
  eggs outside those hours, subject to safe travel and homecoming (D-970).
  Gatherers receive only the output of objects actually collected, without
  artificial compensation for the absence (D-968). After returning, their work
  credit is tracked separately from the number of objects collected.
- Collected eggs are free and only while stock lasts. The queen never collects eggs.
- Each collected egg adds **5 food points** to the collector's house.
- Collected eggs enter household stock as the eggs subtype; they remain ordinary
  food for meals and all other gameplay rules (D-685).
- A coop has a food-only chest with the same visitor take/deposit interface
  as house storage. At an existing egg-collection visit the resident also
  takes up to 20 available food points to their house (D-670).
- A broody hen hatches eggs; hatched eggs are gone (D-352). Details: D-395.
- Chicken farms produce ordinary farm food and no separately collectible eggs;
  standalone coops follow the egg rules here (D-75/D-337).
- The coop table columns are name; counts of roosters, hens and chicks; eggs
  laid today and uncollected; status; rooster, hen and chick names; and an
  actions for free addition and removal of individual animals (D-495).
  There is no manual egg-collection button.
- Names can be edited in place; bird removal is available in the actions menu
  rather than through an X beside each name. New hens and roosters receive
  sex-appropriate generated names (D-505), without changing existing names.
  Additional rooster and hen names are tried before combined-name fallbacks;
  chicks draw from both lists without assigning a sex. Names remain globally
  unique and existing saved names are not renamed.
- The starter coop is in the village center at its fixed anchor
  (D-351/D-381/D-395).
- The player may add an extra coop immediately and for free from the coop tab.
  It starts with one rooster and three hens and uses the existing seeded
  placement rule for new buildings (D-499). A coop added during the day may
  receive collection visits that day, scheduled only for future times (D-683).
- The starter coop cannot be removed. The player may add up to five extra
  coops, for a maximum of six total. Removing an extra coop removes that coop,
  its chickens and its eggs (D-554).

## Mockup interior (presentation only)
- D-511: a group follows its leader without birds overlapping. A hen wanting
  to lay immediately leads; after she lays, the priority is rooster, random
  hen, then chick. When several hens in a group want to lay, the earliest
  laying time leads; ties use saved seeded randomness (D-655).
- If several hens in a group want to lay, the earliest laying time takes
  priority; equal times use saved seeded randomness (D-655).
- D-510/D-676: show chickens eating inside before sleep, then eating and
  drinking together after waking and before going outside. This is visual
  behaviour, not a simulation need, with no fixed duration for its phases or
  transitions.
- Chickens should visibly peck, turn and walk forwards, occasionally flapping
  and attempting to jump onto something, sometimes unsuccessfully.
- The HTML mockup lets the player click the coop door to open a one-room
  interior. It shows a straw floor, four nest boxes, a roost, a feed trough and
  a water trough.
- The demo coop shows birds foraging outside by day and roosting/sleeping at
  night. The bottom list names every bird with its activity and, when outside,
  a nearby location. These positions are drawings, not a rule for where each bird
  must be.
- Brooding and incubation are active rules under D-83/D-352/D-395. Show the
  actual snapshot values rather than the mockup's demo values. Under D-509 a
  broody hen remains in the coop on her nest until hatching; her chicks stay
  inside with her under the existing mother-proximity rule.
- Players can add and remove animals for free (D-495). The player chooses a
  present mother hen when adding a chick. Removing a hen leaves her chicks in
  the coop and releases her brooded egg; existing hatched-family relationships
  remain historical. Brooding and hatching are not blocked by bird counts or
  manual additions (D-521).
- Orphan chicks join the nearest hen even if her group then exceeds three; if
  no hen exists, they form groups with each other, up to three (D-496).

## Closed questions (D-395)
- Start: one coop at a fixed anchor in the village centre (D-381) with 1
  rooster, 4 hens and no chicks.
- Brooding: each day a hen has a 10% chance to become broody if an egg exists
  that she did not lay; she broods one egg for 3 days (seeded choice of hen
  and egg), then one chick hatches and the egg is gone. Bird count does not
  prevent brooding or hatching (D-521).
- Collection: a random adult villager comes at a random time of the day and
  takes at most 4 eggs that are not being brooded. Each egg gives 5 food to
  the collector's house at collection. Collectors are served in order of
  their actual arrival time; exact simultaneous arrivals use a saved seeded
  random order (D-478). Each adult or child may visit each coop at most once per
  in-game day at a randomly selected time from 07:00 inclusive to 18:00 exclusive
  (D-471/D-476). Each adult or child independently has a seeded 50% chance per
  day per coop of being selected (D-473/D-970). If busy at that time, the
  resident normally waits until their activity ends and visits only if they can
  still return home by the evening meal (D-472); a feasible work errand is an
  exception (D-965). Otherwise the visit is skipped.
- Groups: animals normally forage in groups of up to three (rooster, hens and
  chicks all count); a group of two or one is also a group. A hen and all her
  chicks always form one group, including when their family exceeds three
  animals (D-470). A chick has one mother, chosen at hatching or by the player
  (D-495). A removed mother leaves orphans governed by D-496; age and surplus
  conversion follow D-668/D-669.
- Proximity (D-409): animals forage extremely close together, and groups may
  also be very close to other groups. When one member wants to go elsewhere,
  only its own group follows. Movement moments are random (D-410); each group
  has the same seeded chance of being selected, regardless of size (D-477).
  If a chosen direction is inaccessible, choose another accessible direction;
  stay put only if none is accessible (D-479). If no foraging location near a
  house is reachable, use a reachable location around the coop; if none is
  reachable there either, the chickens stay inside (D-498).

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
