# Gathering and discovery

Status: D-40, D-62, D-65, D-67–D-71 recorded; D-63/D-66 remain open.
This is a gameplay specification, not an implemented simulation.

## Confirmed rules
- The initial world has four gatherable objects of each kind: trees, wild
  animals, stones, iron and plants (D-62).
- A working hunter/gatherer collects two visible objects of the relevant kind
  per day. For D-40 gatherers, the two objects together represent the base
  output of 20 resource units. Each wild animal yields 20 food for the hunter's
  household (D-74); each plant yields 10 food units (D-153). Objects are not
  generally equivalent to inventory units.
- Hunted wild-animal yield is independent of animal type. Workers cannot hunt
  chickens, cats, mice or farm animals; fish are purely decorative (D-89).
- If fewer than two objects are available at the start of the day, the worker
  chooses another profession or learns instead, with household needs and queen
  strictness relevant to that choice (D-62/D-54).
- For a contested object, the first gatherer to arrive collects it; select
  among simultaneous arrivals using saved seeded randomness. The object can
  be collected only once (D-324).
- Gathered food enters the household inventory only when actually brought home
  (D-171); an arrival at 18:00 is processed before the evening meal (D-172).
  Distant gathering targets may only
  be chosen if return by 18:00 is guaranteed; activities and travel cannot
  overrun that deadline (D-167). Travel calculations and what to do when no
  reachable target exists remain open.
- An exceptionally homeless villager cannot gather food until housed again
  (D-170); the treatment of food already gathered remains open.
- For each kind collected during the day, one object is added. Each kind not
  collected gains a random 0–4 objects. New objects can be collected the next
  day; there is a hard cap of 50 objects per kind, including undiscovered
  objects. Add only as many as fit; gathering frees space for replenishment
  (D-69, superseding D-62's original lack of a cap). Population does not
  change this rate (D-323). This limits map objects, not stored resource units,
  whose capacity remains infinite (D-47).
- The area outside the village is unbounded, and objects should be placed
  outside the village where possible (D-65).
- Objects remain in the world when outside a gatherer's sight; they must be
  discovered while walking before they can be collected. Camera zoom does not
  determine discovery (D-65).
- Higher relevant skill increases sight distance and thus the chance of finding
  objects; it does not increase yield per collected object (D-67/D-271). The
  discovery radius from the worker's position is `1 + (s − 1) / 13` standard
  house-widths, using relevant effective skill `s` in 1–40: one width at
  level 1, four at level 40 (D-273). Map units, movement, obstacles and
  discovery mechanics remain open (D-66).
- Gathering and hunting workplace levels do not increase yield per worker or
  per object; extra worker slots can increase total output (D-78/D-302).
  Relevant tools affect discovery sight rather than yield (D-273/D-304).
- At the end of a day on which a gatherer collected a specific resource, roll
  once for the linked skill: 1% chance of one level gained. No collection means
  no roll. A successful roll at the skill's hard cap of 40 has no effect
  (D-68/D-70/D-73).
  This is separate from school learning.
- For each object actually gathered, roll once with saved seeded randomness:
  a 0.5% chance of a chest containing 1,000 coins. Credit a find to the
  finder's current household at collection, repaying housing-tax debt first
  (D-84/D-296). A finder without an assigned house remains open.

## Resource-to-skill mapping (D-71)

| Gathered object | Relevant skill | Output |
|---|---|---|
| Trees | Wood gathering | Wood |
| Stones | Stone gathering | Stone |
| Iron | Iron gathering | Iron |
| Wild animals | Hunting | 20 food points per animal for the hunter's household (D-74) |
| Plants other than trees | Farming | 10 food units per plant for the gatherer's household (D-153/D-154) |

Hunting and farming remain in the food skill category (D-35), even when their
map objects are collected using these gathering rules.

## Open questions for the designer
- **Stock and timing (D-63):** replenishment is per kind, not per worker or
  population (D-62/D-69/D-323); its exact place in the day and interaction
  with assignment and collection remain open.
- **Availability and competition (D-63/D-66):** does "available" for D-62's
  two-object requirement mean discovered, reachable or physically present?
  What happens if a target becomes unavailable after the day starts?
- **Discovery (D-66):** how do workers explore, when do they discover
  objects, and does knowledge persist or
  get shared? How does lack of knowledge affect task selection?
- **Alternative tasks (D-25/D-54/D-63):** how are household needs, eligibility
  and queen strictness weighed when choosing work or study?
- **Homeless chest finder (D-296):** how is a find handled if the finder has no
  assigned house, and how is it ordered against unrelated simultaneous events?
  Chest chance, amount and ordinary household credit are already decided
  (D-296). Discovery and competition for objects remain separate questions
  (D-63/D-66).

## Decided (recorded here for context)
- **Competition (D-324):** first arrival collects an available object; for
  simultaneous arrivals choose among them with saved seeded randomness. An
  object can be collected only once.

## Data and mockup boundary
- The engine must own resource identities/positions, collection, discovery,
  available stock, skill growth and seeded randomness; persistence must retain
  the state needed for deterministic continuation. The snapshot contract does
  not yet contain these map/discovery fields; propose a versioned change before
  integrating the real UI.
- The HTML mockup animates example collection and replenishment but treats all
  sample resources as known. It does not simulate discovery, skill growth,
  household output or the detailed alternative-task policy.
- The wood and hunting offices open from their map doors. Each interior shows the
  trade's tools, a desk with paperwork, a wall map, windows and a lamp; the top
  shows today's gathered amount and building level, and the bottom lists who
  works today with their task and progress. The office is normally empty;
  12:10–12:35 paperwork is a mockup-only schedule. These are presentation
  details and add no rule about where a gatherer is during the day.
- To fill that list later, the snapshot needs each gatherer's task, target
  objects and collected count for today, plus building level. Those fields are
  not in the contract yet.

## Related specs
- [world-map-layout.md](world-map-layout.md): map and camera.
- [travel-distances.md](travel-distances.md): movement, reachability and
  return deadlines.
- [production-rates.md](production-rates.md): production rates.
- [skills.md](skills.md): skills and training.
- [jobs-assignment-ai.md](jobs-assignment-ai.md): task selection.
