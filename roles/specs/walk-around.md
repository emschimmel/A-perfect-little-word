# Walk-around

Status: rules confirmed in D-524–D-580; implementation and acceptance are
tracked in `../shared/v1-build-plan.md`.

## Visitor and settings

- Walk mode controls a separate visitor, not a resident (D-524).
- The visitor's name, sex and appearance are stored per saved game. A new game
  receives the default visitor; returning to a saved game restores its visitor
  settings (D-526/D-576).
- The visitor is a presentation/control entity, not a simulated worker.

## Movement and interiors

- Outdoor movement is free of resident routes, at the resident walking speed;
  buildings and water block movement (D-517). The visitor may move and enter
  buildings while the simulation is paused; simulation-clock work waits for
  time to resume (D-567).
- Interiors are navigated physically through reachable entrances, doors and
  stairs. Walls and fixed furniture block movement. Clicking distant rooms or
  doors never teleports the visitor (D-568).
- Castle entry and crossing require the drawbridge to be fully open. Manual
  closing is allowed only when nobody occupies the bridge (D-523/D-535).
- Walk mode forces 1× simulation speed. It does not otherwise change simulation
  rules.

## Gathering and crafting

- Selecting a real tree, iron deposit, stone or plant starts the corresponding
  15-second interaction. Completion removes that exact object and gives 10
  matching resources or food; a resident collecting it first makes the
  interaction unavailable. Cancellation before completion gives nothing.
  Visitors do not find gathering chests (D-538/D-540/D-542).
- The gathering timer uses real time, including while the simulation is paused
  (D-573).
- At a wood, stone or iron workbench, the visitor selects an eligible product;
  the existing formula applies at skill 1, using the workbench and castle levels
  recorded when the action starts. Starting requires 10 matching input units
  in the backpack. Each 660 in-game work minutes consumes 10 matching input
  units; if fewer than 10 remain at a batch boundary, crafting stops and
  settles any partial work already accrued. Stop, leaving the building or
  leaving Walk mode processes work completed so far, rounding input and output
  down (D-539–D-543/D-577/D-578).
- Directly controlled visitor actions have no 18:00 work deadline. Crafting
  still waits while the simulation clock is paused and continues without a
  fixed end time until Stop or leaving the building/Walk mode (D-541/D-571).
- Saving an active gathering action preserves its remaining real-time duration.
  Saving an active crafting action preserves its selected product and accrued
  work, including the starting building/castle levels. The app does not reopen
  Walk mode after load; the action resumes when the player enters Walk mode
  again at its saved context (D-574/D-577).

## Conversations and resident instructions

- Conversations pause the simulation and end after five exchanges or Bye.
  Closing always resumes time, even if it was paused before the conversation
  (D-532/D-533).
- Local dialogue text cannot issue game actions. Only a selected instruction
  is sent to the engine, after the conversation closes and time resumes
  (D-531/D-534).
- The conversation may offer every existing resident work-task type. The
  engine validates task eligibility, workplace capacity, inputs and routes.
  If a request cannot be performed, it interrupts the current activity, uses
  autonomous task choice for the alternative, and reports the reason and
  actual alternative (D-527–D-530/D-570).
- A crafting or construction order made before 18:00 is impossible for the
  current day if normal eligibility and route constraints leave too little
  time for one complete task at its normal duration plus required travel time
  (D-582/D-583). For construction, the resident does not need the entire
  07:00–18:00 work period to remain (D-582). Interrupt as required, use
  autonomous task choice
  for the alternative, and report both the reason and alternative. Do not
  produce partial craft output or construction progress, and do not carry the
  order into tomorrow (D-580). If resident crafting is interrupted before a
  full workday's output, return all reserved input and nails; produce no
  partial output (D-579).
- One complete resident craft task takes 60 in-game work minutes, excluding
  required travel time. The task must finish before 18:00; interruption before
  completion returns reserved input and nails without partial output (D-579,
  D-580, D-584). This duration applies to resident orders, not visitor craft
  batches.
- A resident work instruction applies for the current day only; normal
  autonomous task selection resumes the next day (D-572).
- A resident order received after 18:00 is deferred until 07:00 the next day
  and the player is told it will happen tomorrow. Direct visitor actions in
  Walk mode have no such deadline (D-571).
- Preserve income and output already actually earned before an interruption.
  Apply existing interruption, reservation, transit and settlement rules only
  to unfinished work (D-569). If an order interrupts resident crafting before
  a full workday's output is produced, return all reserved raw input and nails
  to the household and produce no partial output (D-579).

## School bell

- The visitor can ring the school bell. The ringing animation lasts two seconds.
  If a teacher is inside when it finishes, the actual teacher leaves, reacts
  angrily for two seconds, returns inside and resumes the interrupted lesson
  or other task. Game time continues during the sequence
  (D-537/D-540/D-544/D-575/D-581).
- If no teacher is inside, do not invent a teacher or change resident state.

## Verification

Use the Walk-around checks in `../05-qa-playtester.md` and the detailed delivery
checklist in `../shared/v1-build-plan.md`. A rule decision is not evidence that
the feature is implemented or visually accepted.
