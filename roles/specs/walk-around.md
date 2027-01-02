# Walk-around

Status: rules confirmed in D-524–D-620; implementation and acceptance are
tracked in `../shared/v1-build-plan.md`.

## Visitor and settings

- Doors are slightly taller than all people; window tops align with door tops
  inside and outside, and doors do not overlap interior windows. Person sizes
  are brought closer together (D-622).
- The visitor can sit on chairs, picnic tables, garden sets, the throne, sofas,
  and dining and classroom chairs (D-622).
- Clicking the carriage while it is parked in the courtyard seats the visitor
  inside. The queen joins them for her ride and the visitor travels with the
  carriage. A centred popup offers an exit only at the starting point or
  destination, not when a journey is paused (D-623). The backpack button remains
  available in the carriage without covering the exit popup. The carriage view
  updates both buses from the current snapshot; safe vehicle separation on the
  road remains subject to D-739.

- Walk mode controls a separate visitor, not a resident (D-524).
- The visitor's name, sex and appearance are stored per saved game. A new game
  receives the default visitor; returning to a saved game restores its visitor
  settings (D-526/D-576).
- The visitor is a presentation/control entity, not a simulated worker.

## Movement and interiors

- When starting Walk mode, place the visitor at the nearest safe position to
  the centre of the currently visible map area, not the centre of the entire
  map. Outdoor spawn positions are restricted to the stable component reachable
  from the village square with the drawbridge closed; if the viewport is over a
  disconnected area, choose the nearest valid position in that component
  (D-640). An active saved action still resumes at its saved context (D-574).
- Outdoor movement is free of resident routes, at half the former visitor
  speed (D-798);
  buildings and water block movement (D-517). The visitor may move and enter
  buildings while the simulation is paused; simulation-clock work waits for
  time to resume (D-567).
- Interiors are navigated physically through reachable entrances, doors and
  stairs. Walls and fixed furniture block movement. Clicking distant rooms or
  doors never teleports the visitor (D-568).
- In house interiors, show residents actually at home engaged in varied
  age-appropriate activities outside meals instead of standing idle in the
  dining room. These activities are illustrative and do not change gameplay
  (D-973).
- Visitor translation in enclosed interiors remains unchanged, with a slower
  walking animation (D-798); turns are unchanged. Gardens, playgrounds, fields,
  pastures, the courtyard and balcony use the new outdoor speed. This is
  presentation control only and does not change resident travel or simulation
  time.
- Castle entry and crossing require the drawbridge to be fully open. Manual
  closing is allowed only when nobody occupies the bridge (D-523/D-535).
- Walk mode forces 1× simulation speed. It does not otherwise change simulation
  rules.

## Gathering and crafting

- Selecting a real tree, iron deposit, stone or plant starts the corresponding
  15-second interaction. Completion removes that exact object and gives 10
  matching resources or food; a resident collecting it first makes the
  interaction unavailable. Award the visitor 1 XP per resource unit to the
  matching gathering skill (D-632). Cancellation before completion gives
  nothing.
  Visitors do not find gathering chests (D-538/D-540/D-542).
- The gathering timer uses real time, including while the simulation is paused
  (D-573).
- At a wood, stone or iron workbench, the visitor selects an eligible product;
  the existing formula applies using the visitor's relevant crafting skill
  level and the workbench and castle levels recorded when the action starts.
  Freeze that skill level for the whole continuous action: XP level-ups earned
  during it affect only a later action (D-633). Award XP equal to the recipe's
  minimum required skill level per produced item (D-631/D-632). Starting
  requires 10 matching input units in the backpack. Each 660 in-game work
  minutes consumes 10 matching input units; if fewer than 10 remain at a batch
  boundary, crafting stops and settles any partial work already accrued. Stop,
  leaving the building or leaving Walk mode processes work completed so far,
  rounding input and output down (D-539–D-543/D-577/D-578).
- Directly controlled visitor actions have no 18:00 work deadline. Crafting
  still waits while the simulation clock is paused and continues without a
  fixed end time until Stop or leaving the building/Walk mode (D-541/D-571).
- Saving an active gathering action preserves its remaining real-time duration.
  Saving an active crafting action preserves its selected product and accrued
  work, including the starting building/castle levels. The app does not reopen
  Walk mode after load; the action resumes when the player enters Walk mode
  again at its saved context (D-574/D-577). A saved craft reopens its workshop
  with the visitor near the workbench and its stop control available. If the
  workshop is no longer available, entering Walk settles it automatically with
  the normal partial-work settlement. There is no action-busy notice: starting
  gathering on another object cancels a stale saved gathering action (no
  reward), and gathering or starting a craft elsewhere first settles a stale
  saved craft. Only real save failures are reported.

## Conversations and resident instructions

- Conversations pause the simulation and end after five exchanges or Bye.
  Closing always resumes time, even if it was paused before the conversation
  (D-532/D-533).
