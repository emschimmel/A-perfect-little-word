# v1 build plan

## Progress

The previous weighted project percentages were estimates without a current,
complete task inventory; they are retired rather than presented as measured
progress. The counts below cover only the explicit feature checklists in this
plan, not all v1 work. A checked item counts as complete; partially built,
unverified and blocked items count as zero. Each checklist item has equal
weight, regardless of its size, so these percentages are **not estimates of
effort, playable features or the whole game's completion**.

| Checklist | Completed / total | Completed |
|-----------|------------------:|----------:|
| Royal carriage and stable | 2 / 9 | 22.2% |
| Immigration | 5 / 9 | 55.6% |
| Telephone booths | 1 / 6 | 16.7% |
| Walk: requirements and foundations | 5 / 7 | 71.4% |
| Walk: visitor identity and settings | 2 / 5 | 40.0% |
| Walk: outdoor movement and map controls | 6 / 14 | 42.9% |
| Walk: building interiors and navigation | 0 / 14 | 0.0% |
| Walk: conversations and local dialogue | 0 / 11 | 0.0% |
| Walk: resident instructions | 0 / 13 | 0.0% |
| Walk: market, backpack and gifts | 0 / 11 | 0.0% |
| Walk: animal and playground interactions | 2 / 7 | 28.6% |
| Walk: integration, persistence and acceptance | 1 / 9 | 11.1% |
| **Walk checklist subtotal** | **15 / 91** | **16.5%** |
| **All four checklists** | **20 / 115** | **17.4%** |

Several items at 0% have substantial partial implementation; see their 🟡
statuses below. Recorded decisions count as completed checklist items, not as
implemented gameplay. The subtotal is included in, not added to, the total.

**Other v1 work:** prerequisites and build tooling exist; engine, persistence,
front-end, integration and balance still have open work and do not have a
complete countable inventory here. In particular, pregnancy is incomplete;
real-window and recovery verification remain; previous food-survival and risk
calibration conclusions are invalid because farm functionality was incomplete.

## Task tracking

**Current delivery order (user priority):** road appearance first; royal
carriage and stable next; telephone booths and immigration after that; then
walk mode, followed by the remaining bugs. Independent implementation may
proceed in parallel. Verification accompanies delivery rather than displacing
it, and an item is not marked complete on an unverified claim.

**Status per priority (honest, nothing visually accepted; the app was not
launched in this round):**

| # | Priority | Status |
|---|----------|--------|
| 1 | Road appearance | Wider sidewalks, streetlights including all four central-square corners, pedestrian route projection, booths and park-count changes have focused App coverage; integrated-window and night-illumination checks remain |
| 2 | Carriage | Queen visits, legacy-trip compatibility, market trips and road routing pass focused GameCore/App tests; running-window checks remain |
| 2 | Stable | v27 supplies carriage and stable state; snapshot-driven stable and courtyard navigation have focused tests. Keeper hours are decided by D-552; running-window visual check remains. |
| 3 | Telephone booths | Booths, selection, call lifecycle, outdoor phone pose done; indoor pose and stable placement open |
| 3 | Immigration | Per-game switch, day-boundary arrivals, family/workplace placement and v33 contract implemented. Immigrant language assignment, conversation responses and house flag are implemented; SwiftPM App build passes, running-window check remains |
| 4 | Walk mode | Implemented: saved late gathering orders apply at 07:00; visitor movement uses resident pace across outdoor and supported interiors; gathering and 60-minute resident craft orders are wired through the conversation. Open: safe autonomous alternatives for impossible orders, other resident task types, several navigation items and live-app acceptance. |
| 5 | Other bugs | Market task selection now permits starter adults with no trading skill; the seed-42 first-farm regression still fails because the queen receives no iron. Further progress needs the market-reserve decision below. |

Open test blocker: the latest targeted farm run passes
`fullStarterHousesDoNotCauseUnusableNewHouse` but still fails
`newVillageBuildsFarmWithoutWastingMaterialsOnUnusableHouses`: seed 42 keeps
both starter houses but does not build a farm within 30 days. The trace shows
the queen has no iron while households retain iron for their own upgrades; the
designer's existing open market-reserve decisions block choosing a new selling
priority. The previous full GameCore run had 554 tests and 3 failing
assertions, including this scenario and `riskSoaks` (births 50 vs expected
8–28, starvation 43 vs expected 0–24); the full suite has not been rerun after
the current changes. The App builds; no visual acceptance is claimed because
the app was not launched. No tests were added.

## Save games (update)
Per the designer, all earlier saved games and backups were deleted from normal
storage; migrating older saves is out of scope.

For every area of work, maintain specific tasks under the relevant category and
put a status icon at the start of each item. Update the item when its status
changes, including immediately after completing work. For checkbox tasks,
✅ means the whole stated task is verified; 🟡 means partly implemented or
verification outstanding; ⬜ means open; ⚠️ means blocked (state why). For
the older non-checkbox bug list, ✅ denotes implemented, not necessarily
visually accepted. Never count implementation alone as visual acceptance.

## Save games
Preserve existing saved games and backups; older saves still need compatible
loading when saved state changes. For future demonstrations use the integrated
app and normal storage, as requested; do not create separate demo bundles or
save roots. Never delete or overwrite the user's games to prepare a review.

## Engine and contract tasks

### Royal carriage and stable (D-550)

- [x] ✅ Record the carriage, road-only eligibility, unchanged total trip time,
  three horses, stable and keeper requirements.
- [x] ✅ D-551–D-552 settle additional clear roads, the open bridge, legacy
  active trips, route locking and keeper hours. D-557 settles the courtyard
  room graph; D-556 settles stall length and stable detail; D-560 settles
  diagonal carriage-road connectivity.
- [ ] 🟡 Road-only routing, bridge visits, carriage timing and saved legacy-trip
  behavior are integrated and focused GameCore tests pass, including the
  eight-direction road rule (D-560).
- [ ] 🟡 The v27 snapshot and mock expose stable, horse, keeper and carriage
  state; App map and courtyard consumers are wired. The App suite, Persistence
  suite and release build pass; the full GameCore suite remains red with 32
  issues not yet attributed.
