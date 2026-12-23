# Travel and distances

Status: `Decided` (D-392/D-595/D-774). Implementation and verification status are tracked
in [the build plan](../shared/v1-build-plan.md).

## Purpose and boundaries

Collect the shared travel constraints needed by work, school, gathering and
animal behavior. The designer's decision log remains authoritative. Map layout
and placement, discovery, task selection and animal behavior retain their own
specifications; this document does not resolve their open questions (see D-392 for travel).

## Decided constraints

- One standard house-width is the fixed world-space width of a level-1 house;
  upgrades and camera zoom do not change it (D-200). Screen pixels and the
  current zoom are not a substitute for world distance.
- Breakfast is ordinarily at home from 06:00 to 06:30 (D-293). If a
  household member needs an earlier departure to reach school or work, that
  household eats together earlier, no earlier than 05:30 (D-719). Residents
  leave after breakfast; the school day runs 07:00–14:15,
  with time to return home for the 18:00 meal (D-87/D-184/D-269).
- For work or school, residents prefer the bus only when the complete trip
  including walking and waiting is faster than walking; they prefer walking
  for one stop (D-728). See [bus-stops.md](bus-stops.md) for the service and
  implementation status.
- Gathered food is available at home only after physical delivery. Distant
  locations may be chosen only if a safe return home by 18:00 is guaranteed;
  activities and travel must not overrun that deadline (D-167/D-171).
  Food arriving exactly at 18:00 is added before the evening meal is allocated
  (D-172); the same boundary applies to farm and purchased food (D-175/D-177).
  The recorded [restaurant](restaurants.md) and [feast](feast.md) proposals
  describe exceptions to ordinary home dining and evening activities.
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

## Closed questions (D-392)

- **Speed:** D-774 sets adult walking to one standard house-width per
  half in-game minute; cats move at the same speed, mice at half the speed.
  Road travel takes 0.75x the time (D-370). This also applies to the visitor,
  other animals and the carriage; decorative animal locomotion scales equally.
  Journeys already in progress in an existing save finish their current route
  at their saved speed, then new routes use the current speed.
- **Coordinates and routes:** a 2D grid in standard house-widths, integer
  coordinates, y downwards. A route is the shortest path in 8 directions (a
  diagonal step costs sqrt(2)) around obstacles such as water and buildings;
  no path means unreachable.
- **Positions that matter:** houses, buildings, villagers, cats, mice and
  gatherable resources (D-381).
- **18:00 guarantee:** a task is selectable only if outward travel, task
  duration and return travel finish before 18:00. If the route is blocked on
  the way, the worker walks straight home.
- **Alternatives (D-294):** closer workplace in the same field, then another
  job, then a move (D-387); otherwise the worker learns or stays home.
- **School and workplaces:** a household may eat earlier together under D-719
  to make the destination reachable. If the 05:30 limit still prevents
  reaching a needed destination, residents seek an appropriate additional
  building. Additional-building selection is implemented; earlier household
  planning and breakfast remain open.
- **Market:** the seller travels there and back, buyers and the queen
  previously used the same speed, travel counts in the D-355 closing time, and
  a party that cannot arrive in time skips that day. D-550 supersedes the
  queen's route: she uses a road-reachable carriage route while retaining the
  former total trip time, adjusted for the current pace. Add more obstacle-free roads for access; the open
  castle drawbridge is part of the road (D-551). Pre-carriage active trips
  retain their destination, position, progress and remaining time; each
  carriage leg retains its route and destination (D-552). Pedestrians prefer
  sidewalks; animals do not (D-559). Carriage road routes follow D-392's
  eight-direction grid: diagonally adjacent road cells connect, with no
  diagonal step through a blocked building or water cell at either orthogonal
  flank (D-560).
- **Night and work minutes:** night changes only visuals; work runs from
  07:00 to the 18:00 deadline; the market opens at 07:00 and closes per D-355
  (the mockup's 19:00 is demo only).
- Discovery and the D-62 two-object test stay in
  [gathering-discovery.md](gathering-discovery.md) (D-66).

## Data and persistence dependencies

The simulation owns gameplay-relevant positions and movement; map animation must
reflect simulation state rather than define it. The current snapshot contract
defines position and route fields; see [the data contract](../shared/data-contract.md).
Exact saves must retain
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
