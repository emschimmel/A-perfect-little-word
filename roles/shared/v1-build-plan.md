# v1 build plan

## Progress

Percentages count checklist items, including completed items retained below and
those previously removed; they measure task count, not effort. Partly
implemented or unverified items do not count as complete. Walk mode has 69
remaining items: 59 partly built or awaiting verification, and 10 not started.

The verified-completion percentage below counts only behavior checked in the
running app or otherwise accepted by its stated verification criteria. A
separate implementation percentage should count fully implemented items even
when interactive acceptance is pending. The current `🟡` status combines those
items with partial implementations, so the implementation percentage is not
yet measurable without auditing and splitting that status; do not treat all
yellow items as built.

| Area | Complete | Progress |
|---|---:|---:|
| Royal carriage and stable | 2/8 | 25% |
| Immigration | 5/9 | 56% |
| Telephone booths | 9/9 | 100% |
| Walk mode — requirements | 5/7 | 71% |
| Walk mode — visitor settings | 2/5 | 40% |
| Walk mode — outdoor movement | 8/14 | 57% |
| Walk mode — interiors | 1/14 | 7% |
| Walk mode — resident conversations | 4/12 | 33% |
| Walk mode — instructions | 0/14 | 0% |
| Walk mode — market and inventory | 0/11 | 0% |
| Walk mode — animal/playground interactions | 3/8 | 38% |
| Walk mode — integration and acceptance | 2/9 | 22% |
| **Walk mode total** | **25/94** | **27%** |
| **Overall** | **41/120** | **34%** |

Largest remaining work: finish supported resident work orders and safe
interruptions; make indoor navigation reliable (doors, stairs, collision and
flicker); then verify the integrated feature, save/reload and game-switch paths.
Same-day replanning under D-592 is connected for construction, market,
gathering, farming and crafting orders. D-593 requires a full ordinary task
and its travel before 18:00; partial-day autonomous output is not allowed.
School orders are connected; some interruptions and end-to-end checks remain open.

Status: ✅ complete and verified; 🟡 partly built or awaiting verification;
⬜ open; ⚠️ blocked. A build or focused test does not count as
running-window acceptance.

## Save safety

Preserve existing games and backups. Keep older-save compatibility when saved
state changes. Never overwrite saves. The requested app build output may be
replaced only after the new bundle has been staged and signed.

## Engine and contract tasks

### Royal carriage and stable

- [ ] 🟡 Road-only routing, bridge visits, carriage timing and saved legacy-trip
  behavior are integrated and focused GameCore tests pass, including the
  eight-direction road rule (D-560).
- [ ] 🟡 The v27 snapshot and mock expose stable, horse, keeper and carriage
  state; App map and courtyard consumers are wired. The App builds; carriage
  and castle behavior still need a running-window check.
- [ ] 🟡 The gold carriage, two harnessed horses and seated guard are shown on
  the map and in the courtyard when home; selection/follow code is connected.
  The carriage and its team are now 50% larger in both views; the courtyard
  placement was adjusted to keep the team inside. Check size and clearance.
  The user reported never seeing it drive. An isolated app run showed a return
  trip taking about 1.2 real seconds at 1×; a map fix now also displays the
  carriage during its first outbound segment. The outward fix still needs live
  verification. During that segment the courtyard popup can also show the
  carriage, so duplicate-free parking remains open; pause and speed need checks.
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

- [ ] 🟡 Extend the road deterministically to a nearest valid home site without
  crossing water, buildings or roads; focused tests cover safe failure and a
  next-midnight retry, not a successful side-road route (D-562/D-566).
- [ ] 🟡 Focused tests cover disabled/enabled schedules, intervals, family
  arrival, reload, game-specific schedules, siblings and deterministic replay.
  Death, save-failure and running-window acceptance remain.
- [ ] 🟡 Update the v33 contract, mock, feasibility and QA; focused tests and
  the release build pass. Visual and full-suite verification remain open.