- [ ] 🟡 The gold carriage, two harnessed horses and seated guard are shown on
  the map and in the courtyard when home; selection/follow code is connected.
  Running-window checks for movement, pause, speed and duplicate-free parking
  remain.
- [ ] 🟡 The stable connects through the courtyard in popup and walk views.
  Snapshot-driven horses/keeper, longer stalls, lamps, floor hay and tack
  details have focused scene tests; verify visually.
- [ ] 🟡 Cover market trips, road reachability and timing, bridge transitions,
  legacy and new saves, keeper schedule and all castle navigation. Focused
  Queen visit, road-routing, market, legacy-trip and room-graph tests pass;
  remaining coverage and visual checks are open.
- [ ] ⬜ Build the integrated app and visually verify carriage, parking,
  stable and both languages without touching existing saves.

### Immigration (D-546)

- [x] ✅ Record household composition, starting resources, intervals, default
  setting and adult siblings' exception (D-546/D-548/D-562–D-565).
- [ ] 🟡 Extend the road deterministically to a nearest valid home site without
  crossing water, buildings or roads; focused tests cover safe failure and a
  next-midnight retry, not a successful side-road route (D-562/D-566).
- [x] ✅ Save per-game enabled state as the next due day; re-enabling draws a
  fresh interval, successful arrivals reschedule, and legacy saves remain off.
  Focused tests cover deterministic scheduling and midnight arrival order.
- [x] ✅ Add a localized settings switch through the controller and persist the
  active game's setting; the release app build succeeds. Other games keep
  separate world schedules.
- [x] ✅ Create the family and minimum-capacity home atomically. Queen stock and
  unsold market offers fund home materials; available workplaces are created
  immediately and paid by the household; farming uses a grain farm. Focused
  tests cover household costs, market transactions, replay and failure paths.
- [x] ✅ Preserve immigrant sibling links through save/reload and reject moves
  into the same non-family home while both siblings are adults.
- [ ] 🟡 Focused tests cover disabled/enabled schedules, intervals, family
  arrival, reload, game-specific schedules, siblings and deterministic replay.
  Death, save-failure and running-window acceptance remain.
- [ ] 🟡 Update the v33 contract, mock, feasibility and QA; focused tests and
  the release build pass. Visual and full-suite verification remain open.
- [ ] 🟡 Assign and save an alternate bundled language at arrival; apply it to
  original residents' phone and in-person replies for 180 days, excluding
  later-born/adopted residents, and show the matching house flag. SwiftPM App
  build passes; running-window verification remains.

### Telephone booths (D-547)

- [x] ✅ Record the adult-only booth and existing-conversation lifecycle
  (D-547/D-549).
- [ ] 🟡 Added deterministic sidewalk-position selection, size-scaled target
  count, living-adult filtering and initial booth models with walk collision.
  A per-game layout cache now keeps valid existing positions and replaces only
  blocked sites; focused tests cover that behavior. Sparse layouts may have
  fewer candidates; integrated visual verification remains.
- [ ] 🟡 Select a nearby booth in walk mode, list only living adults, and
  validate the selected adult, booth and current game before connecting.
  Selection is connected and has focused checks; live interaction remains.
- [ ] 🟡 Reuse the existing conversation lifecycle and cancellation/error
  handling. Phone conversations now expose the visitor inventory and submit
  selected gifts through the same engine path as in-person conversations; live
  close and pause paths remain to be checked.
- [ ] 🟡 A successfully connected living adult now holds and moves a mobile
  phone on their existing outdoor or garden map figure during the call; no
  child or unlocated resident is fabricated. Indoor calls use a separate
  portrait with a focused adult-only phone-pose check. Running-window
  appearance and call-lifecycle verification remain.
- [ ] ⬜ Verify placement, adult filtering, interrupted calls, game switching,
  death, pause/resume and both languages in the integrated app.

**Specs:** D-546–D-566 are recorded in the population spec and designer log;
D-550 is recorded in the castle and travel specs. The remaining immigration
acceptance gaps are listed above; carriage-route and keeper details remain
open.

- ⚠️ D-522 pregnancy implementation is incomplete: partial model and draft v25
  fields do not yet implement pregnancy, reserved housing, birth or work
  restrictions. The UI handles `BirthBlocker.allWomenPregnant`, but this
  does not implement pregnancy. The engine and mock now emit v24, leaving
  the incomplete v25 pregnancy fields unknown; complete v25-shaped snapshots
  still decode, while incomplete ones remain invalid. Focused contract
  round-trip checks pass. Complete and test the engine, contract, mock and UI
  together before shipping pregnancy; do not put existing saves at risk.
- 🟡 The historical GameCore run included 100-day soaks, but those results do
  not validate food survival or balance because farm functionality was
  incomplete. A later headless run reached day 101 for seeds 1, 12, 42 and
  1337 with the tested invariants intact, but included starvation deaths and
  concurrent changes; this is not food-survival or risk calibration acceptance.
- ⚠️ A full GameCore regression run during this iteration reported 34 issues
  across 515 tests, including workplace capacity, taxes/wages, starter state,
  tool priorities, risk snapshots and risk-soak bounds. Concurrent changes were
  present during the run, so repeat it after integration and investigate the
  failures individually; do not treat the suite or balance as passing.
- ⬜ Verify cat and coop actions through the running app and save/reload.
- 🟡 Queen work-choice fixtures now isolate the intended pre-market scoring;
  their prior failure was triggered by D-502's starter market enabling an adult
  farming learner and a teacher assignment. Focused counterfactual tests cover
  both cases; two strict-queen tool-choice fixtures were likewise corrected to
  isolate their pre-market scenarios. Separately check whether assigning a
  teacher or seller before ordinary scored work choices conforms to D-387/D-394;
  fixture corrections do not establish that the default-game priority is correct.

## Front-end Bugs and progress

### Review boundary

Status: ✅ implemented, but real-window verification is still needed; 🟡 partly
addressed or not yet verified against the full request; ⬜ open. These markers
do not imply that the visual result has been accepted.

