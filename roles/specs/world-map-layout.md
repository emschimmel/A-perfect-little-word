# World / map layout

Status: `Decided` (D-381, D-406, D-553, D-558, D-559). Discovery mechanics remain in
[gathering-discovery.md](gathering-discovery.md) (D-66).

## Purpose
Define what the map represents and which map behaviors are visual vs gameplay.

## Confirmed / recorded rules
- Kaart view is a real kept game feature (frontend spec).
- Map shows village from above: houses, main building, school, workplaces, paths, trees/bushes, pond, chicken coop.
- Only buildings that are actually built appear on the map.
- D-406: a central village square joins the castle drawbridge road and several
  outward roads. Every house stands directly beside a road; new houses and
  other new buildings are placed along existing roads. The engine's discrete
  placement uses free orthogonally adjacent road cells; road and square cells
  themselves remain unobstructed. Contract v62 represents the square and
  pedestrian access separately from vehicle roads for new villages; older
  layouts may still include square cells in their saved roads.
- D-742 clarifies the layout: start with a square of 6 × 6 standard house-widths
  for the seasonal feast. After every 10 additional houses, increase each
  dimension by one house-width (6 × 6 becomes 7 × 7); it does not shrink if
  houses disappear. Safely relocate buildings that block expansion. Place
  buildings around the square, route the road behind them, and provide
  pedestrian paths to it. Avoid a large expanse of asphalt; the earlier
  road-to-square wording does not imply a road crossing.
- D-743: keep at least five empty tiles between the castle and the nearest
  village building or square, without surrounding the castle with asphalt.
  One access road for the carriage may cross that space.
- The 3D map and simulation use this layout. The HTML mockup stays unchanged.
  Road-to-road travel takes 0.75 times normal travel time (D-370/D-392).
- D-545: new games have longer roads and side streets; existing saved villages
  retain their saved road layout except for the widening required by D-671.
  Road additions must not cover occupied cells.
- D-671: the carriageway is two standard house-widths wide and sidewalks keep
  their existing width. Existing saved villages are also widened, moving
  buildings and other map objects as necessary. Under D-686, immediately
  redirect affected in-progress journeys to their valid destination in the
  widened layout while preserving remaining travel time; do not teleport the
  traveller or add delay.
- D-739: the bus and carriage fit alongside each other on the carriageway;
  neither vehicle enters the sidewalk or its fixtures. For a new carriage
  journey, prefer a reachable destination road cell without a bus stop, while
  preserving the former travel time (D-550). Use the shortest road route to
  that cell. This does not coordinate moving vehicles or guarantee their
  complete clearance, including when no alternative cell exists.
- D-744: prioritise removing asphalt wider than two standard house-widths.
  Leave the square work for later. Existing-save compatibility is not required
  for this correction; saved games are not to be deleted.
- D-553: show exactly `ceil(number of houses / 5)` parks. Do not fill every
  available map place with a park; park placement is presentation-only.
- D-558: retain streetlights for illumination, with one lamp per three
  buildings along a street, on either side. Building placement must not remove
  a lamp to make room. The central square also has one streetlight at each of
  its four corners.
- D-559: sidewalks are three times their previous width. Streetlights and
  telephone booths stand on sidewalks. Pedestrians prefer sidewalks and go
  around those fixtures rather than through them; animals do not use pedestrian
  routing.
- D-547/D-549/D-561: place 3–5 telephone booths along sidewalks according to
  village size. Retain each booth's position while it remains valid; if a site
  becomes occupied or otherwise invalid, replace only that booth. Add booths as
  the village grows without moving existing valid booths. In walk mode a booth
  permits a conversation with a living adult resident using the existing
  in-person conversation pause and close lifecycle; the resident shows a
  mobile-phone animation. Children and dead residents cannot be called.
- Map supports zoom slider and click-drag pan.
- When more buildings are added/built, map auto-zooms out to keep village visible (manual zoom/pan still possible).
- Gatherable trees, wild animals, stones, iron and plants are visible and
  collected in animated pairs; replenished objects appear for the next day.
  Resource objects and houses also contribute to automatic zoom-out (D-62).
- The world outside the village is unbounded; place generated gatherable objects
  outside the village where possible. Zooming out reveals more surrounding
  terrain instead of leaving unused space (D-65).
- Resources may exist outside a gatherer's sight and cannot be gathered until
  discovered while walking; map zoom does not determine discovery (D-65). Higher
  relevant skill increases sight distance and thus the chance of finding
  resources (D-67); D-273 specifies the sight-distance formula.
- An unreachable workplace causes a worker to seek other work, a closer
  workplace in the same field or a move, subject to existing rules (D-294). see
  [travel-distances.md](travel-distances.md).
- Houses are compact/small to leave room for more town space.
- People/cats/chickens visible with distinct looks and name labels.
- Movement: roam naturally, do not loop in same spot, do not walk backward, do not walk over water; chickens/kuikens may pause to peck.
- Pond has fish swimming and occasionally jumping.
- Wild animals appear at side of map.
- Day/night visuals: night dim, lights on in houses, people inside sit in front of windows; chickens in coop at night. Sun/moon indicator is shown next to the clock (not on the map).

- Seasonal visuals are specified in [`seasons.md`](seasons.md): sunny summer,
  autumn leaves and colors, winter snow/bare trees/frozen pond, spring nests.
  Weather, umbrellas and activities are decided (D-390); season data is in
  contract v5.

## Gameplay-impacting notes (need designer confirmation)
- Building existence/placement on map must reflect real built state.
- Animal/worker positions affect gameplay discovery and cat/mouse proximity
  (D-60/D-65/D-200/D-201); do not assume all positions are purely visual.
- Schedule visuals (work/school/home/night) must match simulation schedule rules.

## Closed questions
- Layout system: starter buildings use fixed anchor points; new buildings are placed by the engine on a free road-adjacent spot using a fixed, seed-based rule (D-381/D-406).
- Simulated positions: houses, buildings, villagers, cats, mice and gatherable resources. Decorative only: fish, birds, wild animals at the map side, weather, trees/bushes (D-381).
- Gatherer discovery, visibility and exploration: not decided here; see D-66 in [gathering-discovery.md](gathering-discovery.md).

## Needed data-contract fields
- Built building list/positions (engine-placed new buildings, D-381).
- Contract v62 supplies roads, square cells and pedestrian access cells as
  sorted grid arrays; old snapshots can still have square cells in roads.
- Optional entity positions/states for richer simulation-driven map.

## Sources
- `roles/04-front-end-developer.md`
- `roles/01-game-designer.md`: D-48, D-49, D-52, D-53