- [ ] 🟡 Assign and save an alternate bundled language at arrival; apply it to
  original residents' phone and in-person replies for 180 days, excluding
  later-born/adopted residents, and show the matching house flag. SwiftPM App
  build passes; running-window verification remains.

- ⚠️ D-522 pregnancy implementation is incomplete: partial model and draft v25
  fields do not yet implement pregnancy, reserved housing, birth or work
  restrictions. The UI handles `BirthBlocker.allWomenPregnant`, but this
  does not implement pregnancy. The engine and mock now emit v24, leaving
  the incomplete v25 pregnancy fields unknown; complete v25-shaped snapshots
  still decode, while incomplete ones remain invalid. Focused contract
  round-trip checks pass. Complete and test the engine, contract, mock and UI
  together before shipping pregnancy; do not put existing saves at risk.
- ⬜ Verify cat and coop actions through the running app and save/reload.
- 🟡 Queen work-choice fixtures now isolate the intended pre-market scoring;
  their prior failure was triggered by D-502's starter market enabling an adult
  farming learner and a teacher assignment. Focused counterfactual tests cover
  both cases; two strict-queen tool-choice fixtures were likewise corrected to
  isolate their pre-market scenarios. Separately check whether assigning a
  teacher or seller before ordinary scored work choices conforms to D-387/D-394;
  fixture corrections do not establish that the default-game priority is correct.

## Front-end Bugs and progress

### Centralized localization

- 🟡 Verify all seven languages in the running app. Each `.lproj` has the
  complete 597-key catalog; keys and placeholders match, and the App builds.
- 🟡 The immigration toggle was moved above the queen-strictness slider as
  requested; verify its position and behavior in game settings.
- 🟡 App packaging accepts a distinct output path and stages/signs the new
  bundle before replacing an existing one; installation failure restores the
  previous bundle. Run the build script and check the app in a window.
- 🟡 A custom village icon is generated locally into the app bundle during
  packaging. Check its appearance in Finder and the Dock after rebuilding.

The map:
- [ ] 🟡 Enclosed buildings now face an adjacent road, with a deterministic
  nearest-road direction for older layouts without one. Houses, schools,
  workplaces, farms and coops rotate with their entrance; saved positions are
  unchanged. The open-air market and castle are separate layouts. Verify road
  alignment and door interaction in the running app.
- 🟡 The coop roof is restored, including for appearances without a roof
  colour. Both slopes have snow when snow cover is present; gable wall panels
  now fill the gap beneath the ridge. Visual inspection remains.
- 🟡 Winter trees and plants have more detail without changing gatherable
  positions; visual inspection remains.
- 🟡 Cat coats now use stable non-grey colours and mice are grey. Existing cats
  may look different after this palette change; check variety and save/reload.
- 🟡 Verify map figures' expressions, hair and environment interactions in
  the running app.
- 🟡 Map presentation: bird offsets now remain in world space while birds
  turn, and v21 identifies real groups; idle chickens and gatherable wildlife
  now face varied deterministic directions, deer legs overlap the body, and
  coop birds use matching colours at the window and indoors. Decorative fish
  swim/jump and pause with the game; gardens and playgrounds avoid resource
  cells. Running-window verification remains.
- 🟡 Neon profession signs have longer supports that meet the roofline.
  Park-pond ground now has an elliptical opening, the water is more opaque and
  fish stay close to the surface. Verify the pond and signs in the running app.
- 🟡 Houses tab birth guidance is collapsed to a short status by default;
  expanding it shows occupancy, adult counts, food thresholds and queen
  blockers. Worker skills use distinct SF Symbols instead of bullet marks.
  Check readability and layout in the running app.
- 🟡 Plants or rocks on roads: raised decorative stones were removed and
  shrubs moved inside house cells. New and replenished gatherables avoid roads
  and occupied cells; existing saved objects are not moved. The user reported
  the broader issue persists, so check the current app and existing saves.
- 🟡 The user reports that road connections to the square flicker when the
  map moves. The overlapping road surface is now slightly below the square
  to avoid z-fighting; focused geometry checks pass. Confirm the flicker is
  gone in the running app.
