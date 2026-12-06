# Jobs / assignment / AI

Status: `Proposed`

## Purpose
Define how workers choose or are assigned jobs.

## Confirmed / recorded rules
- Simulation is autonomous in v1; the player can set queen strictness (D-54).
  Other mockup editing controls do not by themselves define game actions.
- Worker has a job and may follow profession or work for need (draft line 134-135).
- Building efficiency: upgrade cheaper/faster with more skilled workers (draft line 56).
- Queen strictness defaults to friendly and autonomous worker choices. D-90
  specifies relative intervention levels for jobs, adult and child learning,
  building, purchases and child-related decisions; see [queen.md](queen.md).
  Thresholds and intervention mechanics remain open.
- A gatherer with fewer than two available objects at the start of the day
  chooses another profession or learns, considering household needs and queen
  strictness (D-62). The precise policy and discovery mechanics remain open
  (D-63/D-66).
- Workers seek to earn money, support their household, pursue their craft and
  improve their workplace. Crafters anticipate sales and communicate with
  others about supplies and gathering (D-81).
- Less strict queen settings encourage worker communication; in stricter
  settings the queen increasingly directs assignments (D-81).

## Open (`TODO(design)`)
- D-10/D-11: Teaching effect, productivity impact and switching rules.
- D-25/D-54: Assignment algorithm, balancing skill, house and building needs.
- D-25 `v1`: Ordering when a worker could both gather and build.
- Exact meaning of strictness levels (thresholds/behavior).
- Job priority when hungry/homeless/building unfinished.
- D-81: How are desires, messages, anticipated demand and queen directives
  represented, weighed and updated? What happens on conflicting goals?

## Needed data-contract fields
- Current job/assignment (exists).
- `queenStrictness` setting (proposed).
- Optional assignment reason/debug (TBD).

## Sources
- `roles/01-game-designer.md`: D-10, D-11, D-25, D-54, D-62, D-63, D-66
- `first-draft.md`: lines 24, 53-57, 96-105, 134-135
- [gathering-discovery.md](gathering-discovery.md)
