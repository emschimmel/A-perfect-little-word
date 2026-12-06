# Travel and distances

Status: shared movement and distance rules are partly decided; coordinate
system, absolute speeds, route calculation and several reachability cases
remain open. This is a specification, not an implemented simulation.

## Purpose and boundaries

Collect the shared travel constraints needed by work, school, gathering and
animal behavior. The designer's decision log remains authoritative. Map layout
and placement, discovery, task selection and animal behavior retain their own
specifications; this document does not resolve their open questions.

## Decided constraints

- One standard house-width is the fixed world-space width of a level-1 house;
  upgrades and camera zoom do not change it (D-200). Screen pixels and the
  current zoom are not a substitute for world distance.
- Breakfast is at home from 06:00 to 06:30; residents may then travel to work
  or school before sunrise at 07:00 (D-293). The school day runs 07:00–14:15,
  with time to return home for the 18:00 meal (D-87/D-184/D-269).
- Gathered food is available at home only after physical delivery. Distant
  locations may be chosen only if a safe return home by 18:00 is guaranteed;
  activities and travel must not overrun that deadline (D-167/D-171).
  Food arriving exactly at 18:00 is added before the evening meal is allocated
  (D-172); the same boundary applies to farm and purchased food (D-175/D-177).
- When travel prevents a worker reaching a chosen workplace on time, they seek
  alternative work, a closer workplace in the same field or a move. Availability,
  housing, moving, queen strictness and meal rules still apply; a move is not
  guaranteed or immediate (D-294).
- A gatherer's or hunter's discovery radius is
  `1 + (s − 1) / 13` standard house-widths from the worker's position, where
  relevant effective skill `s` is 1–40 (D-273). Objects must be discovered while
  walking before collection, and camera zoom does not reveal them to workers
  (D-65). Sight range does not decide the discovery algorithm or travel route.
- Cats roam at adult speed within three standard house-widths of their home
  entrance, do not cross water, and choose reachable destinations; if none is
  reachable they stay put (D-200). A rehomed cat must reach its new entrance
  before roaming or catching; it waits if no path is available (D-199).
- Mice move at half adult speed; greater distances take longer to travel
  (D-179/D-191). A mouse still travelling for food at 07:00 stops searching;
  sunrise takes precedence over arrival at exactly 07:00 (D-183–D-185). Cat
  catches and mouse arrival ordering are specified in
  [cats-and-mice.md](cats-and-mice.md).
- Pause freezes game time, and changing game speed does not change simulated
  outcomes (D-82/D-215). Exact saves include in-progress movement (D-211).

## Open (`TODO(design)`)

- ❓ World coordinate system and scale, absolute adult movement speed, travel-time
  calculation and shared route/pathfinding rules, including obstacles, water
  and unreachable routes (D-191/D-197/D-200). Cat speed and mouse speed depend
  on the same adult speed; do not invent separate values.
- ❓ Which entity positions affect gameplay, and how are placement and
  reachability established? Building placement remains in
  [world-map-layout.md](world-map-layout.md).
- ❓ How is the 18:00 return guarantee evaluated, including activity duration,
  changing conditions and the behavior when no task is reachable (D-167)?
- ❓ How are travel-feasible workplaces selected, what is the priority among
  D-294 alternatives, and what happens if none is available? School placement,
  accessibility and what happens when school cannot be reached also remain open.
- ❓ Exact work and market transitions, seller availability and queen access,
  including how buying and travel fit the day and return deadlines.
- ❓ Discovery/exploration timing, knowledge sharing and the treatment of a lost
  target remain in [gathering-discovery.md](gathering-discovery.md); travel
  alone does not determine the D-62 two-object eligibility test.

## Data and persistence dependencies

The simulation owns gameplay-relevant positions and movement; map animation must
reflect simulation state rather than define it. The current snapshot contract
does not yet define the required position, route or movement fields. Agree and
version any contract revision before exposing them. Exact saves must retain
the state needed to resume in-progress movement and deterministic continuation
(D-211); the representation is an implementation decision once rules are settled.

## Related specs

- [world-map-layout.md](world-map-layout.md): map, placement and visual behavior.
- [day-night-schedule.md](day-night-schedule.md): clock and daily windows.
- [jobs-assignment-ai.md](jobs-assignment-ai.md) and
  [school-playground.md](school-playground.md): work and school eligibility.
- [gathering-discovery.md](gathering-discovery.md): object discovery and gathering.
- [cats-and-mice.md](cats-and-mice.md): animal movement and event ordering.
- [market.md](market.md), [needs-food-health.md](needs-food-health.md) and
  [farms.md](farms.md): shopping, home delivery and food.
