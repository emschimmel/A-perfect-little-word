# Day/night schedule (proposal)

Status: `Proposed` (D-48)

## Rules
- One in-game day takes 5 real minutes. Villagers also have an in-world clock.
- Sun rises at **07:00**.
- Sun sets at **19:00**.
- After sunrise: villagers go to work/school.
- School runs from daylight start until 14:15; school-age children may play
  afterwards without learning (D-87). The 07:00 sunrise remains proposed for
  the engine, not a separately confirmed school-start time.
- Just before sunset: villagers go home; chickens go into the coop.
- Night: everyone is inside their house with lights on; map is dim/dusky.
- Warm light is visibly shown through the actual house windows at night.
- When inside at night, villagers are shown sitting in front of the window (visual).
- The HTML mockup changes map lighting and day/night visuals automatically with
  its running clock; pause stops this progression and speed changes its rate.
  There is no manual moment selector or explanatory night text on the map.
- Pause stops game time; speed changes elapsed real time, not the outcomes of a
  simulated day (see [save-time-controls.md](save-time-controls.md)).

## Open (`TODO(design)`)
- Exact minute schedule for work/market transitions and the engine's sunrise.
- Whether night affects production or only visuals/schedule.
- Exact relationship between day boundaries, task resolution and clock events.

## Needed data-contract fields
- `villageClockMinutes` or equivalent display time
- `isSunUp` / day phase enum (optional convenience)