- 🟡 Streetlights along roads now use the existing one-per-three-buildings
  target in addition to the square's four corner lights, rather than counting
  the corner lights against it. Verify road coverage and placement in the app;
  no road-length spacing rule has been chosen.
- 🟡 New games have longer connected roads, dark surfaces and tiled sidewalks.
  Existing saved layouts remain unchanged (D-545). Decorative parks and initial
  sitting interactions exist. Some parks now have small ponds and decorative
  ducks that pause with the scene and stop on frozen water. The user reported
  that the raised edge prevented reaching the water; pond edges and water
  visuals have now been lowered, pending interactive verification. Road, park,
  duck and seating appearance and interaction also need verification.
- 🟡 Walk around: the visitor replaces D-517's player-controlled resident
  (D-524). Movement, market access and some interactions are connected;
  interiors, instructions and verification remain incomplete. See Walk mode.
- 🟡 The user reports visibly jerky movement and poor performance in Walk
  mode. Held forward/backward input now targets 60 Hz rather than 60 ms while
  retaining elapsed-time pacing. A five-second profile also found significant
  main-thread waiting in SceneKit transactions; full outdoor scene rebuilds
  remain a possible source. Frame-rate improvement and the user's experience
  have not been verified.
- 🟡 The line beneath the Walk arrow keys was realigned after a user report;
  verify the layout in the running app.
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
- 🟡 Redesign the courtyard and castle-room portals: remove freestanding
  partition walls, place doors in visible side walls, and align connected
  rooms (kitchen right to dining room left; dining room right to throne room
  left). The throne room's right door leads to the courtyard's left front;
  courtyard left rear leads to the stable, right rear to staff quarters and
  right front to the kitchen. The rear courtyard has a double exterior gate;
  Walk entry and exit now go through the courtyard and require the open bridge.
  The Walk scene now uses opaque perimeter walls, full-size opaque door leaves
  filling each wall opening, and gate leaves that fill the rear opening. The
  dungeon stairs now meet the courtyard floor; the carriage is smaller and
  parked away from the entry. The popup keeps its overview cutaway. Build and
  click/clearance checks in the running window remain; the courtyard stays
  open to the sky unless a roof is explicitly requested.
- 🟡 Show descending stairs to the dungeon and from each tower room to the
  throne room, with floor openings; give the bedroom and treasury tower-style
  stone architecture and windows. Inspect appearance and traversal in the app.
- 🟡 The user confirms that the drawbridge opening levers work on both sides,
  but reported that the knob at the top did not move with the lever. The knob
  now follows the lever in code; visually verify it. Manual closing remains blocked: bridge
  occupancy is not identified, including for older saves. Resolve occupancy
  and unknown-state handling before implementing it.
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
- 🟡 The user reported that residents look different indoors and outdoors:
  indoors two looked male although one is female. Houses, school, workplaces,
  farms, markets and phone portraits now use shared snapshot-based appearance
  conventions with the map; visually verify consistency. Illustrative castle
  staff are not represented by resident snapshots.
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
  The complete exterior bell assembly now shares the clickable hit target; the
  user reports it was not clickable. Verify exterior and interior activation,
  audibility and cancellation in the running app.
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

### Walk-around feature: detailed delivery checklist

Status: ⬜ not started or not established; 🟡 partly built, being built, or
built but still needing integration/verification; ✅ finished and verified;
⚠️ blocked by a specific unresolved decision or dependency. This is a
snapshot of progress, not an acceptance claim. Lines are in dependency order:
tasks within a phase can run in parallel where they do not depend on one
another.

#### 1. Requirements and foundations

- [ ] 🟡 Define typed interfaces for visitor input, interactions, engine
  actions, errors and clock control, without giving the model control of rules;
  go-home execution now returns a typed plan and typed failure for interrupted
  unfinished crafting.
- [ ] 🟡 Keep the feature offline, compatible with macOS 14 and buildable with
  Command Line Tools, without overwriting existing games or app bundles.

