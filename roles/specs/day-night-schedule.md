# Day/night schedule (proposal)

Status: clock, meals, sunrise, sunset and school window are decided
(D-87/D-166/D-184/D-186/D-215); other schedule details remain proposed.

## Rules
- One in-game day takes 5 real minutes at 1× and runs from 00:00 to the next
  00:00; 24 in-game hours progress linearly (D-215).
- In v1 residents eat at home 06:00–06:30 and 18:00–18:30; they leave after
  breakfast and must be back by the evening meal (D-166/D-167/D-293).
- Sun rises at **07:00** (D-184).
- Sun sets at **19:00** (D-186); mice search for food between sunset and
  sunrise at 07:00.
- After breakfast at 06:30: villagers may travel to work/school before sunrise
  at 07:00 (D-293); school starts at sunrise (D-87/D-184).
- A worker unable to reach a chosen workplace on time seeks alternative work,
  a closer workplace in the same field or a move (D-294), subject to
  availability and existing move rules.
- School runs from daylight start until 14:15; school-age children may play
  afterwards without learning (D-87/D-184).
- Food wages are paid at 18:00 before household dinner (D-306). Work is chosen
  once per day; teacher school hours and errands are unchanged (D-307).
- Just before sunset: villagers go home; chickens go into the coop.
- Night: everyone is inside their house with lights on; map is dim/dusky.
- Warm light is visibly shown through the actual house windows at night.
- When inside at night, villagers are shown sitting in front of the window (visual).
- The HTML mockup changes map lighting and day/night visuals automatically with
  its running clock; pause stops this progression and speed changes its rate.
  There is no manual moment selector or explanatory night text on the map.
- Pause stops game time; speed changes elapsed real time, not the outcomes of a
  simulated day (see [save-time-controls.md](save-time-controls.md)).

- Proposed seasons ([`seasons.md`](seasons.md)) reuse this day clock; season
  length and starting season are `TODO(design)`.

## Open (`TODO(design)`)
- Exact minute schedule for work/market transitions.
- Travel calculations, school placement and behavior if the 06:30–07:00
  journey cannot be completed in time remain open (D-293); see
  [travel-distances.md](travel-distances.md).
- Whether night affects production or only visuals/schedule.
- Exact task resolution and ordering around day boundaries.

## Needed data-contract fields
- `villageClockMinutes` or equivalent display time
- `isSunUp` / day phase enum (optional convenience)
