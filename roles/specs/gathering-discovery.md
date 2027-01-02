# Gathering and discovery

Status: `Decided` (D-632 supersedes earlier skill-roll growth; other rules:
D-40, D-62–D-71, D-393).
This is a gameplay specification, not an implemented simulation.

## Confirmed rules
- D-687–D-692/D-707 introduce independent 10% chances for each new tree to
  be an apple tree or a pear tree; actual proportions can differ.
  Felling a fruit-bearing tree always yields one apple or pear, worth 5 food
  points. Independently of season, fruit trees have a 60% chance of bearing
  fruit, determined and saved when they appear for their lifetime; use a
  separate saved RNG stream and deterministic migration. The engine saves and
  projects these attributes, and carries fruit from resident and visitor
  felling; focused verification and running-app acceptance remain open.
- The initial world has four gatherable objects of each kind: trees, wild
  animals, stones, iron and plants (D-62).
- A working hunter/gatherer collects two visible objects of the relevant kind
  per day. For D-40 gatherers, the two objects together represent the base
  output of 20 resource units. Each wild animal yields 20 food for the hunter's
  household (D-74); each plant yields 10 food units (D-153). Objects are not
  generally equivalent to inventory units.
- Adults may gather plants without farming skill, including when there is no
  immediate food shortage (D-789). Adult study requires two days of household
  food at low risk, decreasing linearly to one day at high effective risk;
  other study and work eligibility rules continue to apply.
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
  overrun that deadline (D-167). Travel: D-392; target lost: D-393.
- An exceptionally homeless villager cannot gather food until housed again
  (D-170); food already gathered is lost (D-393).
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
  level 1, four at level 40 (D-273). Map units, movement and obstacles: D-392; discovery: D-393.
- Gathering and hunting workplace levels do not increase yield per worker or
  per object; extra worker slots can increase total output (D-78/D-302).
  Relevant tools affect discovery sight rather than yield (D-273/D-304).
- Skill XP replaces D-68's ordinary 1% skill roll (D-632). Wood, iron and stone
  gathering each grant 1 XP to the matching skill per actual resource unit
  collected. Hunting and farming each grant 1 XP to the matching skill per
  actual food unit produced. Apply the shared level thresholds, overflow and
  level-40 cap in [skills.md](skills.md).
- An egg-collection work errand still counts as a full workday after the
  gatherer returns, but only objects actually collected produce output (D-968).
- For each object actually gathered, roll once with saved seeded randomness:
  a 0.5% chance of a chest containing 1,000 coins. Credit a find to the
  finder's current household at collection, repaying housing-tax debt first
  (D-84/D-296). A finder without a house: D-391. This roll applies to
  residents, not to the visitor (D-542).

## Walk-mode visitor gathering (D-538/D-540/D-542)

The visitor can select an actual tree, stone, iron deposit or plant and
perform its corresponding 15-real-second gathering animation. It continues
while the village clock is paused (D-573). On completion the object is removed
and the visitor's backpack receives 10 wood, stone, iron or food respectively;
award 1 XP per resource unit to the matching visitor gathering skill (D-632).
A cancelled interaction awards nothing; if a resident collects the object
first, stop and explain it is unavailable. Visitors do not find chests
(D-538/D-540/D-542). Save/reload preserves the remaining interaction duration;
Walk mode remains closed after loading and resumes the action when reopened
(D-574). See `walk-around.md` for movement, clock and conversation rules.
When gathering in another player's village, the items and associated visitor
XP go to the visiting player (D-856). Cross-village gathering is implemented
through the saved remote visitor-delivery flow; interactive LAN validation
remains open. If two players gather the same object at the same time, the
player whose completion is processed first by the destination receives its
yield; the other is informed it is unavailable (D-857).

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
Under D-685, hunted wild animals add meat and gathered plants add vegetables;
both remain ordinary food for all gameplay rules.

## Closed questions (D-393)
- **Available:** discovered by that worker, reachable (D-392) and not yet
  collected; the morning choice counts only those.
- **Knowledge:** per worker, persistent until the object is collected or the
  worker dies; not shared.
- **Exploring:** a worker without two known objects of the kind walks around
  the village, discovers objects within the D-273 radius and gathers once two
  are known; fewer than two before the 18:00 deadline means no yield.
- **Replenishment:** at 00:00, before the morning choice (D-69/D-323).
- **Target lost on the way:** take the nearest other known object if the 18:00
  limit allows, otherwise go home.
- **Homeless gatherer:** food already gathered by an exceptionally homeless
  villager (D-170) is lost. A chest found without a house follows D-391.
- **Alternative tasks:** D-387.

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