#### 2. Visitor identity and settings

- [ ] 🟡 Show the chosen appearance wherever the visitor's body or reflection
  is visible, including interaction animations. Settings now include an
  appearance preview; playground hands and sleeves use the selected skin and
  clothing colours. The user has not checked playground colours and reports
  that the visible visitor figure was insufficiently detailed and did not
  animate while walking. The third-person figure now uses configured colours
  and has limbs and a walking animation; verify it in the running app.
- [ ] 🟡 Visitor settings previously accepted for Dutch and English have been
  reopened: the user reports English text in Dutch. The preview is now on the
  right, settings on the left, the name uses the building-name editor, and
  hair and clothing use colour pickers. A new default female name and
  localization fixes are implemented; validate all of these in the app.
- [ ] 🟡 Restore settings after app restart and apply the existing new-game
  reset rule; check switching games does not leak inappropriate state.
  Per-game profiles now load and save through SQLite, import existing per-game
  UserDefaults values without deleting them, reset for new games and survive
  game switching; opening an existing saved profile no longer replaces it with
  a stale per-Mac legacy profile. Focused App tests pass. Live restart/recovery
  checks remain; migration backups from before the profile table still restore
  defaults. The user confirms name and appearance persist when closing and
  reopening Walk; restart and game-switch verification remain.

#### 3. Outdoor first-person movement and map controls

- [ ] 🟡 Start the separate visitor at a safe position near the centre of the
  currently visible map area. The user reported a start at the centre of the
  entire map; the code now uses the current camera's ground point. Verify
  positioning and safety interactively.
- [ ] 🟡 Match visitor walking speed to the decided movement behavior, including
  held-key and on-screen controls, now paced with the D-392 walking rate across
  outdoor and supported interiors. The user confirms walking and entering
  buildings while paused; speed and on-screen controls still need live checks.
- [ ] 🟡 Align the bottom-left movement/action controls with the zoom slider and
  show localized hover tooltips for every icon. The controls and slider now use
  the same 156-point content width; all seven bundled languages have tooltip
  text. Check rendered alignment, hover behavior and disabled buttons in the
  running app.
- [ ] 🟡 Prevent walking through buildings and scenery; check actual visible
  geometry, narrow passages and collisions after the scene refreshes.
  Decorative park, garden and courtyard shrubs are now pass-through; trees,
  buildings and market hedges remain solid. Focused collision checks are added;
  running-window verification remains.
- [ ] 🟡 Prevent walking through water without trapping the visitor on dry land.
  Rounded water collision handling now includes cylinders, spheres and
  capsules; the user could not reach the water because the pond edge was raised.
  Water collision and escape still need window verification.
- [ ] 🟡 Allow physical crossing of the castle drawbridge only when fully open;
  handle closing or opening while the visitor approaches or crosses.
  The latest user test failed: the drawbridge is still broken despite the
  geometry and collision changes. Investigate the actual failure in the
  running app; timer closure while the visitor occupies it also remains open.
- [ ] 🟡 Backpack dismissal now requests outdoor Walk keyboard focus; still
  verify entry, return to map, tab changes, game switching and game over do not
  leave the wrong camera, speed, focus or interaction state behind. The user
  confirms normal map drag and zoom after returning from Walk.

#### 4. Building interiors and navigation

- [ ] 🟡 Detect the actual clicked building and require an appropriate reachable
  entrance rather than entering through a distant wall or another object.
  Castle entry now requires reaching the castle side of the open bridge;
  portals require proximity and use the rendered visitor position. Focused
  App checks pass; running-window acceptance remains.
- [ ] 🟡 Enter the castle only when its bridge is fully open; complete physical
  crossing instead of the current bank-side shortcut. The latest user test
  reports the drawbridge is still broken; castle crossing remains open.