The front end is being revised further. Real-window verification is still
needed. Older bundles do not include all current changes.
Do as many items as possible in one go in parallel. After a full iteration of multiple bugs the human will verify the output. Don't waste the humans time with a lot of small changes, but do as many as possible in one go. The human will verify the output and then you can continue with the next batch of changes.

### Voorselectie voor de jonge front-end developer

**8 voorgestelde vragen**, één voor één; antwoorden worden hieronder bijgehouden.
Dit zijn kleine visuele programmeeropdrachten, geen vragen die alleen met
“ja” of “nee” beantwoord hoeven te worden. Laat haar eerst het huidige
resultaat bekijken: als het al goed is, hoeft er niets te worden veranderd.
Een volwassene helpt waar gewenst met de code, het starten van de app en het
controleren van de wijziging. Alleen de vormgeving aanpassen; geen spelregels,
opgeslagen spellen, echte aantallen of locaties verzinnen. Daarna in de app
bekijken en de bestaande punten hieronder pas na goedkeuring bijwerken.

**Niet aan haar toewijzen als zelfstandige opdracht:** kippen die overlappen,
groepsleiders en broeden; handmatige poppetjesbesturing; echte locaties en
acties van bewoners; tuinen die niet passen; weg- en waterbotsingen; economie,
boerderijbouw, honger, opslag, migraties en de dataovereenkomst. Deze vergen
simulatie- of technische veranderingen of nog een besluit. Visuele inspectie
en acceptatie blijven aparte stappen; de acht vragen zijn een voorselectie,
geen acht gegarandeerde fouten.

### Integratie en verificatie

Eerdere inspectiebundels en aparte opslagmappen zijn historisch; toekomstige
demo's gebruiken de geïntegreerde app en normale opslag. Wijzigingen moeten
nog in het spel worden bekeken zonder bestaande spellen te overschrijven.

- ⬜ Verify current UI changes in a running window and check save/reload through
  the app; do not overwrite existing app bundles or saves.

### Centralized localization

- 🟡 Centralize UI language lookup in SwiftPM resources and discover `.lproj`
  folders automatically. Dutch, English, German, Spanish, Italian, French and
  Japanese now each contain the full 597-key catalog; key sets and format
  placeholders match, and the App package builds. Running-window checks for all
  language choices remain.

General overview:
- 🟡 Functional checks of editing, actions, navigation and save/reload remain
  distinct from the completed tab and top-bar mismatch review.

The map:
- 🟡 The coop roof is restored, including for appearances without a roof
  colour. Both slopes have snow when snow cover is present; visual inspection
  remains.
- 🟡 Winter trees and plants have more detail without changing gatherable
  positions; visual inspection remains.
- 🟡 Cat coats now use stable non-grey colours and mice are grey. Existing cats
  may look different after this palette change; check variety and save/reload.
- 🟡 the puppets look like crap, make them more realistic arms, legs, a face with a smile, hair that is not a block. I want to see them interacting with the environment, so they need arms. (Map figures have arms, legs, faces and hair; environmental interaction remains open.)
- 🟡 Map presentation: bird offsets now remain in world space while birds
  turn, and v21 identifies real groups; coop windows show birds actually inside; decorative fish swim/jump
  and pause with the game; gardens and playgrounds avoid resource cells.
  Running-window verification remains.
- 🟡 Plants or rocks on roads: raised decorative stones were removed and
  shrubs moved inside house cells. New and replenished gatherables avoid roads
  and occupied cells; existing saved objects are not moved. The user reported
  the broader issue persists, so check the current app and existing saves.
- 🟡 New games have longer connected roads, dark surfaces and tiled sidewalks.
  Existing saved layouts remain unchanged (D-545). Decorative parks and initial
  sitting interactions exist. Some parks now have small ponds and decorative
  ducks that pause with the scene and stop on frozen water. These pond surfaces
  still sit above the terrain rather than recessed, so the water-height request
  remains open. Road, park, duck and seating appearance and interaction need
  integrated-app verification.
- 🟡 Walk around: the visitor replaces D-517's player-controlled resident
  (D-524). Movement, market access and some interactions are connected;
  interiors, instructions and verification remain incomplete. See Walk mode.
- 🟡 D-515: a household chooses indoor or garden dinner randomly in suitable
  weather. The v22 snapshot identifies residents who received a meal and are
  actually home; the house view and available map gardens place them at the
  selected table. Verify both locations and weather changes in the running app.
  If there is no free garden cell, the garden meal remains visible in the house
  popup but not on the map.
popups:
- 🟡 Completed-building and collapse events now record the historical building
  type; completed buildings have a go-to button while they still exist. Older
  events without a recorded type show the current type if available, otherwise
  unknown. Verify the event log and navigation in the running app.

Main building:
- 🟡 Closed drawbridge opening levers are connected on the bank and in the
  throne room; their placement and interaction need a running-window check.
  Manual closing remains blocked: bridge occupancy is not identified,
  including for older saves. Resolve occupancy and unknown-state handling
  before implementing it.
- 🟡 The castle popup no longer has separate inside/outside or top reset
  controls. Its camera instructions and reset appear at the bottom right of
  the scene, like house, school, market and workplace interiors; check them
  and room navigation in the running app.
- 🟡 Balcony: the user wants the downstairs stairs at the side of the balcony
  and the village view looks displaced instead of forming one whole with the
  balcony. Facade, towers, railings, windows, banners and a simplified
  snapshot-based vista exist; moving villagers remain open.
- 🟡 Kitchen: added cooking pots and hanging utensils alongside the existing
  furnishings. The three illustrative cooks move their arms with utensils based
  on game time; check whether the kitchen is furnished enough in the app.
- 🟡 Illustrative guards now carry swords and are distributed between the
  queen's room and other posts; servants walk in illustrative room placements.
  The existing staff counts remain unchanged. Inspect activity, pause and
  speed; these figures do not perform simulation tasks.
- 🟡 The user finds the figures insufficiently detailed. Castle and workplace
  figures gained hair, faces, hands or footwear where missing; review these and
  the other figure styles in the running app.
- 🟡 Staff room: twelve illustrative bedrooms now have walls and doors around
  a central hallway; inspect the layout in the running app.
