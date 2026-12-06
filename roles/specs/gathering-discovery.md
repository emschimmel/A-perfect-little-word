# Gathering and discovery

Status: D-40, D-62, D-65, D-67–D-71 recorded; D-63/D-66 remain open.
This is a gameplay specification, not an implemented simulation.

## Confirmed rules
- The initial world has four gatherable objects of each kind: trees, wild
  animals, stones, iron and plants (D-62).
- A working hunter/gatherer collects two visible objects of the relevant kind
  per day. For D-40 gatherers, the two objects together represent the base
  output of 20 resource units. Each wild animal yields 20 food for the hunter's
  household (D-74); plant-food yield remains open (D-09/D-63). Objects are not
  generally equivalent to inventory units.
- Hunted wild-animal yield is independent of animal type. Workers cannot hunt
  chickens, cats, mice or farm animals; fish are purely decorative (D-89).
- If fewer than two objects are available at the start of the day, the worker
  chooses another profession or learns instead, with household needs and queen
  strictness relevant to that choice (D-62/D-54).
- For each kind collected during the day, one object is added. Each kind not
  collected gains a random 0–4 objects. New objects can be collected the next
  day; there is a hard cap of 50 objects per kind, including undiscovered
  objects. Add only as many as fit; gathering frees space for replenishment
  (D-69, superseding D-62's original lack of a cap). This limits map objects,
  not stored resource units, whose capacity remains infinite (D-47).
- The area outside the village is unbounded, and objects should be placed
  outside the village where possible (D-65).
- Objects remain in the world when outside a gatherer's sight; they must be
  discovered while walking before they can be collected. Camera zoom does not
  determine discovery (D-65).
- Higher relevant skill increases sight distance and thus the chance of finding
  objects; the exact relationship is not yet defined (D-67/D-66).
- At the end of a day on which a gatherer collected a specific resource, roll
  once for the linked skill: 1% chance of one level gained. No collection means
  no roll. A successful roll at the skill's hard cap of 40 has no effect
  (D-68/D-70/D-73).
  This is separate from school learning.
- During gathering there is a 0.5% chance of a chest containing 1,000 coins
  appearing for the worker (D-84). Roll frequency, timing and ownership are open.

## Resource-to-skill mapping (D-71)

| Gathered object | Relevant skill | Output |
|---|---|---|
| Trees | Wood gathering | Wood |
| Stones | Stone gathering | Stone |
| Iron | Iron gathering | Iron |
| Wild animals | Hunting | 20 food points per animal for the hunter's household (D-74) |
| Plants other than trees | Farming | Edible; food yield not yet decided |

Hunting and farming remain in the food skill category (D-35), even when their
map objects are collected using these gathering rules.

## Open questions for the designer
- **Stock and timing (D-63):** does population affect resource
  availability beyond the initial four? Replenishment is per kind, not per
  worker (D-62/D-69); its exact place in the day and interaction with
  assignment and collection remain open.
- **Availability and competition (D-63/D-66):** does "available" for D-62's
  two-object requirement mean discovered, reachable or physically present?
  How are competing workers ordered, and what happens if a target becomes
  unavailable after the day starts?
- **Discovery (D-66):** what is the skill-to-sight-distance formula, how do
  workers explore, when do they discover objects, and does knowledge persist or
  get shared? How does lack of knowledge affect task selection?
- **Outputs (D-08/D-09/D-63):** what do plants yield as food, and how do skill
  and building levels change other base production?
- **Alternative tasks (D-25/D-54/D-63):** how are household needs, eligibility
  and queen strictness weighed when choosing work or study?
- **Chests (D-84):** is the chance per gathering activity/day or per gathered
  object, when is it rolled, who receives the coins, and how do discovery,
  multiple workers and the daily sequence interact?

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
- [production-rates.md](production-rates.md): production rates.
- [skills.md](skills.md): skills and training.
- [jobs-assignment-ai.md](jobs-assignment-ai.md): task selection.