- [ ] 🟡 Display castle rooms in first person with walls and furniture; keep
  collision and camera position stable during snapshot updates. Interior scene
  fingerprints now avoid rebuilds for clock, pause and route-progress changes;
  non-stair portals now have cutaway wall sections around their doors. After
  same-floor scene rebuilds, the current camera position is retained unless new
  collision bounds obstruct it. The upper-right room-name/instruction card is
  removed from Walk mode; check portal appearance, collision, camera and
  running-window flicker.
- [ ] 🟡 Navigate the castle's actual room links via visible doors and stairs;
  do not click through walls or select an obscured door. Portal frames now sit
  in the wall openings. Walk mode now renders opaque, full-size door leaves,
  closes the rear gate opening, and joins the dungeon steps to floor level;
  carriage clearance is improved. Focused `CastleStableTests` now pass: aisle
  rays hit the visible portal doors and the initial camera position is checked.
  The user reports doors and stairs still fail after their relocation to the
  walls. Castle stairs now have reachable click targets aligned with the
  flights; a courtyard-to-dungeon click was exercised in a SceneKit view.
  The user now confirms doors and stairs work but reports missing signs.
  The drawbridge is still reported broken; all room links, physical traversal,
  wall opacity and carriage clearance remain unverified in the running app.
- [ ] 🟡 Enter houses and navigate their available floors, doors and rooms;
  first-person floors and garden are connected. The user reports that internal
  doors do not open far enough, exterior doors and stairs do not respond when
  clicked, and the wall has large gaps above doors and stairs. The common
  first-person scene dispatches nearby portal clicks and opens room doors to
  145 degrees around their hinges. Exterior leaves now swing rather than
  disappear on approach, the garden facade has a doorway, stair targets extend
  above the raised eye position, and front-wall spans and headers fill the gaps.
  The user reports doors and stairs still do not work after the previous fix,
  and traces the regression to their relocation into the walls. Approaching
  swung doors left no clickable surface; walk-only targets now remain at the
  thresholds. The user still reports failed clicks in houses, schools and the
  courtyard. A SceneKit probe reproduced a visible, clicked school door being
  rejected solely by the short reach; portal reach now matches the existing
  1.6-unit interior interaction reach while retaining foremost-hit occlusion.
  House and school exit clicks at that distance now dispatch in the probe;
  the user confirms doors and stairs work, but their signs disappeared.
  Walk-only door signs now face the room and stair arrows face the approach;
  signs on hidden doors remain visible. Check their appearance and all routes
  in the running app.
- [ ] 🟡 Enter school and navigate classrooms, floors and exits; first-person
  floors and the schoolyard are connected. Ground-floor doors now align with
  openings in the cutaway wall. Focused `WalkSchoolStairTests` pass across all
  floors and styles: stair targets are clickable from eye height and no longer
  block the landing. The shared first-person portal and wall-header changes
  above also apply to school interiors; verify them in the running app.
- [ ] 🟡 Enter gathering offices and navigate their available rooms and exits;
  connected to the existing interior scenes. The exit now aligns with the wall
  opening. The user suspects the same door and wall defects affect other
  buildings; the shared first-person portal and wall-header changes apply here
  too. Verify every supported building type in the running app.
- [ ] 🟡 Enter workshops and navigate their available rooms and exits;
  connected to the existing interior scenes. The exit now aligns with the wall
  opening. The shared first-person portal and wall-header changes apply here
  too; running-window checks remain.
- [ ] 🟡 Enter plant and animal farms and navigate their available areas;
  pasture and barn transitions are connected. The barn exit now aligns with
  its wall opening, and the barn interior now keeps openings for both the
  pasture door and the return-to-map door. Physical thresholds and openings
  have been added for the barn, pasture gate and field shed; window checks
  remain.
- [ ] 🟡 Enter chicken coops and navigate their available areas and exits;
  the user now reports that the earlier flicker is gone, but doors leading
  outside from all "huisjes" no longer work. Check coop exit and full navigation.
