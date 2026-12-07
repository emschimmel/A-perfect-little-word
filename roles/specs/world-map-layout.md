# World / map layout

Status: `Proposed`

## Purpose
Define what the map represents and which map behaviors are visual vs gameplay.

## Confirmed / recorded rules
- Kaart view is a real kept game feature (frontend spec).
- Map shows village from above: houses, main building, school, workplaces, paths, trees/bushes, pond, chicken coop.
- Only buildings that are actually built appear on the map.
- Map supports zoom slider and click-drag pan.
- When more buildings are added/built, map auto-zooms out to keep village visible (manual zoom/pan still possible).
- Gatherable trees, wild animals, stones, iron and plants are visible and
  collected in animated pairs; replenished objects appear for the next day.
  Resource objects and houses also contribute to automatic zoom-out (D-62).
- The world outside the village is unbounded; place generated gatherable objects
  outside the village where possible. Zooming out reveals more surrounding
  terrain instead of leaving unused space (D-65).
- Resources may exist outside a gatherer's sight and cannot be gathered until
  discovered while walking; map zoom does not determine discovery (D-65).
  Higher relevant skill increases sight distance and thus the chance of finding
  resources (D-67); D-273 specifies the sight-distance formula. Exploration
  and knowledge sharing remain open (D-66).
- An unreachable workplace causes a worker to seek other work, a closer
  workplace in the same field or a move, subject to existing rules (D-294).
  Map scale, paths, travel times and alternative-selection policy remain open;
  see [travel-distances.md](travel-distances.md).
- Houses are compact/small to leave room for more town space.
- People/cats/chickens visible with distinct looks and name labels.
- Movement: roam naturally, do not loop in same spot, do not walk backward, do not walk over water; chickens/kuikens may pause to peck.
- Pond has fish swimming and occasionally jumping.
- Wild animals appear at side of map.
- Day/night visuals: night dim, lights on in houses, people inside sit in front of windows; chickens in coop at night. Sun/moon indicator is shown next to the clock (not on the map).

- Seasonal visuals are proposed in [`seasons.md`](seasons.md): sunny summer,
  autumn leaves and colors, winter snow/bare trees/frozen pond, spring nests.
  Weather chances, umbrellas and activities remain open; no season data is in
  contract v2.

## Gameplay-impacting notes (need designer confirmation)
- Building existence/placement on map must reflect real built state.
- Animal/worker positions affect gameplay discovery and cat/mouse proximity
  (D-60/D-65/D-200/D-201); do not assume all positions are purely visual.
- Schedule visuals (work/school/home/night) must match simulation schedule rules.

## Open (`TODO(design)`)
- Map coordinate/layout system (fixed layout vs generated).
- Building placement rules for new buildings.
- Which other entities need simulated positions vs decorative animation;
  cats, mice, houses and gatherer discovery already have gameplay-relevant
  positions (D-65/D-179/D-200/D-201).
- Gatherer discovery, visibility and exploration mechanics (D-66; see
  [gathering-discovery.md](gathering-discovery.md)).

## Needed data-contract fields
- Built building list/positions (if not fixed layout).
- Optional entity positions/states for richer simulation-driven map.

## Sources
- `roles/04-front-end-developer.md`
- `roles/01-game-designer.md`: D-48, D-49, D-52, D-53
