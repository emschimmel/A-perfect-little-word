# Jobs / assignment / AI

Status: `Proposed`

## Purpose
Define how workers choose or are assigned jobs.

## Confirmed / recorded rules
- Simulation is autonomous in v1; the player can set queen strictness (D-54).
  Other mockup editing controls do not by themselves define game actions.
- Worker has a job and may follow profession or work for need (draft line 134-135).
- Choose work once per day, with no half-day job changes. Resolve known
  ineligibility before finalizing the choice; a later food-wage shortage does
  not change that day's work (D-307). Errands and a teacher's 14:15 school
  finish are not job changes. Exceptional interruptions remain open.
- Building efficiency: upgrade cheaper/faster with more skilled workers (draft line 56).
- Queen strictness defaults to friendly and autonomous worker choices. D-90
  specifies relative intervention levels for jobs, adult and child learning,
  building, purchases and child-related decisions; see [queen.md](queen.md).
  Thresholds and intervention mechanics remain open.
- A gatherer with fewer than two available objects at the start of the day
  chooses another profession or learns, considering household needs and queen
  strictness (D-62). The precise policy and discovery mechanics remain open
  (D-63/D-66).
- A craftsperson without the inputs needed to exercise their craft must choose
  another activity, such as studying or gathering (D-260); the selection
  policy and handling of later input shortages remain open.
- A builder works on one building per day (D-263). Interrupted tasks and
  exceptional assignment changes remain open.
- If travel prevents reaching the chosen workplace on time, seek a different
  job, a closer workplace in the same field, or a move to another house
  (D-294). Apply existing availability, housing, move, strictness and meal
  rules; do not assume a move is possible or immediate. Priority and what
  happens when no alternative is available remain open; see
  [travel-distances.md](travel-distances.md).
- Workers seek to earn money, support their household, pursue their craft and
  improve their workplace. Crafters anticipate sales and communicate with
  others about supplies and gathering (D-81).
- Prioritize survival first, then support for the household, then village
  needs such as education. The queen can take decisions over at the relevant
  strictness levels; exact triggers and conflicts remain open (D-336/D-90).
- Less strict queen settings encourage worker communication; in stricter
  settings the queen increasingly directs assignments (D-81).
- When the community needs a first teacher, a suitable volunteer is preferred;
  otherwise the queen appoints someone (D-333). Suitability and the trigger
  remain open.

## Open (`TODO(design)`)
- D-10/D-11: Skill and full-day school formulas are decided; exact
  assignment planning and extraordinary interruptions remain open.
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
