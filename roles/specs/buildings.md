# Buildings / workplaces

Status: `Confirmed` — core vacancy, use and collapse rules are decided.
Construction and type-specific work criteria remain separate dependencies.

## Rules
- Building types include main building, houses, school, gathering offices, crafting workplaces, markets, farms, etc. (per draft/design).
- Buildings not built yet are not shown on the map (UI rule; game state should also expose built/existing state).
- Main building never collapses (existing).
- Its level gives a village-wide bonus of 1% per level above 1 to farm and
  wood/iron/stone crafting output; gathering, hunting, school and construction
  do not receive it (D-342). See [production-rates.md](production-rates.md).
- School never collapses from disuse; market collapses after 2 unused days (D-31).
- House collapse rule is separate (see `houses.md` / D-36).
- Workplaces have workers/capacity and status.
- A house is empty when zero people are assigned to live there; being away from
  home does not remove a resident's assignment (D-88). An assigned child counts
  as a person, so a child-only house cannot collapse from vacancy solely because
  no adult lives there (D-144).
- A house collapses after 48 consecutive in-game hours vacant, measured from
  becoming vacant. Assignment at or before the deadline ends that period; a
  later vacancy starts a new one. At the exact deadline, process assignment
  before collapse (D-281/D-282).
- Workplaces and markets are unused on a day when zero people work there
  (D-88). A worker going home at the end of the day does not by itself mean
  nobody worked there during that day. Assignment alone does not count as
  work if the assigned person performs no work there.
- Chicken coops are not cared for by workers and are exempt from the
  empty/unused-building collapse rules (D-286).
- Count consecutive calendar days with no actual work at a workplace or
  market. After the second, it collapses at the next 00:00; a worked day
  resets the counter (D-283). School and main-building exceptions still
  apply. A newly built workplace opens the next calendar day after construction
  finishes at workday end; that opening day is its first possible unused day
  (D-284). D-287/D-341 specify market and farm work; criteria for other
  building types remain open.
- If actual work starts exactly at the 00:00 collapse deadline, process it
  first, reset the unused count and keep the building standing (D-285).
  Assignment alone does not count, and this does not permit night work.
- A market counts as used if a seller works there offering goods, even if no
  sale occurs (D-287).
- Actual work by a farmer counts as farm care and workplace use; after two
  unused days farm animals/crops fail and the farm collapses under the same
  deadline rule (D-341).
- Evaluate daily and when a child is born at the start of the day, someone
  starts working at a building, or someone leaves it for home at day end
  (D-88). The school and main-building collapse exceptions still apply.

## UI/data needs (requested)
- Show in Buildings tab: type, level, workers, status, and **how long empty** or **how long in use** (days).
- For the main building and chicken coops, show the vacancy/use duration as
  “not applicable” (D-288).
- A house's occupied duration runs continuously from assignment of its first
  resident until it becomes vacant. A workplace's in-use duration counts
  consecutive calendar days with actual work and resets after an unused day.
  Record complete elapsed days while retaining partial-day state (D-289).

## Separate dependencies (`TODO(design)`)
- Building-type work eligibility and handling of exceptional events remain
  with the relevant workplace, farm and assignment specifications.
- Production's handling of a main-building level change during a workday
  remains open (D-342).
- Construction prerequisites and any additional types beyond the draft's
  listed buildings; the starting buildings are recorded in the designer
  summary / D-28. The draft's starting list excludes farms and markets (D-07).

## Needed data-contract fields
- `isBuilt` / existence in snapshot
- `emptyDays` / `inUseDays` (or equivalent counters)
- `status` display-ready enum/value
