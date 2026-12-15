# Walk-around

Status: rules confirmed in D-524–D-590; implementation and acceptance are
tracked in `../shared/v1-build-plan.md`.

## Visitor and settings

- Walk mode controls a separate visitor, not a resident (D-524).
- The visitor's name, sex and appearance are stored per saved game. A new game
  receives the default visitor; returning to a saved game restores its visitor
  settings (D-526/D-576).
- The visitor is a presentation/control entity, not a simulated worker.

## Movement and interiors

- When starting Walk mode, place the visitor at a safe position near the
  centre of the currently visible map area, not the centre of the entire map.
  An active saved action still resumes at its saved context (D-574).
- Outdoor movement is free of resident routes, at the resident walking speed
  under D-595;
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
- For an original member of an immigrant household, the resident's replies use
  the household's assigned language during its first 180 days; the visitor
  continues using the selected UI language. This applies identically to
  telephone and in-person conversations (D-589). Later-born or adopted
  residents are not assigned that language.
- Local dialogue text cannot issue game actions. Only a selected instruction
  is sent to the engine, after the conversation closes and time resumes
  (D-531/D-534).
- The conversation offers a work type only when a matching work location has a
  free worker slot. Each option shows the resident's current skill level.
  Unstarted autonomous daily assignments do not occupy slots; slots are
  available when residents are home or have not begun work. A divine order
  occupies its chosen slot. Replan other residents only if they are still at
  home and have not started work or a journey; use the existing autonomous
  policy at the current time and choose only tasks that can be completed in
  full, including required travel, before the 18:00 cutoff. Do not start a
  partial-day task or prorate its ordinary output. Do not redirect residents
  already travelling (D-587/D-592/D-593). The resident
  travels to the selected work location; travel time
  counts, and production starts on arrival (D-586).
- A divine order interrupts the current activity immediately. Age, skill,
  pregnancy, time of day and ordinary task eligibility do not prevent the
  requested work from starting. The only reason not to begin or continue a
  required-input task is insufficient material (D-586).
- The order ends at 18:00 on the day it was issued if received before 18:00,
  or at 18:00 the following day if received at or after 18:00. A work unit
  started before that cutoff is completed even if it finishes later; no
  additional unit starts after that completion. Continue the ordered work and
  consume its normal inputs while available (D-586).
- If travel delays arrival until after the cutoff, the resident still starts
  and completes one work unit before returning home (D-587).
- Work types whose ordinary output is settled per day produce output in
  proportion to the actual minutes worked, using their existing full-day rate
  (D-588).
- If required material is unavailable when ordered, or runs out before the
  cutoff, the resident returns home, sleeps and resumes autonomous work
  selection after breakfast. A resident may miss meals while following the
  order. Preserve output already earned before interruption (D-586).
- D-527–D-530 and D-569–D-585 remain relevant to other visitor/resident
  behavior where not superseded; they do not add eligibility, deferral,
  fallback or refund rules to a D-586 divine work order.

## Market

- A visitor may buy actual market offers only through the same cutoff as
  resident buyers: up to 10 in-game minutes before that market closes. After
  this cutoff, the market may remain open for the queen's final shopping
  window, but visitor purchases are unavailable (D-354/D-590).
- Divine farm orders are allowed at farming skill level 0; calculate output
  using skill level 1 as the minimum formula input (D-586/D-591).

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