- [ ] 🟡 Enter markets and reach their actual stands; the first-person market
  and reachable stand selection are connected. The exit is now on an adjacent
  side with an open, clickable gate; the user reports they cannot leave the
  market, a lantern is directly in front of the door, and there is a gap in
  the hedge on one side. Market scenes now ignore sellers' route-position
  changes in their rebuild fingerprint; arrival/departure still updates
  contents. The lantern was moved, hedge completed and stand hit testing
  changed. Selecting the counter or goods uses the stall's selection and a
  slightly longer reach, without changing exit reach. A SceneKit click probe
  exercised the counter, goods and distance limit; verify seller, counter,
  goods, distance limit, exit, camera and purchase in the running app.
- [ ] 🟡 Keep interior input and state stable through view teardown, game over,
  building changes and floor/barn transitions. Focus requests, local input
  cleanup and entrance reset are implemented; window interaction and tab/game
  switching remain unverified.
- [ ] 🟡 Return to the parked outdoor visitor position; floor and barn
  transitions select a free interior position. Check entrances, collisions and
  scene changes in the running app.
- [ ] 🟡 Repositioned the school stair hit target onto the stair flight so it
  remains clickable without blocking the landing; backpack dismissal restores
  outdoor Walk focus. Consistent indoor movement, other overlays, doors, stairs
  and occupant selection at different window sizes and camera angles still need
  live verification.

#### 5. Conversations and local dialogue

- ✅ Telephone interactions are accepted as complete by the user. This
  acceptance applies to the telephone interaction; shared conversation and
  resident-order items below retain their separately recorded status.
- 🟡 The requested conversation redesign places the speaking partner and
  activity/instructions on the left, conversation on the right, and starts the
  first exchange automatically. The duplicate phone portrait was removed;
  name, speaking portrait and current activity now precede vertically stacked,
  equal-width instruction controls. Telephone interactions are user-accepted;
  verify the in-person portrait, animation, layout, instructions and lifecycle.
- 🟡 Conversation farewell now uses a separate localized key rather than the
  calendar-day label in all seven languages; verify in the running app.
- [ ] 🟡 Pause the simulation as the conversation opens, including when a
  resident disappears, the game ends or the user changes games. The user
  confirms the clock pauses and visitor movement stops on opening; the
  exceptional paths remain open.
- [ ] 🟡 Make selected resident work instructions reliably take effect. The
  conversation connects to the typed engine API for gathering, crafting,
  farming, market, construction and school orders; verify interruptions and
  the school fallback in the running app.
- [ ] 🟡 Cancel pending text generation on dismissal; a late response must not
  reopen the conversation or change game state. Resident death/disappearance
  now closes through the idempotent finish path.
- [ ] 🟡 Allow deliberate configuration of a locally installed compatible
  runtime and model; do not download either during gameplay. The user reports
  that selecting a local runtime and model does not work; investigate.
- [ ] 🟡 Connect local model output to conversation text only, not game actions.
- [ ] 🟡 Bound runtime, memory use and generated output; stop on error, timeout
  or memory pressure and fall back to examples with a useful diagnostic.
- [ ] ⬜ Verify actual Dutch and English output, responsiveness and fallback;
  do not claim the model fits the 4 GB laptop without measuring it there.
- [ ] 🟡 Conversation closes when its resident disappears or dies, and the
  close path now runs before the old game is paused/saved during switching or
  new-game creation. Verify all close paths, pause/resume and concurrent
  settings, game-switch and game-over events in the running app.

#### 6. Resident instructions and their consequences

- [ ] 🟡 The conversation applies go-home and gathering, craft, farm, market,
  construction and school orders after closing. The engine exposes available
  places and skills, stages interruptions, replans displaced residents, and
  reports material shortage or immediate death (D-531/D-586–D-594). Verify
  interaction, slot contention, cutoff and persistence in the running app.
- [ ] 🟡 Preserve earned goods, income, skill attribution and reservations
  through supported interruptions, including travel and return after a move.
  Ordinary and divine crafting use their respective D-579/D-596 settlements.
  Inconsistent states are rejected; verify delivery, death and save/reload.