- The greeting uses a curated exchange immediately; an enabled local dialogue
  model may generate later replies without delaying the start.
- After the greeting, three random unused follow-up lines are offered as
  buttons; selecting one produces a matching reply. A line is not repeated
  within that conversation (D-620).
- For an original member of an immigrant household, the resident's replies use
  the household's assigned language during its first 180 days; the visitor
  continues using the selected UI language. This applies identically to
  telephone and in-person conversations (D-589). Later-born or adopted
  residents are not assigned that language.
- Local dialogue text cannot issue game actions. Only a selected instruction
  is sent to the engine, after the conversation closes and time resumes
  (D-531/D-534). Gifts are an exception: pressing Give transfers the selected
  items during the conversation, which stays open, and the resident thanks the
  visitor after success. Multiple gifts can be given in the same conversation,
  in person or by telephone (D-618).
- After the greeting, a resident asks for one randomly chosen kind that their
  household lacks and the visitor carries, including crafted goods. No request
  is made without a known eligible kind. Each successful gift adds a separate
  thank-you to the conversation transcript (D-619).
- For telephone requests, a food or crafted subtype may be requested when
  that subtype is absent even if another subtype of its main category is
  present. The visitor must carry it (D-687/D-708). This extension is not yet
  implemented.
- A visitor-directed return home may cross days. A deferred dinner is served
  on arrival, or counted as missed before the next scheduled meal if the
  resident has not arrived (D-616).
- For exactly simultaneous arrivals, deliver carried goods before distributing
  deferred dinners by household and D-161 priority. Process different arrival
  times in order, before a scheduled meal or later errands (D-617).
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
- If a traveller arrives at a workplace whose last place was taken by a
  divine order, the traveller chooses another normal task on arrival instead
  of working over capacity (D-612).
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
- A market worker arriving after closing works one full market workday after
  arrival, even without a sale (D-597).
- A resident ordered to sell while away from home first collects the
  household's sale stock at home and then travels to the market (D-598).
- A construction site's builder capacity follows the workplace capacity table
  for its target level (D-599).
- A construction instruction can start a house upgrade when its household can
  pay and that house has no active upgrade (D-716/D-780). Running-app
  verification remains open.
- A divine builder with skill level 0 uses level 1 as the minimum input for
  the construction-progress calculation (D-600).
- When the construction project completes, an active divine builder stops
  immediately and goes home (D-601).
- A divine builder who starts work after 18:00 receives that day's food wage
  at 18:00 the following day, subject to the existing shortage and
  later-payment rules (D-604).
- If an older deferred food wage and a new wage are both due for one resident
  and food is insufficient, pay that resident's oldest wage first (D-611).
- Divine school orders do not extend teaching or learning outside normal
  school hours (D-602).
- A resident given a school order outside school hours travels to school and
  waits there until the next school day (D-609).
- An order given after school closes but before 18:00 continues past the
  ordinary cutoff so that the resident can attend or teach the next morning
  (D-610).
- A teacher without pupils or a pupil without a teacher chooses another
  normal activity instead (D-603).
- A teacher or pupil waits for an assigned counterpart who is still travelling
  to the school (D-613).
- For an order to study, the player selects the skill to be learned (D-605).
- A partial lesson earns its normal D-632 XP award in proportion to actual
  lesson time; D-632 supersedes D-606's rounding to whole progress units.
- Actual partial attendance counts as one school day per calendar day;
  travelling or waiting without a lesson does not count (D-615).
- A teacher who actually teaches a partial lesson receives the full daily food
  wage, subject to the normal payment rules (D-607).
- The existing daily pencil roll applies when a resident actually teaches or
  attends a lesson, including a partial lesson (D-608).
- If a resident taught or studied different skills that day, their one pencil
  roll targets the skill from their last actual lesson (D-614).
- Work types whose ordinary output is settled per day produce output in
  proportion to the actual minutes worked, using their existing full-day rate
  (D-588).
- If required material is unavailable when ordered, or runs out before the
  cutoff, the resident returns home, sleeps and resumes autonomous work
  selection after breakfast. A resident may miss meals while following the
  order. Preserve output already earned before interruption (D-586).
- For an interrupted divine crafting order, retain earned output, consume raw
  input proportionally to time worked rounded up to whole units, and consume
  nails according to whole products made. Return unused reserved inputs and
  nails to the household (D-596).
- D-527–D-530 and D-569–D-585 remain relevant to other visitor/resident
  behavior where not superseded; they do not add eligibility, deferral,
  fallback or refund rules to a D-586 divine work order.

## Market

- In a house, the refrigerator represents the actual household food stock.
  The ground-floor hallway has a clickable chest for all other household
  materials and crafted items. Each opens a centred interface for transferring
  selected quantities between that household and the visitor's backpack. In
  single-player, pause while the interface is open and restore the previous
  pause state on close (D-621). During multiplayer, time continues (D-835).
  Implementation and interactive acceptance are open.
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
