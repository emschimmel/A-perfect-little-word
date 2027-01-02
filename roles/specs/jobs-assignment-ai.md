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
  finish are not job changes. The
  [restaurant rules](restaurants.md) add an evening-work exception for
  eligible adults after school or daytime work. Adults may also gather needed
  resources after school when the trip fits the existing return deadline; their
  food preparation uses the D-789 risk-dependent adult food buffer (D-792).
- Building efficiency: upgrade cheaper/faster with more skilled workers (draft line 56).
- Queen strictness defaults to friendly and autonomous worker choices. D-90
  specifies relative intervention levels for jobs, adult and child learning,
  building, purchases and child-related decisions; see [queen.md](queen.md).
- A gatherer with fewer than two available objects at the start of the day
  chooses another profession or learns, considering household needs and queen
  strictness (D-62).
- A craftsperson without the inputs needed to exercise their craft must choose
  another activity, such as studying or gathering (D-260).
- A builder works on one building per day (D-263).
- If travel prevents reaching the chosen workplace on time, seek a different
  job, a closer workplace in the same field, or a move to another house (D-294).
  Apply existing availability, housing, move, strictness and meal rules; do not
  assume a move is possible or immediate. see
  [travel-distances.md](travel-distances.md).
- Workers seek to earn money, support their household, pursue their craft and
  improve their workplace. Crafters anticipate sales and communicate with
  others about supplies and gathering (D-81).
- Do not leave a resident waiting for market goods to become available; choose
  other feasible work, gathering or study instead (D-912).
- Rest is not an ordinary daily choice except during a festival or pregnancy.
  Children go to school even when the household food buffer is insufficient
  for adult study; plan bus journeys and departure times accordingly
  (D-972). After finishing early or losing the chosen task, an adult may start
  other work the same day; later construction and production are proportional
  to the time actually worked (D-971).
- Working residents, including teachers and restaurant workers, may take
  an hour out, including for a market visit, and must return to work. Outward
  travel, the errand and the return together fit within that hour; a bus may
  shorten the journeys. After return the day counts as a full workday,
  including for construction and production (D-913/D-956). Market stallholders
  buy within their market and do not leave work to collect eggs (D-967).
  Teachers, pupils and restaurant workers do not take egg-collection breaks,
  including on days combining school and restaurant work (D-970). **Partially
  implemented:** ordinary workers and assigned teachers may visit a market;
  assigned farm and craft workers also retain their work progress and
  mood-weighted production. Other assigned work and exceptional interruptions
  still need implementation and verification.
- Prioritize survival first, then support for the household, then village needs
  such as education. Adult study requires enough household food (D-414); children
  attend regardless of that food requirement (D-972). Adult study requires two days of household food at low risk, decreasing
  linearly to the one-day minimum at high effective risk (D-789).
  choose among adults wanting to learn brickmaking by seeded randomness (D-413).
  Scarce wood goes to the person's own household upgrade before village
  construction (D-415). The queen can take decisions over at the relevant
  strictness levels.
- Account for expected farm food output when choosing work and construction;
  address immediate food needs first, otherwise use the most urgent need
  rather than an unconditional preference for farms or housing (D-779).
- Plan the first farm against projected household consumption and material
  and construction time. The food-income forecast varies by risk as specified
  in [farms.md](farms.md) (D-785); initial implementation is awaiting balance
  and running-app verification.
- Less strict queen settings encourage worker communication; in stricter
  settings the queen increasingly directs assignments (D-81).
- When selecting eligible workers for a plan, relevant skill increases their
  chance of selection proportionally: skill 20 weighs twice skill 10 (D-945).
  This concerns selection between workers, not the D-387 tie-break between
  tasks for an individual worker. Existing eligibility, survival and other
  priority rules still apply. A
  worker required to do work they have outgrown becomes less happy and prefers
  other work; household interest and mood can affect the influence distribution
  as specified in `risk-level.md`.
- When the community needs a first teacher, a suitable volunteer is preferred;
  otherwise the queen appoints someone (D-333).
- An additional workplace of an existing type is needed when demand persists
  for two consecutive in-game days and all workplaces of that type are full.
  A workplace is full only when all its places are occupied by people actually
  working there; assignment alone is insufficient. Demand requires both a
  shortage of its products and people who want to work there but cannot obtain
  a place. Choose between upgrading and building according to which provides
  extra places soonest. Existing construction priorities and resource
  requirements still apply (D-449–D-452). If both take exactly the same
  estimated time, prefer upgrading the existing workplace (D-483).
- If no workplace of a type exists, a shortage of its products can trigger the
  first workplace even without an adult with the corresponding skill (D-487).
  Existing construction priorities, resources and constraints still apply.
- A product is scarce when yesterday's available village stock at day end is
  lower than the quantity of that product sold yesterday. No sales alone signal
  no shortage; existing explicit needs such as construction materials still
  count (D-482). Count each existing identifiable product once, including
  household and queen inventories, market reservations, goods in transit,
  assigned tools, household reserves and coop food (D-484).
- Preserve goods whose product identity cannot be recovered, but exclude them
  from product-specific shortage calculations. Calculate only after a complete
  day of identifiable data exists; do not invent history (D-485).
- Among eligible scarce products of one workplace, produce the product with the
  largest sales-minus-stock shortage; use the existing product order on ties.
  This may override the first-eligible product choice, without overriding
  eligibility or explicit requirements (D-486).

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