- 🟡 Throne room: added a decorative audience, plants, banners and a carpet.
  The audience is explicitly labelled as decorative, not simulated villagers;
  check whether the result is sufficiently glamorous in the app. The queen
  sits and the audience appears only when the snapshot says she is sitting on
  the throne; the live engine does not yet report that activity. Inspect both
  states in the running app.
- 🟡 Additional kitchen, bedroom, staff-room and throne-room furnishings and
  figure details were added. Compare all rooms with the mock in the window.

Houses:
- 🟡 Show each household's current childbearing considerations beneath its
  details, including available space, food, queen constraints and conditional
  chance. This is a projection, not the last decision; check both languages
  and changing conditions in the running app.
- ⚠️ D-522: show pregnancy beside the mother's name. The one-day timing and
  reservation interactions are decided, but implementation is incomplete:
  births are still immediate and no complete reservation or pregnancy work
  restriction exists. Do not display an invented pregnancy in the meantime.
- 🟡 the bedrooms need to be decorated in the style of the person sleeping there. There also need to be labels for whos room it is. (Name labels no longer start with “Example”; actual room and bed assignments are not in the snapshot, so a separate note explains the illustrative layout.)
- 🟡 Child rooms use the snapshot's skill-based age: below 5 shows a crib and baby toys; from 5 shows a bed, desk and older-child toys. Colours and posters follow the child's sex. Room assignments remain illustrative; check both ages and sexes in the running app.
- 🟡 the behaviour of persons inside the house is well documented with a lot of examples, as shown in the mock. USE IT (Occupants and sleep poses use snapshot activity; room placement is explicitly illustrative. Other documented interactions and visual verification remain.)
- 🟡 Home activity: the user reports residents remain in the dining room.
  At the user's request, idle residents actually at home are shown in
  illustrative beds from 19:00 until 07:00; other home activities and visual
  verification remain open. No simulation sleep rule is introduced.

School:
- 🟡 The duplicate classroom-name bar above the school scene was removed.
  Mockup-style cards show people actually inside or on the playground and
  their snapshot activities; choosing a person selects their illustrative
  floor and marks their figure. Cards are stacked full-width like the HTML
  mockup. Playing children hop and wave. Check teaching, studying, playground
  animation, pause and empty states in the running app. The prior
  Wobbleton mock incorrectly placed its teacher and pupil at home even though
  they were listed at school; it now places them at school during lessons.
- 🟡 The walk-around school bell now plays a bundled two-second synthesized
  chime from both the exterior and school interior, and at school start (07:00)
  and end (14:15) from the game clock, outside walk mode. Cancellation stops
  interactive playback; focused schedule tests cover boundary and day changes.
  Verify audibility and cancellation in the running app.
- 🟡 Worker navigation now applies the follow target when the map is first
  created, including when navigating from another tab. Check workers at home,
  at school, in a workplace and travelling in the running app.
- 🟡 Gatherers can return very early: D-427 specifies zero minutes per
  gathered object, and the engine sends them home after two objects. Confirm
  whether this is the reported behaviour in the player's game before changing
  that decision.

chicken coop:
- ⬜ Investigate the report that eggs accumulate in all coops except the
  first (21 in the second and at least 7 in others), with no observed
  collection or brooding. Reproduce in Pannenkoekstad using a copy of the
  save; check each coop's birds, capacity, egg ownership, visit scheduling,
  routes and actual collection and incubation events before changing rules.
  Focused fixtures show collection and brooding can occur in an extra coop;
  they do not reproduce or explain the reported game. A safe copy of
  Pannenkoekstad on day 68 shows 1, 14, 5, 5 and 0 eggs in its five coops,
  and collection events in every coop (78, 43, 43, 63 and 67 respectively).
  The four extra coops each contain 15 animals, so the former D-395 rule prevented new brooding;
  they have no recorded brooding events. They filled on day 54 before the
  next daily brooding check. The second coop peaked at 23 eggs on day 61;
  its 14 eggs on day 68 equal 57 laid minus 43 collected. Collection attempts
  and their skipped reasons cannot be reconstructed from event history, and
  the save was not continued. D-521 permits natural brooding and hatching
  above 15; focused engine tests cover full and overfull coops, manual
  additions and synthetic save/reload. Verify in the running game; collection
  remains subject to existing visit rules, so egg accumulation is still possible.
- 🟡 Chicken groups visually follow the snapshot leader using a temporary
  movement trail with separation. Check moving groups, turns, density and
  flickering in the running app; a trail is available only after movement,
  and separation in dense groups is not guaranteed. Laying-hen priority
  depends on the still-unimplemented D-509 visit.
- 🟡 Chickens actually inside can peck at an illustrative feed trough, dip
  and lift their heads at the water trough, or make small hops with wing flaps;
  inspect movement, pause and speed in the app. Focused scene tests cover
  indoor presence, broody families and the two trough poses.
  Successful jumps onto objects remain open. Show them
  eating inside before sleep and eating and drinking together after waking,
  before going outside, for half an in-game hour each. Feeding and drinking are
  presentation-only (D-510); the intervals and transitions remain open.
- 🟡 The user confirms an egg is visible in a nest box; no collector was seen.
  Recessed coop food and water troughs are ready for inspection. Egg
  collection may change live stock while inspecting movement.
- 🟡 Broody hens and their chicks now stay inside throughout incubation,
  including after loading an older save. Nest rendering still needs a running
  window check. D-509 laying visits, daytime group following and visible egg
  collection remain unimplemented.
- 🟡 Popup egg counts and animal list now omit irrelevant worker fields and
  show each identifiable bird's inside/outside location; inspect the popup and
  its day/night scenes before acceptance. Building and egg tables are stacked
  on the left, with animal names on the right.