- [ ] 🟡 Long returns and deferred dinners are implemented (D-616/D-617).
  Departing market sellers at home join the same arrival settlement. Verify
  arrival ordering, meals, shopping, midnight, game over, missing or unreachable
  destinations and persistence failures in the running app.

#### 7. Market, backpack and gifts

- [ ] 🟡 Keep a separate visitor inventory in saved game state; safely handle
  older games that predate the inventory. Reachable stalls now show explicit
  legacy initialization even if offer lookup fails because the market is
  closed or has no current offer.
- [ ] 🟡 Represent the actual goods offered by each real market stall, seller,
  quantity and price; do not create decorative goods to sell.
- [ ] 🟡 Purchase an available item using the visitor's unlimited funds, update
  stall stock and account for the actual seller's proceeds. Feedback is now
  tied to the exact post-action offer state and disappears when that state
  changes; the user confirms that a market purchase works. A tabular offer,
  editable quantity, total, atomic multi-unit purchase and the shared red
  top-right close button are implemented; verify the new controls and
  quantities in the running app.
- [ ] 🟡 Give selected items immediately with the Give button, in person and by
  telephone (D-618). The conversation stays open for additional gifts; successful
  transfers are saved and each thank-you is kept in the conversation transcript.
  After the greeting the resident requests one random item their household
  lacks and the visitor carries (D-619); unknown legacy product stock is not
  treated as absent. Pending work orders still apply on closing. Verify
  repeated gifts, requests and failures in the running app.
- [ ] 🟡 Offer three random unused follow-up lines in each conversation,
  with paired translated replies or a configured local-model reply (D-620).
  The five-exchange limit remains; verify selection, repetition, languages,
  local-model fallback and telephone/in-person layouts in the running app.
- [ ] 🟡 Protect a purchase against a changed or sold-out offer and prevent
  negative stock, overflow, duplicate items or lost money.
- [ ] 🟡 Connect clicking a reachable stand to its purchase interface; show
  unavailable and closed markets accurately. Hit testing now considers multiple
  scene hits after the user reported a non-clickable stand; live verification
  and older-save purchase behavior remain open.
- [ ] 🟡 Show the backpack at bottom right only while it contains items;
  connected, pending window verification. The user could not check backpack
  interaction because the market purchase bug prevented obtaining an item.
- [ ] 🟡 Show localized item names and quantities and let the visitor select
  a quantity to give from an in-person or telephone conversation. The recipient
  thanks the visitor after a successful transfer; verify both in the app.
- [ ] 🟡 Transfer a selected item to the actual recipient; the engine supports
  residents at home and elsewhere, and the conversation UI is connected.
- [ ] 🟡 Preserve gifted items across arrival home, moves, death, saving and
  loading; focused engine tests cover these cases, while app integration and
  real-save checks remain open. A source audit found that a moved seller with a
  stale offer may deliver a carried gift to the former household; this needs a
  targeted correction.
- [ ] 🟡 Save completed transactions and present persistence or action errors
  without silently pretending the purchase or gift succeeded; focused App
  integration checks cover saved purchases and gifts, stale offers, changed
  contexts, game switching and explicit legacy inventory initialization.
  Save-failure and running-window checks remain open. Purchase events and world
  saves use separate SQLite transactions, so crash-time event consistency
  remains unresolved.
- [ ] ⬜ Verify all item types, multiple markets, empty backpacks, repeat clicks,
  seller departure and save/reload.

#### 8. Animal and playground interactions

- [ ] 🟡 Play brief, low-volume cat, chicken and mouse cues on animal clicks and
  two soft hoofbeats when the carriage arrives; the general sound setting mutes
  these and school bells immediately and persists across relaunch/new games.
  Animal cues have shared cooldown/overlap suppression, and map clicks cue only
  the foremost visible animal. Bell playback now stops when an animation run
  ends or is invalidated. Verify loudness, arrival and mute behavior in the
  running app.
- [ ] 🟡 Pause the game and show mice and wildlife running away visually without
  silently changing simulation routes or positions. The user confirms pause
  and visible escape for both; unchanged simulation positions remain to check.
