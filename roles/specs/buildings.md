# Buildings / workplaces (proposal)

Status: empty definition and evaluation events confirmed (D-88); other details proposed.

## Rules
- Building types include main building, houses, school, gathering offices, crafting workplaces, markets, farms, etc. (per draft/design).
- Buildings not built yet are not shown on the map (UI rule; game state should also expose built/existing state).
- Main building never collapses (existing).
- School never collapses from disuse; market collapses after 2 unused days (D-31).
- House collapse rule is separate (see `houses.md` / D-36).
- Workplaces have workers/capacity and status.
- A house is empty when zero people are assigned to live there; being away from
  home does not remove a resident's assignment (D-88). An assigned child counts
  as a person, so a child-only house is not empty under this definition; whether
  it can collapse under D-36's separate wording remains open.
- Any other building is empty on a day when zero people work there that day
  (D-88). A worker going home at the end of the day does not by itself mean
  nobody worked there during that day.
- Evaluate daily and when a child is born at the start of the day, someone
  starts working at a building, or someone leaves it for home at day end
  (D-88). The school and main-building collapse exceptions still apply.

## UI/data needs (requested)
- Show in Buildings tab: type, level, workers, status, and **how long empty** or **how long in use** (days).

## Open (`TODO(design)`)
- Counter boundaries and reset rules: how partial days and the stated events
  affect consecutive empty/in-use days and collapse timing (D-88).
- Does an assigned worker who does no work count, and how is work at coops,
  markets or the main building identified? Can a child-only house collapse
  under D-36 despite not being empty under D-88?
- Construction prerequisites and any additional types beyond the draft's
  listed buildings; the starting buildings are recorded in the designer
  summary / D-28. The draft's starting list excludes farms and markets.

## Needed data-contract fields
- `isBuilt` / existence in snapshot
- `emptyDays` / `inUseDays` (or equivalent counters)
- `status` display-ready enum/value