- 🟡 where are the chickens during the day? they are supposed to roam around in groups. there are enough requirements for it defined (The map uses the engine's foraging animal positions; visibility and grouping need real-window verification.)

Farms:
- 🟡 Animal-farm pasture fencing now surrounds the field and the shed stalls
  have closed fronts. Illustrative livestock are kept inside the map fence;
  check all animal types, day/night, and barn navigation in the running app.
- 🟡 Farm popup animals and the farmer figure have more distinctive detail;
  actual workers use snapshot presence and illustrative animals are labelled.
  Visual inspection remains.
- ⬜ Investigate delayed first farm (after day 30) and first child-enabling
  house upgrade at maximum household risk (day 53); reproduce, identify
  prerequisites and report any balance decision needed. The current seed-42
  default-settings regression builds a farm within 30 days; this does not
  establish what happened in the reported game or at maximum risk. In a safe
  day-8 copy of Pickle Vale, the queen has 13 wood, 20 iron and no stone;
  a level-1 farm costs 10 wood, 5 iron and 5 stone at the residents' building
  skill. The missing queen-owned stone blocks payment at that moment, but does
  not explain earlier construction choices.
- ⬜ Investigate report that parents do not have another child after their
  first leaves. Birth eligibility checks current residents, food, available
  space, queen strictness and a daily random roll, not previous children;
  inspect the affected game's actual household before attributing the cause.
  A focused seeded fixture confirms a second birth is possible after the first
  child moves to another house; it does not explain an individual save. In the
  day-8 Pickle Vale copy, both houses are full and no births are recorded, so
  it does not reproduce the reported child moving out.
- ⬜ Investigate report: two households at maximum household risk behave
  differently, with the low-budget home upgrading while the home with
  thousands of coins does not. Compare materials, residents, builder
  eligibility, project contention and the risk settings in the actual game;
  in the day-68 copy the level-2 house has 8,696 coins but no iron, while
  its level-3 upgrade needs 15 iron. This explains the current blocker, not
  necessarily earlier choices. Neither resident has iron-gathering skill;
  another resident does, but the available history does not establish why he
  did not gather it on earlier days. The day-68 market offered no iron, and
  the last recorded iron transaction was on day 50.
- ⬜ Investigate Pannenkoekstad's third house: its locally born adult gathers
  wood but reportedly neither sells it despite apparent market space nor
  gathers food, leaving no money for food. Inspect her skills and work choices,
  actual household stock, food supply, market availability and reachable
  routes in a copy of the saved game. On day 68 Ada sold 16 wood, bought
  nine food and had 605 coins and 20 food at 18:06; this does not explain
  the earlier report.

Walk mode:
  D-524: the player controls a separate visitor whose details are changed in
  settings; this replaces D-517's choice of an existing villager. Other
  D-517 interactions must be reconciled with the decisions below before use.
  D-525/D-534: conversations use a local AI model when feasible and fall
  back to local example phrases otherwise; no runtime network.
  D-526: visitor settings include name, appearance and sex.
  D-527/D-528: if a requested task is impossible, the resident finds an
  alternative and the player is told why and what the alternative is.
  D-529: select that alternative using the existing autonomous task choice.
  D-530/D-531: an impossible order still interrupts the current activity;
  orders take effect when the conversation closes and game time resumes.
  D-532: conversations resume time when closed, even if it was paused before.
  D-533: conversations end after five exchanges or earlier via Bye.
  D-535: a clickable lever on each side opens the closed castle drawbridge.
  D-536: drag left or right with the mouse button held to look around in walk mode.
  🟡 In progress: an outdoor first-person camera, visitor settings, controls
  and a resident conversation screen with example phrases are connected.
  Collision, movement and the conversation clock still need window checks.
  An initial first-person castle interior and room navigation are being
  integrated; entry checks the open bridge and proximity, but physical bridge
  crossing and running-window checks remain open. Closed-bridge levers and
  mouse-drag looking in both directions are connected outdoors and in first-person
  interiors; their visual and interaction checks remain open. A first-person market scene
  now connects reachable stalls to purchases and has a walk-only hedge and exit
  gate. The gap was widened to clear the gate and its upper board made easier
  to click at eye height; both still need window verification. The backpack and gifts are
  connected. Outdoor animal and playground animations are connected with a
  temporary clock pause. These integrations still need running-window checks.
  House, school, workplace, farm and coop scenes are now connected in first
  person, including house/school floors and the animal-farm barn; they still
  need window checks and complete entrance/room navigation. Playground
  interaction hands and sleeves now use the visitor's chosen skin and clothing
  colours. The schoolyard and house garden now connect their swing and slide,
  and the schoolyard seesaw, to the paused interaction animation; their
  reachability and visibility in the running app remain to be checked. Walk-only
  house partitions, tiled kitchen and bathroom, room-door labels and door closing
  are implemented but need running-window checks; the schoolyard return door has
  a tentative positioning fix and a central hit-test check, but has not been
  clicked through. The animal pasture has an exit gate and the seesaw support
  is selectable; live interaction checks remain. Indoor resident hit testing
  now resolves the foremost visible figure against the current snapshot and
  checks reach, with focused house, school, workplace and occlusion tests.
  Conversation start rechecks its source and current game before and after
  pausing; live interaction remains to be verified. Go-home and currently
  eligible gathering instructions are now wired to the engine and save path;
  other work types, interruptions, autonomous alternatives and late deferral
  remain incomplete.
  Walk settings are grouped under Player/Speler. Settings allow selecting a local model
  and runtime for conversation text, with example fallback; real model and
  window checks remain open. The commerce engine purchases actual market stock
  into a saved visitor inventory and gives items to
  residents at home or in transit. Gift delivery, moves, death and reload have
  focused engine coverage. Focused App integration checks now cover purchases,
  sold-out and stale offers, gifts deposited at home, saved inventory, legacy
  inventory initialization, context changes and game switching; window and
  save-failure checks remain open. Timed resource
  gathering is connected to the engine and backpack, with saved remaining-time
  progress, pause behavior, cancellation and contested-object handling. A saved
  action waits until its actual reachable object is selected again, or can be
  cancelled while waiting; missing targets are cancelled. A failed progress
  update stops the interaction before completion. Normal saves sample the
  live real-time timer, including quit and game switching; scene teardown can
  save progress while game selection suspends simulation time. Focused App tests
  cover the resume boundary, timer, quit/switch saves, paused selection and
  failed updates; live interaction, actual storage failures and crash recovery
  need checks. Engine-side crafting batches,
  level snapshots and a workbench panel are integrated. The panel opens from a
  reachable selected workbench and gives missing-material guidance; active work
  retains its stop control. First-person work hands and tool appear near the
  bench, follow pause/resume and are removed when work ends or the scene changes.
  The controller synchronizes simulation time before stopping, suspending or
  resuming visitor work, including automatic settlement at input exhaustion.
  Focused App checks cover clock boundaries, pause, saved-action reload and
  settlement persistence as well as targeting and presentation; live
  interaction, visual animation and broader persistence checks remain.
  The school bell now has a bundled two-second chime for clicks and automatic
  school start/end, plus two-second ring/reaction timing, a fresh actual-teacher
  presence boundary, generation/context guards, transform cleanup and
  continuity across scene refreshes covered by focused App tests; running-window
  audio and acceptance remain open. Swimming and
  recessed water remain unimplemented. Third-person view and jumping are
  available but still need camera, terrain, collision and running-window
  verification. Indoor jump animation is connected to the building, castle and
  market scenes; the app builds, but the animation still needs window
  verification. Exits, indoor person selection, playground use
  and the requested building materials need fixes or verification. Shared
  workplace and coop interiors, including the added walk-mode walls, and the
  four exterior facades now use wood, brick or iron-plate detailing as
  appropriate while retaining wall colours and window openings. Automated
  facade checks cover each requested building type; visual verification remains.
  Saved visitor gathering/crafting actions, timed gathering, engine-side craft
  batches, a localized workbench panel and partial resident instructions are
  integrated in progress; focused engine tests, app build, running-window
  checks and the remaining Walk features are still open. This is not yet a
  complete walk mode.

### Walk-around feature: detailed delivery checklist

Status: ⬜ not started or not established; 🟡 partly built, being built, or
built but still needing integration/verification; ✅ finished and verified;
⚠️ blocked by a specific unresolved decision or dependency. This is a
snapshot of progress, not an acceptance claim. Lines are in dependency order:
tasks within a phase can run in parallel where they do not depend on one
another.

#### 1. Requirements and foundations

- [x] ✅ Establish that the player is a separate visitor, not a resident (D-524).
- [x] ✅ Record visitor customization, conversation timing, instruction timing,
  fallback behavior and the offline model decision (D-525–D-534).
- [x] ✅ Reconcile the remaining applicable D-517 rules with the separate
  visitor, including movement, bridge access and pause behavior (D-567–D-580).
- [x] ✅ Trace each requested interaction to engine state and scene objects;
  distinguish actual resident locations from illustrative rooms in
  `roles/specs/walk-around.md`.
- [ ] 🟡 Define typed interfaces for visitor input, interactions, engine
  actions, errors and clock control, without giving the model control of rules;
  go-home execution now returns a typed plan and typed failure for interrupted
  unfinished crafting.
- [x] ✅ Resolve the remaining walk-mode rule conflicts and record the decisions
  before implementation (D-567–D-580).
- [ ] 🟡 Keep the feature offline, compatible with macOS 14 and buildable with
  Command Line Tools, without overwriting existing games or app bundles.

#### 2. Visitor identity and settings

- [x] ✅ Store a separate visitor name and validate nonempty names of at most
  20 user-perceived characters; per-game storage and grapheme limits have
  focused App regression coverage.
- [x] ✅ Provide visitor sex, skin, hair and clothing choices in settings using
  the existing profile options and bindings.
- [ ] 🟡 Show the chosen appearance wherever the visitor's body or reflection
  is visible, including interaction animations. Settings now include an
  appearance preview; playground hands and sleeves use the selected skin and
  clothing colours. Live-window verification remains.
- [ ] 🟡 Restore settings after app restart and apply the existing new-game
  reset rule; check switching games does not leak inappropriate state.
  Per-game profiles now load and save through SQLite, import existing per-game
  UserDefaults values without deleting them, reset for new games and survive
  game switching; focused App tests pass. Live restart/recovery checks remain.
- [ ] ⬜ Check labels, validation and layout in Dutch and English.

#### 3. Outdoor first-person movement and map controls

- [x] ✅ Add Walk around beside Street view and Back to the map while walking.
- [ ] 🟡 Start the separate visitor at a safe position near the map centre.
- [x] ✅ Set a first-person perspective and preserve the original map camera
  when leaving walk mode.
- [ ] 🟡 Move forward and backward and turn with arrow keys or WASD, including
  held-key behavior and keyboard focus after closing an overlay. Held movement
  now advances at the resident pace; keyboard focus after overlay dismissal
  and window verification remain.
- [ ] 🟡 Drag left or right with the mouse button held to look around in outdoor
  and indoor walk scenes; preserve clicks and block input behind overlays
  (D-536). Outdoor dragging was confirmed; indoor and overlay checks remain.
- [x] ✅ Provide compact, aligned on-screen movement and turn buttons above
  the zoom control, with Dutch/English accessibility labels; focused layout and
  command-dispatch coverage passes. Running-window spacing remains to verify.
- [x] ✅ Hide the normal Street view, map rotation and reset controls in walk
  mode; restore them when returning to the map.
- [x] ✅ Force 1× speed during walk mode and prevent choosing higher speeds.
- [ ] 🟡 Match visitor walking speed to the decided movement behavior, including
  held-key and on-screen controls, now paced with the D-392 walking rate across
  outdoor and supported interiors; paused movement still needs a live-window
  check.
- [ ] 🟡 Prevent walking through buildings and scenery; check actual visible
  geometry, narrow passages and collisions after the scene refreshes.
- [ ] 🟡 Prevent walking through water without trapping the visitor on dry land.
- [ ] 🟡 Allow physical crossing of the castle drawbridge only when fully open;
  handle closing or opening while the visitor approaches or crosses.
  Collision now permits only the lowered bridge path and lets an occupant
  retreat if it closes; focused App checks pass, but running-window acceptance
  remains.
- [ ] 🟡 Provide a clickable opening lever on both sides of the closed
  drawbridge (D-535). Both sides are connected to the saved engine state;
  focused App checks pass. Confirm both rendered levers in a window.
- [ ] ⬜ Check entry, return to map, tab changes, game switching and game over
  cannot leave the wrong camera, speed, focus or interaction state behind.

#### 4. Building interiors and navigation

- [ ] 🟡 Detect the actual clicked building and require an appropriate reachable
  entrance rather than entering through a distant wall or another object.
  Castle entry now requires reaching the castle side of the open bridge;
  portals require proximity and use the rendered visitor position. Focused
  App checks pass; running-window acceptance remains.
- [ ] 🟡 Enter the castle only when its bridge is fully open; complete physical
  crossing instead of the current bank-side shortcut. The bridge route and
  castle-side approach are now collision-gated; live traversal remains to be
  checked.
- [ ] 🟡 Display castle rooms in first person with walls and furniture; keep
  collision and camera position stable during snapshot updates. Interior scene
  fingerprints now avoid rebuilds for clock, pause and route-progress changes;
  App regression tests pass, but running-window flicker checks remain.
- [ ] 🟡 Navigate the castle's actual room links via visible doors and stairs;
  do not click through walls or select an obscured door.
- [ ] 🟡 Enter houses and navigate their available floors, doors and rooms;
  first-person floors and garden are connected. Ground-floor doors now align
  with openings in the cutaway wall; the app builds, but window verification
  remains.
- [ ] 🟡 Enter school and navigate classrooms, floors and exits; first-person
  floors and the schoolyard are connected. Ground-floor doors now align with
  openings in the cutaway wall; the app builds, but the user reported flicker
  and nonworking stairs and doors, so camera, door placement and navigation
  still need a running-window check.
- [ ] 🟡 Enter gathering offices and navigate their available rooms and exits;
  connected to the existing interior scenes. The exit now aligns with the wall
  opening; the app builds, but window checks remain.
- [ ] 🟡 Enter workshops and navigate their available rooms and exits;
  connected to the existing interior scenes. The exit now aligns with the wall
  opening; the app builds, but window checks remain.
- [ ] 🟡 Enter plant and animal farms and navigate their available areas;
  pasture and barn transitions are connected. The barn exit now aligns with
  the wall opening; the app builds, but window checks remain.
- [ ] 🟡 Enter chicken coops and navigate their available areas and exits;
  the user entered a coop but reported flicker. Subsequent camera changes
  need a running-window check.
- [ ] 🟡 Enter markets and reach their actual stands; the first-person market
  and reachable stand selection are connected. The exit is now on an adjacent
  side with an open, clickable gate; the user reported flicker, so gate access,
  camera changes and stand access need a running-window check. The app builds.
- [ ] 🟡 Return to the parked outdoor visitor position; floor and barn
  transitions select a free interior position. Check entrances, collisions and
  scene changes in the running app.
- [ ] 🟡 Show and select only residents actually present in a building; where
  exact rooms are unavailable, clearly distinguish illustrative placement.
- [ ] ⬜ Make indoor movement, keyboard focus, doors, stairs and occupant
  selection work consistently at different window sizes and camera angles.

#### 5. Conversations and local dialogue

- [ ] 🟡 Select an actual visible resident outdoors and a resident actually
  present indoors, without selecting someone behind another object.
- [ ] 🟡 Pause the simulation as the conversation opens, including when a
  resident disappears, the game ends or the user changes games.
- [ ] 🟡 Display the visitor and resident names and the conversation in the
  selected language.
- [ ] 🟡 Supply varied offline example exchanges when no usable model is present.
- [ ] 🟡 Stop after five exchanges or Bye; close the conversation and resume
  time even if it was paused before opening (D-532/D-533).
- [ ] 🟡 Make selected resident work instructions reliably take effect. The
  engine can now replace supported unstarted work without discarding completed
  output. Other interruptions and the required autonomous fallback remain open.
- [ ] 🟡 Cancel pending text generation on dismissal; a late response must not
  reopen the conversation or change game state.
- [ ] 🟡 Allow deliberate configuration of a locally installed compatible
  runtime and model; do not download either during gameplay.
- [ ] 🟡 Connect local model output to conversation text only, not game actions.
- [ ] 🟡 Bound runtime, memory use and generated output; stop on error, timeout
  or memory pressure and fall back to examples with a useful diagnostic.
- [ ] ⬜ Verify actual Dutch and English output, responsiveness and fallback;
  do not claim the model fits the 4 GB laptop without measuring it there.
- [ ] ⬜ Verify all conversation close paths, pause/resume and simultaneous
  settings, game-switch and game-over events in the running app.

#### 6. Resident instructions and their consequences

- [ ] 🟡 Model an instruction separately from dialogue and defer applying it
  until the conversation closes and time resumes.
- [ ] 🟡 Implement sending a resident home for all applicable states; the
  existing engine method covers only a restricted daytime subset.
- [ ] 🟡 Offer all available work types only where a matching workplace has
  a free worker slot, show the resident's skill level, and treat unstarted
  daily assignments as non-occupying; other residents choose remaining tasks
  when a divine order takes a slot (D-586/D-587). Existing options still cover
  only gathering and crafting; they apply skill, material, time and route
  checks that D-586 removes.
- [ ] 🟡 Interrupt an existing journey safely, including a resident partway
  along an edge and delayed movement; the limited go-home engine action covers
  some cases, but general work instructions are still missing.
- [ ] ⬜ Interrupt each relevant activity safely: gathering, farming, hunting,
  crafting, selling, construction, teaching, study and errands.
- [ ] ⬜ Release market reservations and handle carried goods, ingredients,
  tools, construction and other in-progress commitments without duplication.
- [ ] ⬜ Preserve income and output already earned before interruption, then
  apply existing settlement rules to unfinished work (D-569); interrupted
  resident crafting returns all reserved input and nails without partial output
  (D-579), implemented and covered by focused engine tests; settlement for
  other interrupted activities remains open.
- [ ] ⬜ Keep sold goods, purchases and proceeds in transit until arrival home;
  handle moving house, death, save and reload consistently.
- [ ] 🟡 Allow an instruction to cause a late dinner without treating the
  resident as absent without excuse; the limited go-home engine action supports
  delayed arrival and has focused coverage, but other instructions remain.
- [ ] 🟡 Apply a divine work order immediately, travel to its available
  workplace, continue through the correct 18:00 cutoff, finish a unit already
  started (or start and finish one if travel arrives after cutoff), and return
  home to sleep when required material runs out; prorate daily output to actual
  work minutes (D-586–D-588). The current
  partial gathering/craft APIs do not implement this order lifecycle or all
  work types.
- [ ] ⬜ Tell the player when material shortage prevents the order and confirm
  that the resident returns home to sleep; autonomous choice resumes after
  breakfast (D-586).
- [ ] 🟡 Connect go-home and work-order controls to the conversation, with
  engine results, snapshot publication, persistence and truthful feedback.
  Current gathering/craft controls still defer late instructions and reject
  unsupported work types, contrary to D-586.
- [ ] ⬜ For interrupted resident crafting, return all reserved raw input and
  nails without partial output (D-579); resident craft units take 60 in-game
  work minutes (D-584). Divine orders no longer defer for an impossible
  same-day completion; material shortage sends the resident home (D-586).
  Existing craft refunds remain, but the order execution path is incomplete.
- [ ] ⬜ Verify instructions around midnight, meals, game over, resident death,
  missing workplaces, unreachable destinations and persistence failures.

#### 7. Market, backpack and gifts

- [ ] 🟡 Keep a separate visitor inventory in saved game state; safely handle
  older games that predate the inventory.
- [ ] 🟡 Represent the actual goods offered by each real market stall, seller,
  quantity and price; do not create decorative goods to sell.
- [ ] 🟡 Purchase an available item using the visitor's unlimited funds, update
  stall stock and account for the actual seller's proceeds.
- [ ] 🟡 Protect a purchase against a changed or sold-out offer and prevent
  negative stock, overflow, duplicate items or lost money.
- [ ] 🟡 Connect clicking a reachable stand to its purchase interface; show
  unavailable and closed markets accurately. Connected; window checks remain.
- [ ] 🟡 Show the backpack at bottom right only while it contains items;
  connected, pending window verification.
- [ ] 🟡 Show localized item names and quantities and let the visitor select
  one item to give from a resident conversation; connected, pending end-to-end
  verification.
- [ ] 🟡 Transfer a selected item to the actual recipient; the engine supports
  residents at home and elsewhere, and the conversation UI is connected.
- [ ] 🟡 Preserve gifted items across arrival home, moves, death, saving and
  loading; focused engine tests cover these cases, while app integration and
  real-save checks remain open.
- [ ] 🟡 Save completed transactions and present persistence or action errors
  without silently pretending the purchase or gift succeeded; focused App
  integration checks cover saved purchases and gifts, stale offers, changed
  contexts, game switching and explicit legacy inventory initialization.
  Save-failure and running-window checks remain open.
- [ ] ⬜ Verify all item types, multiple markets, empty backpacks, repeat clicks,
  seller departure and save/reload.

#### 8. Animal and playground interactions

- [ ] 🟡 Select actual nearby cats, mice, chickens and wildlife without hitting
  an animal behind another object or inventing an animal; connected, pending
  window checks.
- [x] ✅ Pause the game and show a roughly two-second playful cat interaction.
- [x] ✅ Pause the game and show a roughly two-second chicken wing-flap or
  other playful interaction.
- [ ] 🟡 Pause the game and show mice and wildlife running away visually without
  silently changing simulation routes or positions.
- [ ] 🟡 Select each reachable playground object and show the visitor interacting
  with that specific object for roughly two seconds. Hands and sleeves reflect
  the visitor's selected skin and clothing colours. Schoolyard and house-garden
  swing/slide and the schoolyard seesaw are connected; window checks remain.
- [ ] 🟡 Restore the correct clock and input state after completion,
  cancellation, game switch or game over; prevent overlapping interactions.
  Connected with generation-aware restoration; window checks remain.
- [ ] ⬜ Check animation visibility, accessibility, speed and pause behavior
  in the running app.

#### 9. Integration, persistence and acceptance

- [x] ✅ Update the engine/UI contract through v32, mock data and feasibility
  notes. The schema version changed without adding snapshot fields; go-home
  execution now safely refunds unfinished craft input and nails, and older
  snapshots decode with the existing defaults.
- [ ] 🟡 Integrate visitor gathering, saved-action resume, workbench controls
  and partial go-home/gathering instructions; other resident orders, bell
  behavior and other interactions remain open. The App maps the new typed
  interruption error to localized failure feedback. Workbench selection uses
  the foremost reachable bench mesh; movement closes the inactive panel.
  First-person crafting presentation follows the current action and pause state
  with focused checks. Crafting stop/suspend/resume clock boundaries and
  automatic exhaustion settlement have focused App coverage; running-window
  verification remains open. Visitor profiles are integrated with per-game
  SQLite saves, including legacy UserDefaults import and recovery. Focused App
  tests (93), Persistence tests (24) and resident-instruction tests (15) pass.
- [ ] ⬜ Verify new games, existing games, quit/relaunch and game switching,
  including visitor settings, orders and every backpack item.
- [ ] 🟡 Run focused engine and persistence checks for all changed behaviors,
  deterministic replay and transaction failures; resident-instruction tests
  (15), App tests (93) and Persistence tests (24) pass. The full
  GameCore suite ran 552 tests with two known failures: farm
  construction and risk-soak bounds (three failing expectations total).
- [x] ✅ The SwiftPM release build completes; do not run the bundle script:
  it removes an existing app in `build/`; package safely after approval or an
  alternate output path is available.
- [ ] ⬜ Check every building type, camera control, dialogue, instruction,
  trade, gift and animation in the integrated app without overwriting saves.
- [ ] ⬜ Check Dutch and English, small and large windows, pause/speed changes,
  inaccessible targets and error messages.
- [ ] ⬜ Update the QA scenarios and mark individual checklist lines ✅ only
  after their actual behavior has been verified.
- [ ] ⬜ Mark the feature complete only when all requested interactions and
  the end-to-end checks above are complete; record any remaining blocker.
