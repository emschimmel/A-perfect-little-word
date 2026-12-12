# Cats and mice

Cat coat colours and patterns vary and remain stable for the individual cat
(D-514). The map derives the cosmetic appearance from the stable cat ID;
it does not consume simulation randomness. The user requests non-grey cat
coats and grey mice on the map; changing the presentation palette can change
the appearance of cats shown before this revision.

**D-494/D-500:** The player may add a cat to a house for free, up to the
existing limit of five per house, rename a cat and remove an individual cat.
Automatic assignment and existing cat behaviour remain unchanged.

Status: v1 cat and mouse rules decided (D-56/D-58/D-60, D-178–D-194,
D-197–D-203). Shared map and travel rules remain dependencies.
This is a specification, not an implemented simulation.

## Recorded behavior
- Cats belong to a house, not an individual resident; at most five cats can
  belong to one house. Each starting house has one cat. At 07:00, each occupied
  house without a cat gets one automatically and without cost, after waiting
  strays are assigned (D-199). Names are randomly generated and optionally
  editable (D-56/D-58).
- Cats do not consume household food, need feeding, breed, age or die in v1.
  Their catches do not add food to household stock. Players may rename, add
  and remove cats (D-198/D-494/D-500).
- When a house collapses, its cats become strays at the former entrance. Each
  is assigned to an occupied house with a free cat slot. Repeatedly assign the
  closest stray-house pair, with seeded random ties, recomputing after each
  assignment. If none exists, it waits there without catching until one becomes
  available. Assign waiting strays before creating cats at 07:00 (D-199). A rehomed cat
  travels to the new entrance before it can roam or catch mice; without an
  available path it waits until one exists.
- A cat roams day and night within three standard house-widths of its home
  entrance, including while hunting. A standard house-width is the fixed
  world-space width of a level-1 house, independent of upgrades and zoom. At
  adult speed, it walks to seeded-random reachable destinations within this
  area and pauses for ten in-game minutes between destinations. It does not
  cross water or leave the area; if no destination is reachable it stays put.
  There is no forced evening return. A cat shown indoors is at its home entrance
  for simulation and remains able to catch nearby mice (D-200).
- Once per in-game day there is a 2% chance of a mouse appearing (D-60).
  Uncaught mice can accumulate, but may also die from hunger (D-178); a nearby
  nearest eligible cat pounces and catches the mouse, which then disappears.
  Roll at 19:00; on success choose an existing house uniformly with the seeded
  RNG and place the mouse at its entrance. With no existing houses, no mouse
  appears. Check catches before the new mouse searches (D-202).
- A cat catches immediately when a mouse is within one standard house-width of
  its current position and inside its home roaming area; there is no separate
  detection roll or pursuit outside the area. Reevaluate when positions or
  eligibility change. For simultaneous eligible pairs, repeatedly catch the
  closest cat-mouse pair, choosing randomly among equal distances with the
  saved RNG and recomputing after each catch. A cat can catch multiple mice,
  even simultaneously; each mouse disappears only once (D-201).
- Each night, from sunset at 19:00 until sunrise at 07:00 (D-184/D-186), a
  mouse seeks the nearest village house with at least 5 food,
  choosing randomly among equally near suitable houses; there is no proximity
  cutoff. Longer distances take longer to travel (D-179). It eats exactly 5;
  if none qualifies, it eats nothing. It dies after two consecutive nights
  without food, and eating resets the counter (D-178).
- Mice move at half an adult's speed (D-191). Cats and mice cannot be hunted by
  workers, although cats still catch mice. Their appearance is for
  entertainment; food loss and catching are gameplay effects.
- Mice eat one at a time against the current stock. If a house has less than 5
  left, the next mouse seeks another suitable house (D-180). A mouse arriving
  to find insufficient food seeks the nearest currently eligible house again
  (D-182). If two arrive simultaneously with only 5 food available, choose one
  randomly and let the other search again (D-189). For any number of simultaneous
  arrivals, choose a random order and process them one at a time (D-190).
- A cat can catch a mouse travelling to food; a mouse caught before eating
  disappears without consuming food (D-181). A catch exactly simultaneous
  with arrival is processed before eating (D-188).
- At sunrise (07:00) a mouse still travelling stops searching; a night without
  eating counts as missed (D-183/D-184). Sunrise takes precedence over a mouse
  arriving at exactly 07:00, so that arrival cannot feed it (D-185).
- If no eligible house exists when searching, the mouse stops immediately and
  misses that night, even if food becomes available later (D-192). At 07:00
  increment the missed-night counter; on its second consecutive missed night,
  the mouse dies then (D-193).
- After eating, stopping without a target, or sunrise, a surviving mouse remains
  at its current position until its next 19:00 search and can be caught at any
  time. There is at most one food search per night, including retargeting
  (D-202).
- A cat catching a mouse at exactly 07:00 takes precedence over that mouse's
  simultaneous second-missed-night death; it disappears once (D-194).
- At an arrival exactly at 06:00, residents' breakfast is allocated first.
  The mouse eats only if at least 5 remains; otherwise it searches again
  (D-182/D-187/D-293). An arrival at 06:30 follows the current stock after
  breakfast; it is not ordered as a simultaneous breakfast arrival.
- At the same timestamp, apply completed household stock changes including
  breakfast before mouse food checks; process catches before mouse arrivals or
  the 07:00 starvation check, then sunrise before arrivals at 07:00. Simultaneous
  arrivals at each house use D-190. Process simultaneous searches by ascending
  mouse ID and arrival groups at different houses by ascending house ID, and
  sort random candidates by stable IDs before selecting. At 07:00 catches and mouse starvation precede
  cat creation and rehoming; check catches again afterward. These rules do not
  order unrelated household events. Mice have no additional infestation
  effects in v1 (D-203).
- The HTML mockup's add, rename and remove controls are player actions in v1
  under D-494/D-500.

## Shared dependencies
- World coordinates, adult speed and shared pathfinding are decided in D-392.
  Cat roaming and mouse arrival times use those constraints and their
  animal-specific rules (D-191/D-197/D-200); screen pixels do not define
  distance. See [travel-distances.md](travel-distances.md).
- Ordering of unrelated household events is tracked in their own specifications;
  D-203 specifies their ordering only relative to mouse food checks.

## Data and persistence
- Contract v11 supplies animal positions and movement and v14 supplies cat
  home IDs. Preserve cats' home or stray status, position, roaming destination,
  pause and rehoming state; mouse positions, targets, search/eating state and
  missed-night counts; relevant clock and food state; and RNG state for
  deterministic continuation.

See [animals-wildlife.md](animals-wildlife.md) for other animals and
[chickens.md](chickens.md) for chicken rules.
