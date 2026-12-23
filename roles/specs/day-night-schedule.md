# Day/night schedule

Status: `Decided` (D-87/D-166/D-184/D-186/D-215, D-392, D-397, D-774).

## Rules
- One in-game day takes 15 real minutes at 1× and runs from 00:00 to the next
  00:00; 24 in-game hours progress linearly (D-215/D-774).
- Residents ordinarily eat at home 06:00–06:30 and 18:00–18:30; under the
  baseline they leave after breakfast and return for the evening meal
  (D-166/D-167/D-293).
  D-719 allows a household to eat breakfast earlier together, not before
  05:30, for travel to school or work. Only households needing earlier
  departure plan work or school earlier; other households retain their normal
  planning time (D-720). Village food shortages now schedule an early shared
  breakfast and 06:00 departure for food workers whose hunting/farm commute or
  for market sellers whose market trip is otherwise too long. Sellers may
  arrive before the 07:00 market opening, but trade does not begin early.
  Early planning for other work and school destinations remains open.
- The [restaurant rules](restaurants.md) add evening dining out and restaurant
  work after school or other daytime work. The [feast rules](feast.md) close
  ordinary businesses and the bus and allow individual stall meals or home
  fallback. See the build plan for implementation status.
- The queen wakes at 07:00 and eats breakfast until 07:30; she cannot leave for
  a market before 07:30 (D-438/D-439/D-443).
- Sun rises at **07:00** (D-184).
- Sun sets at **19:00** (D-186); mice search for food between sunset and
  sunrise at 07:00.
- After breakfast villagers may travel to work/school before sunrise at 07:00
  (D-293/D-719); school starts at sunrise (D-87/D-184).
- A worker unable to reach a chosen workplace on time seeks alternative work,
  a closer workplace in the same field or a move (D-294), subject to
  availability and existing move rules.
- School runs from daylight start until 14:15; school-age children may play
  afterwards without learning (D-87/D-184).
- Food wages are paid at 18:00 before household dinner (D-306). D-307's
  once-per-day work choice is the baseline; restaurant rules record
  an additional evening-work exception.
- Just before sunset, villagers normally go home and chickens go into the
  coop. The restaurant and feast rules above include evening activities.
- At night the map is dim/dusky and occupied houses show light.
- Warm light is visibly shown through the actual house windows at night.
- When inside at night, villagers are shown sitting in front of the window (visual).
- The HTML mockup changes map lighting and day/night visuals automatically with
  its running clock; pause stops this progression and speed changes its rate.
  There is no manual moment selector or explanatory night text on the map.
- Pause stops game time; speed changes elapsed real time, not the outcomes of a
  simulated day (see [save-time-controls.md](save-time-controls.md)).

- Seasons ([`seasons.md`](seasons.md)) reuse this day clock; season
  length and starting season: D-345.

## Closed questions (D-392/D-397)
- Work/market minutes, travel, school reachability and night: decided in
  D-392; see [travel-distances.md](travel-distances.md). Night affects only
  visuals, not production.
- Ordering around day boundaries: D-397.

## Needed data-contract fields
- `villageClockMinutes` or equivalent display time
- `isSunUp` / day phase enum (optional convenience)
