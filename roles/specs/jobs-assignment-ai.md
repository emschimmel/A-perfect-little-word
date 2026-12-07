# Jobs / assignment / AI

Status: `Decided`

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

## Closed questions (D-387)
- Assignment: each morning, in worker-ID order, the highest-scoring task wins
  (survival 3, household 2, village need 1); ties by profession/skill, then
  saved seeded randomness.
- Hunger, homelessness or an unfinished building: hunger and homelessness are
  survival, so food and earning come before building or learning.
- Queen intervention (at the D-90 level) overrides the morning choice with
  the same scoring but survival 4, village need 3, household 2; otherwise the
  worker's own choice stands.
- Gatherer without two objects / crafter without inputs: highest-scoring other
  task (learning = village need 1), ties by seed.
- Travel (D-294): closer workplace in the same field, then another job, then
  a move; otherwise the day is spent learning or at home without work.
- D-81: no message system; desires and demand derive from yesterday's stock
  and sales; conflicting goals go to the highest score.
- First teacher (D-333): volunteer is the adult with the highest teaching
  skill (lowest ID on a tie); triggered when school-age children are present
  and there is no teacher; otherwise the queen appoints the same person.
- Gather-or-build order: D-386(d).
- Discovery details stay in `gathering-discovery.md` (D-66).

## Needed data-contract fields
- Current job/assignment (exists).
- `queenStrictness` setting (proposed).
- Optional assignment reason/debug (TBD).

## Sources
- `roles/01-game-designer.md`: D-10, D-11, D-25, D-54, D-62, D-63, D-66, D-387
- `first-draft.md`: lines 24, 53-57, 96-105, 134-135
- [gathering-discovery.md](gathering-discovery.md)
