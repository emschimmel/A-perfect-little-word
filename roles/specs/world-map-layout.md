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
- Houses are compact/small to leave room for more town space.
- People/cats/chickens visible with distinct looks and name labels.
- Movement: roam naturally, do not loop in same spot, do not walk backward, do not walk over water; chickens/kuikens may pause to peck.
- Pond has fish swimming and occasionally jumping.
- Wild animals appear at side of map.
- Day/night visuals: night dim, lights on in houses, people inside sit in front of windows; chickens in coop at night. Sun/moon indicator is shown next to the clock (not on the map).

## Gameplay-impacting notes (need designer confirmation)
- Building existence/placement on map must reflect real built state.
- Animal/worker positions are visual unless simulation later owns positions.
- Schedule visuals (work/school/home/night) must match simulation schedule rules.

## Open (`TODO(design)`)
- Map coordinate/layout system (fixed layout vs generated).
- Building placement rules for new buildings.
- Which entities have simulated positions vs decorative animation.

## Needed data-contract fields
- Built building list/positions (if not fixed layout).
- Optional entity positions/states for richer simulation-driven map.

## Sources
- `roles/04-front-end-developer.md`
- `roles/01-game-designer.md`: D-48, D-49, D-52, D-53
