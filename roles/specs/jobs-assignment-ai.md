# Jobs / assignment / AI

Status: `Proposed`

## Purpose
Define how workers choose or are assigned jobs.

## Confirmed / recorded rules
- Simulation is autonomous in v1 (no player control over rules/actions) (D-23, draft line 24).
- Worker has a job and may follow profession or work for need (draft line 134-135).
- Building efficiency: upgrade cheaper/faster with more skilled workers (draft line 56).
- Queen strictness controls autonomy (D-54 confirmed):
  - Friendly/low: people decide jobs/tasks themselves.
  - Middle: queen sometimes assigns/steers, but tolerates own choices.
  - Strict/high: queen decides who works where and what everyone does.

## Open (`TODO(design)`)
- D-10 `blocking`: How adults learn, teaching effect, productivity impact, switching rules.
- D-18 `v1`: Who decides where a worker works (skill, house need, building need).
- D-19 `v1`: Ordering when worker could both gather and build.
- Exact meaning of strictness levels (thresholds/behavior).
- Job priority when hungry/homeless/building unfinished.

## Needed data-contract fields
- Current job/assignment (exists).
- `queenStrictness` setting (proposed).
- Optional assignment reason/debug (TBD).

## Sources
- `roles/01-game-designer.md`: D-10, D-18, D-19, D-23, D-54
- `first-draft.md`: lines 24, 53-57, 96-105, 134-135
