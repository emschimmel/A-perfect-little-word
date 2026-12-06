# Jobs / assignment / AI

Status: `Proposed`

## Purpose
Define how workers choose or are assigned jobs.

## Confirmed / recorded rules
- Simulation is autonomous in v1; the player can set queen strictness (D-54).
  Other mockup editing controls do not by themselves define game actions.
- Worker has a job and may follow profession or work for need (draft line 134-135).
- Building efficiency: upgrade cheaper/faster with more skilled workers (draft line 56).
- Queen strictness controls autonomy (D-54 confirmed):
  - Friendly/low: people decide jobs/tasks themselves.
  - Middle: queen sometimes assigns/steers, but tolerates own choices.
  - Strict/high: queen decides who works where and what everyone does.
- A gatherer with fewer than two available objects at the start of the day
  chooses another profession or learns, considering household needs and queen
  strictness (D-62). The precise policy and discovery mechanics remain open
  (D-63/D-66).

## Open (`TODO(design)`)
- D-10/D-11: Teaching effect, productivity impact and switching rules.
- D-25/D-54: Assignment algorithm, balancing skill, house and building needs.
- D-25 `v1`: Ordering when a worker could both gather and build.
- Exact meaning of strictness levels (thresholds/behavior).
- Job priority when hungry/homeless/building unfinished.

## Needed data-contract fields
- Current job/assignment (exists).
- `queenStrictness` setting (proposed).
- Optional assignment reason/debug (TBD).

## Sources
- `roles/01-game-designer.md`: D-10, D-11, D-25, D-54, D-62, D-63, D-66
- `first-draft.md`: lines 24, 53-57, 96-105, 134-135
- [gathering-discovery.md](gathering-discovery.md)
