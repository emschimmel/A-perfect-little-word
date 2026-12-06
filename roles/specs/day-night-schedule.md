# Day/night schedule (proposal)

Status: `Proposed` (D-48)

## Rules
- 1 real day = 5 minutes (existing). Villagers also have an in-world clock.
- Sun rises at **07:00**.
- Sun sets at **19:00**.
- After sunrise: villagers go to work/school.
- Just before sunset: villagers go home; chickens go into the coop.
- Night: everyone is inside their house with lights on; map is dim/dusky.
- Warm light is visibly shown through the actual house windows at night.
- When inside at night, villagers are shown sitting in front of the window (visual).

## Open (`TODO(design)`)
- Exact minute schedule for work/school/market transitions.
- Whether night affects production or only visuals/schedule.
- How schedule interacts with speed/pause.

## Needed data-contract fields
- `villageClockMinutes` or equivalent display time
- `isSunUp` / day phase enum (optional convenience)