- [ ] 🟡 Select each reachable playground object and show the visitor interacting
  with that specific object for roughly two seconds. Hands and sleeves reflect
  the visitor's selected skin and clothing colours. Schoolyard and house-garden
  swing/slide and the schoolyard seesaw are connected; the user could not
  reach the playgrounds because of the door bug, so window checks remain.
- [ ] 🟡 Restore the correct clock and input state after completion,
  cancellation, game switch or game over; prevent overlapping interactions.
  Connected with generation-aware restoration; window checks remain.
- [ ] ⬜ Check animation visibility, accessibility, speed and pause behavior
  in the running app.

#### 9. Integration, persistence and acceptance

- [ ] 🟡 Integrate visitor gathering, saved-action resume, workbench controls
  and partial go-home/gathering instructions; other resident orders, bell
  behavior and other interactions remain open. The App maps the new typed
  interruption error to localized failure feedback. Workbench selection uses
  the foremost reachable bench mesh; movement closes the inactive panel.
  First-person crafting presentation follows the current action and pause state
  with focused checks. Crafting stop/suspend/resume clock boundaries and
  automatic exhaustion settlement have focused App coverage; running-window
  verification remains open. Visitor profiles are integrated with per-game
  SQLite saves, including legacy UserDefaults import and recovery; an existing
  saved profile is no longer overwritten by stale per-Mac settings. The full
  App suite now passes: 115 tests across 27 suites. The recent regressions for
  road/square overlap, school stair access, castle portal raycasts, crafting
  presentation and visitor profiles are covered; running-window validation
  remains open.
- ✅ The user reported that gathering closed almost immediately, produced
  nothing in the backpack and leaves an action active that blocks another
  interaction, even while standing still. A button can explicitly cancel a
  suspended saved gathering action when another action is blocked; this is a
  recovery control. The live SwiftUI host reproduced a stale interaction
  identity; a stable reference now retains it across updates. A paused host
  probe completed the action and added ten items. The user now confirms that
  gathering works in the running app. Separate checks of running time,
  cancellation and saved-action resume remain open.
  Earlier, after reports of gathering flicker, a misleading busy message, English
  text and continued gathering while walking away, code now cancels without
  yield beyond interaction range, preserves saved-action resume on leaving
  Walk, localizes the feedback, and reduces scene refreshes. The progress UI is
  centered and compact, has no stop button, and shows a tenth-second local
  countdown. Walking out of reach cancels immediately; third-person gathering
  animates the visitor's arms and body. Resident and inventory choices in the
  telephone conversation now have left-aligned labels and icons, and the clear
  action is an X. Idle walk animation now stops on key release, blocked
  movement, or loss of input focus. The timer no longer persists a zero-time
  progress update before completion; a registered zero-time clock applies zero
  to the engine and completes gathering. A focused App test checks that this
  adds ten stones without a preceding zero-progress save. The popup is tied to
  the active local session. The focused Walk and gathering App tests pass but
  did not catch the reported failure;
  the remaining timer states, animation, cancellation, backpack presentation
  and notifications still require verification.
- [ ] ⬜ Verify new games, existing games, quit/relaunch and game switching,
  including visitor settings, orders and every backpack item.
- [ ] 🟡 Run focused engine and persistence checks for all changed behaviors,
  deterministic replay and transaction failures; resident-instruction tests
  (15), earlier App tests (93) and Persistence tests (24) passed. The full
  GameCore suite ran 552 tests with two known failures: farm
  construction and risk-soak bounds (three failing expectations total).
- [ ] ⬜ Check every building type, camera control, dialogue, instruction,
  trade, gift and animation in the integrated app without overwriting saves.
- [ ] ⬜ Check Dutch and English, small and large windows, pause/speed changes,
  inaccessible targets and error messages.
- [ ] ⬜ Update the QA scenarios and mark individual checklist lines ✅ only
  after their actual behavior has been verified.
- [ ] ⬜ Mark the feature complete only when all requested interactions and
  the end-to-end checks above are complete; record any remaining blocker.
