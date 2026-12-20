# v1 build plan

## Progress

- 🟡 Food subcategories (D-685): aggregate food rules are unchanged; saved
  subtype inventories, separate composition randomness, typed transfers and
  fridge/market/coop/farm presentation are wired in contract v48. Release App
  build and 25 targeted contract tests pass; Persistence tests pass (24). App
  tests have four unresolved fridge-hinge assertions, and the full GameCore
  suite has unresolved failures plus a signal-10 exit whose relationship to this
  change is unconfirmed. Subtype save/reload and interactive verification
  remain open.
- 🟡 Immigration settings (D-674): the snapshot exposes the next planned
  attempt and the enabled setting shows a localized days/hours countdown with
  a blocked-site retry explanation. Build and existing schedule tests pass;
  running-app verification remains open.
- 🟡 Scavenger-hunt variety (D-673/D-675): 30 models and localized descriptions
  are supplied to the existing seeded selection, retaining the original saved
  item keys. The app builds and catalog/translation counts match; recognition,
  size and interaction need running-app verification.
- ⬜ Scavenger-hunt hiding places (D-672): accessible locations in all
  applicable building types, including the castle, remain to be implemented
  and verified.
- 🟡 Walk school bell: the map bell's cup, rim and clapper animate together;
  the schoolyard bell on floor -1 now accepts the same interaction and hunt
  completion as the ground-floor bell. The app builds and existing bell tests
  pass; running-app verification of both exterior bells, the teacher reaction
  and quest reward remains open.
- ⬜ Road widening (D-671): make the carriageway two house-widths wide without
  widening sidewalks, including safe migration of existing villages and all
  affected positions and routes. Implementation and verification remain open.
- 🟡 Walk-mode performance: spawn placement is now projected when entering Walk
  rather than at every scene refresh. Interior window views now reuse the
  unchanged exterior during interior-only refreshes. The app builds and
  existing interior tests pass; outdoor full-scene rebuilds, performance
  measurement and live verification remain open.
- 🟡 Walk interiors flashing to the map-style view: retain the active camera
  during house, school, workplace, market and carriage scene refreshes; the
  castle already retains its camera. The app builds; live verification remains
  open for all affected views.
- 🟡 Walk school: investigate the carriage appearing inside the school; fix
  and live verification remain open.
- 🟡 Walk castle: removed the inaccurate room-occupants overlay; the app builds.
  Live verification remains open.
- 🟡 Workers tab: recorded death day/time or unknown and a session toggle to
  hide deceased residents use contract v44. Focused engine checks and the app
  build pass; live acceptance and a death-specific SQLite round trip remain open.
- 🟡 Walk visitor long hair: the figure uses the avatar's saved hair appearance;
  an isolated app build succeeded. Live comparison, changing appearance while
  walking and reload verification remain open.
- 🟡 Sleeping residents: aligned figures and pillows in the shared house scene
  for map and Walk; geometry and an isolated app build were checked. Live
  inspection in both views remains open.
- 🟢 Accepted skill presentation: focused App progress-display tests and
  GameCore skill, gathering, crafting and work-rule tests passed.
- 🟡 Coop roof: adjusted the triangular gable to meet the walls and roof; an
  isolated app build succeeded. Live Walk inspection and the separately reported
  house-sign geometry remain open.

- 🟡 Coop food chest and lifecycle (D-668–D-670): engine lifecycle, migration,
  resident and visitor transfers, contract v45 and shared chest presentation
  are implemented. Focused lifecycle, migration and existing capacity tests
  pass; a coop-specific SQLite round trip, edge cases and interactive Walk
  verification remain open.

- 🟡 D-522 pregnancy: implement saved pregnancy and sex, reserved housing
  capacity, birth and work restrictions, permitted errands, the pregnancy
  event/notification and house display (D-646–D-650/D-657/D-677–D-684).
  Existing-save decoding, active-order cancellation, contract/UI integration
  and interactive acceptance remain open.
- 🟡 D-509/D-511 chicken laying: implement scheduled nest visits, group
  following and laying-hen leadership, including brooding, manual additions and
  initial saves and occupied nest boxes (D-651–D-656/D-658–D-661/D-676), plus
  visible egg collection. GameCore implementation is in progress; contract,
  persistence compatibility, snapshot/scene integration and interactive
  acceptance remain open.

- 🟡 Specification compliance inventory: the preliminary
  [specification baseline](specification-baseline.md) records three evidenced
  incomplete decision groups, including open design blockers. A complete
  requirement-by-requirement audit across the specifications, current
  decisions and implementation remains open; unverified is not the same as
  unimplemented.

- 🟡 Speed 20×/60× crash: recent app crash reports show recursive midnight
  wage forecasting with an unpaid builder wage claim. Forecast copies now
  bypass initial tax assessment; a focused deterministic midnight regression
  passes and the app has been rebuilt. In-app verification at both speeds
  remains open.

Code organization review: 🟡 App and GameCore feature areas, existing tests
and duplication have been inventoried. Proposed follow-up work remains open:
extract shared Walk presentation and navigation helpers, split large
feature-mixed files, and align test organization with source features.
The existing scavenger-hunt source files are grouped in `Features/ScavengerHunt/`
in App and `GameCore/ScavengerHunt/` within their existing targets. Marker creation is shared
through the presentation catalog rather than embedded in the map builder.
This is a partial refactor, not the broader deduplication. App tests have
been moved into a source-aligned target and the combined suite passes.
Current production and automated-test totals are 68,031 lines versus the
65,241-line baseline; restored tests and other uncommitted changes are included,
so this is not an isolated refactor measurement.
Preserve behavior and existing validation; do not expand unaccepted feature
tests before running-app acceptance. The pre-refactoring line-count benchmark
is recorded in [code-structure-baseline.md](code-structure-baseline.md); the
documentation counts are in [specification-baseline.md](specification-baseline.md).
The measured [test coverage baseline](test-coverage-baseline.md) distinguishes
the current full App run and historical Persistence run from a limited
GameCore selection. Full GameCore coverage remains unmeasured; the latest App run passed 233 tests.

Village-name editing: 🟡 The explicit save button is replaced by the
visitor-name editor's outside-click/Enter save and Escape cancellation;
running-app verification remains.

Percentages count the checklist items shown below, including completed items;
they measure item count, not effort. Only ✅ items count as complete. The Walk
checklist has 48 remaining items: 39 partly built or awaiting verification and
9 not started.

| Area | Complete | Progress |
|---|---:|---:|
| Royal carriage and stable | 2/8 | 25% |
| Immigration | 5/9 | 56% |
| Telephone booths | 9/9 | 100% |
| Walk mode — requirements | 5/7 | 71% |
| Walk mode — visitor settings | 5/5 | 100% |
| Walk mode — outdoor movement | 15/15 | 100% |
| Walk mode — interiors | 5/14 | 36% |
| Walk mode — resident conversations | 4/12 | 33% |
| Walk mode — instructions | 1/15 | 7% |
| Walk mode — market and inventory | 10/13 | 77% |
| Walk mode — animal/playground interactions | 3/8 | 38% |
| Walk mode — integration and acceptance | 2/9 | 22% |
| **Walk mode total** | **50/98** | **51%** |
| Scavenger hunt and skill XP | 2/6 | 33% |
| **Overall** | **68/130** | **52%** |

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

- 🟡 Performance: a sample of the running game showed the main thread waiting
  for a SceneKit transaction while the map renderer was drawing. Paused map
  frames no longer update motion, and the outdoor map stops rendering and
  rebuilding while an interior is visible; it refreshes when revealed again.
  Route projections and motion baselines are calculated once per snapshot
  rather than on every frame; hidden transitions invalidate queued motion.
  Focused movement checks and a temporary paused/resumed frame probe pass.
  The measured impact and remaining stutter, including while unpaused, still
  require verification in the rebuilt running app.

- 🟡 Walk interior keyboard focus: building, castle and market scenes now request
  focus after attachment to the window, only while input is enabled. A temporary
  window probe checked focus, an arrow-key event, and disabled/detached views;
  verify entry and popup interactions in the running app.

- 🟡 Walk crafting popup position: the workbench panel, both before and during
  crafting, now appears centred with the same width as the outdoor gathering
  popup. Focused crafting tests pass; confirm the
  placement visually in the running app.

- 🟡 Walk backpack button: always shown bottom-right in Walk; when empty (or a
  legacy save without inventory) it is disabled and shows (0). Builds; confirm
  in the running app.

- 🟡 Seasonal visual surprises: the outdoor map and Walk view now show spring
  wildflowers around trees and drifting autumn leaves. Moving residents leave
  temporary footprints near snowy roads, and rain/storm creates temporary
  puddles on roads. Children can visually stamp in puddles and throw snowballs
  towards nearby outdoor children. Their simulation routes do not change; after
  stamping the displayed child catches up. Winter snow cover already persists
  throughout winter; no extra accumulation simulation is implemented. The
  effects do not block movement or clicks. Verify appearance, lifetime, pause,
  weather and season changes, clicks and movement in the running app.

For interactive acceptance the user requests testing the current game only;
do not block completion on manual checks with older games. Preserve existing
compatibility code and distinguish untested legacy behavior from verified behavior.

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
  details have focused scene tests. A Walk-only front wall closes the missing
  side; stable horses are larger, and clicking one nearby plays a petting
  animation and a synthesized horse cue. A Walk-only ceiling closes the stable;
  the popup stays open. Check ceiling, wall, exit, scale, reach, audio and both
  perspectives in the running app.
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

- 🟡 D-522 pregnancy implementation is in progress: v48 carries saved
  pregnancy/sex, reserved slots, due births and pregnancy events; the app has
  the house badge and event presentation. Work/study restrictions and active
  order cancellation are implemented, including return-trip delivery (D-684);
  integrated build and running-app verification remain open.
  Existing saves have no valid active pregnancies (D-677); verify legacy
  decoding and the integrated build before running-app acceptance.
- ⬜ Verify cat and coop actions through the running app and save/reload.
- 🟡 Queen work-choice fixtures now isolate the intended pre-market scoring;
  their prior failure was triggered by D-502's starter market enabling an adult
  farming learner and a teacher assignment. Focused counterfactual tests cover
  both cases; two strict-queen tool-choice fixtures were likewise corrected to
  isolate their pre-market scenarios. Separately check whether assigning a
  teacher or seller before ordinary scored work choices conforms to D-387/D-394;
  fixture corrections do not establish that the default-game priority is correct.

## Front-end Bugs and progress

- ⚠️ User reports an app crash during visitor crafting in the stone workshop.
  The macOS report records SIGBUS/invalid memory access at 19:13 on 17 December;
  the log extraction omitted stack frames, so the responsible component and
  cause are not established. Existing crafting presentation checks pass but
  do not reproduce the crash. Investigation and a fix remain open.
- 🟡 After a crash, a saved craft could leave the visitor outdoors with an
  inaccessible active action. Entering Walk now reopens the saved workshop at
  its workbench and resumes the action; an unavailable workshop is settled
  automatically. The action-busy notice is removed (2026-12-18): stale saved
  gathering is cancelled and stale crafting settled when a new action starts. Focused crafting clock and
  presentation checks pass, and a temporary stone-workshop presentation probe
  passed. The reported save and real-window recovery still need verification.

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
- 🟡 Walk-mode market and workbench popups are layered above movement controls
  after the user reported controls overlapping popups. Verify popup appearance
  and click blocking in the running app.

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
- 🟡 D-624: Map nameplates use the current snapshot name for houses, workplaces,
  farms, markets, coops and the castle; missing names use the existing localized
  building-type label. Map, Walk-window and carriage views refresh for name and
  language changes. Verify placement, readability and renaming for every
  building type in the running app.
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
- 🟡 The user reports a missing wall in the castle kitchen, dining hall and
  throne room. Their Walk scenes now include the front wall; the popup cutaway
  is unchanged. Walk-only ceilings have also been added to the three rooms.
  Check all three rooms, ceilings and doors in the running app.
- 🟡 The user reports a missing wall and ceiling in the treasury and bedroom
  towers. Their Walk scenes now have a front wall and an eight-sided stone
  ceiling; the popup remains open for its overview. Check their appearance and
  stair access in the running app.
- 🟡 The user reports a missing wall and ceiling in the staff quarters. A
  front wall and ceiling have been added in Walk only; check their appearance
  and courtyard door access in the running app.
- 🟡 The user reports a missing wall and ceiling in the dungeon. A Walk-only
  front wall and ceiling have been added; check the stairs and popup overview
  in the running app.
- 🟡 Kitchen chefs now make continuous visual stirring motions beside the pots;
  animation follows scene pause and speed, without producing food or changing
  staff. Check motion, placement and scene refresh in the running app.
- 🟡 Indoor visitor translation is 25% faster while turning and outdoor
  movement are unchanged. Check buttons, held keys, collisions and transitions
  between indoor and outdoor spaces in the running app.
- 🟡 The courtyard exit's double doors have a Walk-only click target across the
  seam between the leaves. A temporary hit-test probe covered the seam and both
  leaves in all visual styles; check real mouse clicks, range, obstructions and
  open/closed bridge behavior in the running app.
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
  snapshot-based vista exist; moving villagers remain open. In Walk mode,
  side walls are replaced by railings and the floor and vista meet at the
  front rail. Check the view, side rails and navigation in the running app;
  the vista is a simplified representation, not the live map.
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
- 🟡 D-522: the Houses tab now marks a pregnant resident from v48, with an
  event icon and localized label. Verify the badge with a real pregnancy,
  localization and the integrated app; engine interaction and acceptance are
  still in progress.
- 🟡 the bedrooms need to be decorated in the style of the person sleeping there. There also need to be labels for whos room it is. (Name labels no longer start with “Example”; actual room and bed assignments are not in the snapshot, so a separate note explains the illustrative layout.)
- 🟡 Child rooms use the snapshot's skill-based age: below 5 shows a crib and baby toys; from 5 shows a bed, desk and older-child toys. Colours and posters follow the child's sex. Room assignments remain illustrative; check both ages and sexes in the running app.
- 🟡 the behaviour of persons inside the house is well documented with a lot of examples, as shown in the mock. USE IT (Occupants and sleep poses use snapshot activity; room placement is explicitly illustrative. Other documented interactions and visual verification remain.)
- 🟡 Home activity: the user reports residents remain in the dining room.
  At the user's request, idle residents actually at home are shown in
  illustrative beds from 19:00 until 07:00; other home activities and visual
  verification remain open. No simulation sleep rule is introduced.
- 🟡 A resident was reported standing inside the kitchen–dining room wall in
  Walk mode. Illustrative idle and dining positions now stay clear of the
  partitions; verify their placement in the running app.
- 🟡 Dining table seating: add six permanent chairs and assign one distinct
  seat per diner, independent of current house capacity; running-app
  verification remains open.
- 🟡 Walk-mode performance: avoid rebuilding full SceneKit interiors and window
  maps for routine resident/animal movement; build and running-app performance
  verification remain open.
- 🟡 Walk interior windows: house, school and workplace windows and their
  wall openings have been lowered to door-top height. The house garden door
  remains glass and now shows the corresponding garden scene from the current
  snapshot, including its occupants and equipment. The user chose to preserve
  that view even where its position differs from the garden on the map.
  Other windows now reveal a masked view of the actual village snapshot,
  oriented to the building's map-facing direction. The interior and map use
  different model scales, so exact exterior-to-interior alignment remains an
  approximation. Verify view, alignment, refresh, navigation and preservation
  of the garden and its door in the running app.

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
  depends on the D-509 visit implementation in progress.
- 🟡 Chickens actually inside can peck at an illustrative feed trough, dip
  and lift their heads at the water trough, or make small hops with wing flaps;
  inspect movement, pause and speed in the app. Focused scene tests cover
  indoor presence, broody families and the two trough poses.
  Successful jumps onto objects remain open. Show the decided feeding and
  drinking phases as presentation-only behaviour, with no fixed simulation
  duration or timing (D-510/D-676); inspect the transitions in the app.
- 🟡 The user confirms an egg is visible in a nest box; no collector was seen.
  Recessed coop food and water troughs are ready for inspection. Egg
  collection may change live stock while inspecting movement.
- 🟡 Broody hens and their chicks now stay inside throughout incubation,
  including after loading an older save. Nest rendering still needs a running
  window check. D-509 laying visits, daytime group following and visible egg
  collection are being integrated and need an end-to-end running-window check.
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
  default-settings regression fails: a house collapses and no farm is built
  within 30 days. This does not establish what happened in the reported game
  or at maximum risk. In a safe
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

- [x] ✅ Show the chosen appearance wherever the visitor's body or reflection
  is visible, including interaction animations. Settings now include an
  appearance preview; playground hands and sleeves use the selected skin and
  clothing colours. The user has not checked playground colours and reports
  that the visible visitor figure was insufficiently detailed and did not
  animate while walking. The third-person figure now uses configured colours
  and has limbs and a walking animation. The user now reports that the
  first/third-person switch was disabled. It is re-enabled at the user's
  request. The user confirms the selected skin and clothing colours appear
  on the arms and hands at both the swing and slide, and confirms third-person
  appearance and walking animation outdoors and in a house, including while
  paused. Other indoor navigation and camera-clearance checks remain in the
  interiors section.
- [x] ✅ Visitor settings previously accepted for Dutch and English were
  reopened: the user reports English text in Dutch. The preview is now on the
  right, settings on the left, the name uses the building-name editor, and
  hair and clothing use colour pickers. The user confirms the layout, editing
  and Dutch localization are correct; the new default female name is in place.
  The user reports that clicking outside after editing the visitor name discards
  it. The visitor editor now saves a valid name on outside click while retaining
  explicit validation and Escape cancellation. The user confirms that a valid
  name is saved when clicking outside, Escape cancels and invalid names are
  clearly rejected.
- [x] ✅ Restore settings after app restart and apply the existing new-game
  reset rule; check switching games does not leak inappropriate state.
  Per-game profiles now load and save through SQLite, import existing per-game
  UserDefaults values without deleting them, reset for new games and survive
  game switching; opening an existing saved profile no longer replaces it with
  a stale per-Mac legacy profile. Focused App tests pass. Live restart/recovery
  checks remain; migration backups from before the profile table still restore
  defaults. The user confirms name and appearance persist when closing and
  reopening Walk and after restarting the app. The user confirms settings remain
  separate when switching games and reset for a new game while language remains.

#### 3. Outdoor first-person movement and map controls

- [x] ✅ Start the separate visitor at a safe position near the centre of the
  currently visible map area. The user reported a start at the centre of the
  entire map; the code now uses the current camera's ground point. The user
  confirms the position and safety after moving or zooming the map.
- [x] ✅ Match visitor walking speed to the decided movement behavior, including
  held-key and on-screen controls, now paced with the D-392 walking rate across
  outdoor and supported interiors. The user confirms the walking controls and
  speed feel right indoors and outdoors, including while paused.
- [x] ✅ Align the bottom-left movement/action controls with the zoom slider and
  show localized hover tooltips for every icon. The controls and slider now use
  the same 156-point content width; the user confirms alignment and hover text
  for the controls in all bundled languages.
- [x] ✅ Prevent walking through buildings and scenery; check actual visible
  geometry, narrow passages and collisions after the scene refreshes.
  Decorative park, garden and courtyard shrubs are now pass-through; trees,
  buildings and market hedges remain solid. Focused collision checks are added;
  the user confirms trees, buildings, hedges, pass-through decorative shrubs,
  narrow passages and collisions after scene refresh.
- [x] ✅ Prevent walking through water without trapping the visitor on dry land.
  Rounded water collision handling now includes cylinders, spheres and
  capsules; the user confirms water blocks movement without trapping the visitor
  on dry land.
- [x] ✅ Allow physical crossing of the castle drawbridge only when fully open;
  handle closing or opening while the visitor approaches or crosses.
  The user previously reported the drawbridge broken and now confirms crossing
  works and that crossing is blocked while closed, opening or closing. Closing
  and opening while the visitor approaches or occupies the bridge are safe
  according to the user.
- [x] ✅ Backpack dismissal restores outdoor Walk keyboard focus; entry, return
  to map, tab changes, game switching and game over do not leave the wrong
  camera, speed, focus or interaction state behind. The user
  confirms keyboard movement works immediately after closing the backpack,
  normal map drag and zoom work after returning from Walk, and camera, speed
  and controls work when entering, leaving and re-entering Walk and when
  switching tabs and returning or switching to another game. The user confirms
  Walk closes cleanly and controls remain usable at game over, and confirms no
  previous visitor interaction blocks a new action after those transitions.

#### 4. Building interiors and navigation

- [ ] 🟡 D-622: Align all door, window and person sizes and eliminate
  door/window overlaps indoors and outdoors. The middle back window in house
  and school interiors and yards has been moved clear of the yard door. The
  Walk shells cut real window openings clear of the doors, including the yard
  facade. House,
  school, workplace, market and castle residents are closer in scale, including
  child proportions. Ordinary map buildings, coops, farm sheds and the castle have
  taller entrances aligned with their main windows; farm-interior doors are
  taller. The raised dormer's window was replaced by a solid dormer so it does
  not sit above the door. Remaining special geometry, overlap checks and
  running-window verification remain open.
- [ ] 🟡 D-622: Interior chairs, garden benches, sofas, throne and castle
  dining chairs use shared reachable-seat and occupancy handling; click or
  Space stands up. Outdoor garden benches use the park seating interaction,
  with occupancy checks and scene-refresh handling. Indoor seating checks the
  approach against movement obstacles, excluding the selected seat itself.
  A chair being built on a workbench is not an accessible seat. Check all seating,
  blocked approaches and standing in the running app.
- [ ] 🟡 D-623: Boarding the parked courtyard carriage opens an interior ride
  view and centred exit popup; the visitor follows the snapshot carriage and
  the queen appears during its journey. Exiting is disabled while a route is
  active, including when paused; courtyard exit returns to the courtyard.
  At a destination the map collision geometry is checked before exiting;
  without a nearby free position the visitor remains in the carriage and sees
  an explanation. Courtyard exit restores the original approach position.
  All transitions require running-window verification.
- [ ] 🟡 Detect the actual clicked building and require an appropriate reachable
  entrance rather than entering through a distant wall or another object.
  Castle entry now requires reaching the castle side of the open bridge;
  portals require proximity and use the rendered visitor position. Focused
  App checks pass; running-window acceptance remains.
- [x] ✅ Enter the castle only when its bridge is fully open; complete physical
  crossing instead of the current bank-side shortcut. The user confirms crossing
  and entering through the castle door work, and entry is blocked when the
  bridge is closed or still opening.
- [ ] 🟡 Display castle rooms in first person with walls and furniture; keep
  collision and camera position stable during snapshot updates. Interior scene
  fingerprints now avoid rebuilds for clock, pause and route-progress changes;
  non-stair portals now have cutaway wall sections around their doors. After
  same-floor scene rebuilds, the current camera position is retained unless new
  collision bounds obstruct it. The upper-right room-name/instruction card is
  removed from Walk mode. To address the reported flicker, castle scene refreshes
  retain the Walk scene and camera instead of replacing them with a new scene;
  the initial camera is configured before display. Check portal appearance,
  collision, camera and whether flicker is gone in the running app.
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
  All room links, physical traversal, wall opacity and carriage clearance
  remain unverified in the running app.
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
  in the running app. The user reports that the attempted right-wall layout
  blocked the adjacent room door and stairs could not be clicked. The right
  room door has now been moved left to make space for the revised right-wall
  stairs. The user confirms both stair flights and the adjacent room door work
  in houses and school. The user
  reports descending stairs in houses and schools stand on the floor; Walk
  scenes now cut a floor opening and place the descending steps below it.
  Stair arrows were lowered and stair click reach increased to 4 scene units,
  retaining foremost-hit occlusion. The user confirms the lowered arrows and
  recessed descending stairs look right in houses and school. The user also
  confirms long-distance clicks and obstruction handling in both buildings.
  `WalkConfirmedInteriorTests` checks both buildings' stair rays, foreground
  obstruction, the exact four-unit reach boundary, and a ray to the adjacent
  room door. `WalkPortalInteractionTests` sends real stair and blocking hits
  into the same dispatch used by mouse clicks for house and school, but does
  not exercise OS mouse-event delivery or the SwiftUI floor transition.
  The illustrative-placement notice in the top-left corner was removed from
  Walk interiors at the user's request; check its absence in the running app.
- 🟡 Third-person view: the user reports that the perspective control does not
  activate inside. Third-person camera and visitor rendering have been added to
  houses, schools, workplaces, markets and the castle, with first-person
  fallback when the camera is obstructed or during seated interactions.
  The user reports flickering between perspectives in a house. The camera
  sweep now excludes the visitor's own figure and uses separate obstruction
  thresholds to reduce rapid switching; the user confirms a stable picture in
  all indoor buildings and the correct appearance in a house. The user reported no indoor
  walking animation while paused; the paused-scene gait is now also used
  indoors, and the user confirms that it works in a house. Camera clearance,
  interaction and transitions still need running-app verification.
  `WalkConfirmedInteriorTests` checks stable camera position and avatar
  visibility across repeated unchanged refreshes in school, offices,
  workshops, coop and five castle rooms; it does not test the market view,
  movement, obstacle transitions or actual rendered flicker.
- 🟡 Outdoor third-person animation: the user reports the figure does not
  animate while walking with the game paused. A movement-driven gait now
  updates independently of paused scene actions; the user confirms that
  arms and legs move while walking outside with the game paused. Focused
  automated checks cover the paused gait and confirmed house camera and
  appearance. Stopping, unpaused movement and transitions still need
  running-app verification.
- [ ] 🟡 Enter school and navigate classrooms, floors and exits; first-person
  floors and the schoolyard are connected. Ground-floor doors now align with
  openings in the cutaway wall. Focused `WalkSchoolStairTests` pass across all
  floors and styles: stair targets are clickable from eye height and no longer
  block the landing. The shared first-person portal and wall-header changes
  above also apply to school interiors; verify them in the running app.
- [x] ✅ Enter gathering offices and navigate their available rooms and exits;
  connected to the existing interior scenes. The exit now aligns with the wall
  opening. The user confirms entering, navigating and exiting the wood, iron,
  stone and hunting offices.
- [x] ✅ Enter workshops and navigate their available rooms and exits;
  connected to the existing interior scenes. The exit now aligns with the wall
  opening. The user confirms entering, navigating and exiting the woodworker,
  forge and stone masonry.
- [x] ✅ Enter plant and animal farms and navigate their available areas;
  pasture and barn transitions are connected. The barn exit now aligns with
  its wall opening, and the barn interior now keeps openings for both the
  pasture door and the return-to-map door. Physical thresholds and openings
  have been added for the barn, pasture gate and field shed. The user confirms
  all passages for the field, shed, pasture and barn work.
- 🟡 Automated navigation regression: `WalkConfirmedInteriorTests` exercises
  exit rays for all seven confirmed offices and workshops and checks that farm
  exit and barn-transition targets exist. `WalkPortalInteractionTests` drives
  movement through the pasture exit, barn-to-pasture and pasture-to-barn
  thresholds, and barn exit. It checks callbacks, repeat-exit suppression and
  collision with the barn wall away from the door. A barn-door lintel no longer
  blocks entry from the pasture; the user confirms the farm changes.
  Actual mouse-event delivery, castle entry dispatch and other farm/workplace
  traversal routes remain to be covered.
- ✅ Farm surroundings: the field fence and gate, ground beyond the field and
  pasture, and passage corrections are confirmed by the user. A temporary
  movement probe reached the field exit; automated coverage of that route
  remains open. The surrounding terrain is not a map-backed village.
- ✅ Livestock interaction: clicking a nearby visible animal in the pasture or
  barn shows presentation-only petting and a head reaction for cows and goats,
  scratching and a synthesized grunt for pigs, petting and a synthesized bleat
  for sheep, and feeding and pecking for chickens, without products or
  simulation effects. The animation also runs while paused and respects the
  sound setting. The user confirms the farm changes; focused automated
  regression coverage for these interactions remains open.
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
  Market clicks now consider only the foremost hit, so an unrelated foreground
  object cannot activate a stall or exit behind it. `WalkMarketClickTests`
  covers stall/exit reach, foreground obstruction and stall surfaces using
  SceneKit hits, not macOS mouse events; verify the change in the running app.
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
  the user reports uneven instruction menu widths. The controls now share a
  full-width label style; verify their rendered width and the in-person
  portrait, animation, layout, instructions and lifecycle.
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

- [x] ✅ The user confirms residents carry out instructions after a conversation
  closes, including attending a lesson, going home and work. App tests check
  that selected school, gathering and go-home orders are passed to the host
  once after dismissal; these tests use a stub host, not the live engine.
- [ ] 🟡 The engine exposes available places and skills, stages interruptions,
  replans displaced residents, and reports material shortage or immediate
  death (D-531/D-586–D-594). Slot contention, cutoff and persistence remain
  open. A focused GameCore run found failures in both
  `ResidentWorkInstructionTests` and `VisitorOrderTests`, including capacity,
  craft reservations and timing; investigate whether tests or engine need
  correction before treating these scenarios as verified.
- [ ] 🟡 Reduce debug stack use when issuing and previewing resident work
  orders. Isolated 512 KiB debug probes now pass for a staged work order and
  hunt generation at sunrise over 12 seeds; both crashed before the change.
  Encoded worlds matched the baseline with a larger stack. The two focused
  work suites retain the same seven baseline failures; including `MarketTests`
  still produces signal 10 on both copies. Running-app verification remains open.
- [ ] 🟡 Preserve earned goods, income, skill attribution and reservations
  through supported interruptions, including travel and return after a move.
  Ordinary and divine crafting use their respective D-579/D-596 settlements.
  Inconsistent states are rejected; verify delivery, death and save/reload.
- [ ] 🟡 Long returns and deferred dinners are implemented (D-616/D-617).
  Departing market sellers at home join the same arrival settlement. Verify
  arrival ordering, meals, shopping, midnight, game over, missing or unreachable
  destinations and persistence failures in the running app.

#### 7. Market, backpack and gifts

- 🟡 House refrigerator and hallway chest (D-621): show representative actual
  food in the refrigerator and allow selecting quantities to transfer in either
  direction between household stock and the visitor backpack. The hallway chest
  covers other materials and crafted goods. Both use a centred popup, pause
  while open and restore the prior pause state. Engine transfers, persistence
  integration and interior interactions are connected. The chest has been
  modelled with its back against the hallway's left wall and an opening lid;
  the refrigerator has an opening door and its click reach is 3.2 scene units.
  Both animate with their popup, including while paused; the user confirms
  that both work, quantities transfer correctly in both directions and the
  previous running or paused state is restored after closing either popup,
  household and backpack contents survive reopening the game, and attempts
  to transfer more than available leave the contents correct; both show empty
  stock clearly. The user confirms refrigerator and chest functionality as a
  whole. Unidentified goods are shown but cannot be transferred as a named
  item. The snapshot contract was extended to v36 with household stock.
- [x] ✅ Keep a separate visitor inventory in saved game state; safely handle
  older games that predate the inventory. Reachable stalls now show explicit
  legacy initialization even if offer lookup fails because the market is
  closed or has no current offer. The user confirms backpack contents survive
  app restart. Older-save initialization is outside the user's current-game
  acceptance scope and has not been separately verified in the running app.
- [x] ✅ Represent the actual goods offered by each real market stall, seller,
  quantity and price; do not create decorative goods to sell. The user confirms
  the shown goods, seller, price and quantities are correct.
- [x] ✅ Purchase an available item using the visitor's unlimited funds, update
  stall stock and account for the actual seller's proceeds. Feedback is now
  tied to the exact post-action offer state and disappears when that state
  changes; the user confirms that a market purchase works. A tabular offer,
  editable quantity, total, atomic multi-unit purchase and the shared red
  top-right close button are implemented; the user confirms the table, quantity
  controls and close button work, and confirms that a multi-unit purchase adds
  the exact quantity to the backpack and removes it from the stall, and the
  proceeds reach the correct seller's household.
- [ ] 🟡 Give selected items immediately with the Give button, in person and by
  telephone (D-618). The conversation stays open for additional gifts; successful
  transfers are saved and each thank-you is kept in the conversation transcript.
  After the greeting the resident requests one random item their household
  lacks and the visitor carries (D-619); unknown legacy product stock is not
  treated as absent. The user confirms repeated gifts, separate thank-yous and
  requests for a missing carried item and that a chosen work order waits until
  the conversation closes. Invalid quantities are blocked without a gift or
  thank-you; other gift failures remain to verify.
- [x] ✅ Offer three random unused follow-up lines in each conversation,
  with paired translated replies or a configured local-model reply (D-620).
  The user confirms selection, matching replies and no repeated choice within
  a conversation, closing after five exchanges or via Bye, and translations
  including immigrant replies in all languages. The user also confirms
  fallback to fixed replies when the local model is unavailable.
- [x] ✅ Protect a purchase against a changed or sold-out offer and prevent
  negative stock, overflow, duplicate items or lost money. The user confirms
  sold-out handling in the running app; engine and App checks cover stale
  offers, atomic failures, overflow and inventory identity.
- [x] ✅ Connect clicking a reachable stand to its purchase interface; show
  unavailable and closed markets accurately. Hit testing now considers multiple
  scene hits after the user reported a non-clickable stand; live verification
  now confirms reachable stands and goods open while distant stands do not,
  and that closed or empty markets are explained. The user also confirms a
  purchase works in an older save.
- [x] ✅ Show the backpack at bottom right only while it contains items;
  the user confirms that it appears when filled and disappears when empty.
- [x] ✅ Show localized item names and quantities and let the visitor select
  a quantity to give from an in-person or telephone conversation. The recipient
  thanks the visitor after a successful transfer. The user confirms the
  backpack and gift menu show correct names and quantities and that selecting
  a gift quantity works, including item names in all available languages.
- [x] ✅ Transfer a selected item to the actual recipient; the user confirms
  the selected quantity leaves the backpack and reaches the chosen person's
  household through both in-person and telephone conversations.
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
- [x] ✅ Verify all item types, multiple markets, empty backpacks, repeat clicks,
  seller departure and save/reload. The user confirms all goods available in
  the current game, multiple markets, repeat purchases after emptying the
  backpack and safe rejection when a seller leaves; backpack persistence was
  already confirmed. Engine tests also cover every named item kind.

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
  with that specific object for at least three seconds. Hands and sleeves reflect
  the visitor's selected skin and clothing colours. The user reports that
  interactions end almost immediately; the indoor input lock no longer cancels
  its own interaction and playground animations now last 3.2 seconds. A fence
  and extended ground replace the schoolyard's open blue edge, without a village
  view. All five devices, both perspectives and the surroundings still need
  running-app verification.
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
- [ ] ⬜ Check every language that is supported in the game, small and large windows, pause/speed changes,
  inaccessible targets and error messages.
- [ ] ⬜ Update the QA scenarios and mark individual checklist lines ✅ only
  after their actual behavior has been verified.
- [ ] ⬜ Mark the feature complete only when all requested interactions and
  the end-to-end checks above are complete; record any remaining blocker.

### Speurtocht and skill XP (D-625–D-645)

- [ ] 🟡 App test reorganization: the active SwiftPM test target is being
  consolidated under `App/Tests/APerfectLittleWorldTests/`, with `Application`
  and `Features/<area>` following the source tree. The 16 restored test files
  are included and their outdated fixtures and expectations were updated.
  The four original standalone checks are preserved separately under
  `App/Tests/Manual/` and are not part of the automated target; their current
  executability remains unverified. The combined automated suite passes
  233 tests; both baselines include the current measurement.
- [ ] 🟡 D-662/D-665: change daily hunt to ten quests with at most 60% find
  quests and six potential hiding places selected from the daily 30;
  include house interiors and random floors, limit finds outside the village
  and simultaneously visible in the forward Walk view, and visually combine
  the hunt panel and backpack/hunt buttons. The village boundary follows the
  existing wildlife-visibility rectangle (D-663); placement, not dynamic
  hiding, must enforce the viewpoint limit (D-664). Recheck the outdoor
  percentage when the boundary changes; relocate objects inside, or keep
  their quests while temporarily unavailable if no valid location exists
  (D-666/D-667). One shared background now encloses the hunt panel and both
  controls; the application builds, but running-app verification of this
  change remains open. Provisional generation targets ten quests with at most
  six finds and includes house-floor positions; it does not yet satisfy all
  placement and changing-boundary requirements.
- [ ] 🟡 Contract v43 adds an optional house floor and local interior position;
  interior rendering and reachable clicks feed the existing reward queue.
  Generation includes house floors; complete older-save compatibility and
  running-app verification remain open.
- [ ] ⬜ Implement and verify the 30-candidate/six-location selection, the
  quest-type and changing-village-boundary limits, safe relocation, and the
  placement-only two-object visibility limit for every Walk view. Existing
  outdoor clearance and route checks do not prove that visibility limit.
- [ ] 🟡 The generation-time work-order previews were moved out of the larger
  daily selection frame after a debug stack overflow. A 30-seed synthetic
  telephone-enabled probe and one real starter-map projection then completed.
  The starter layout can still provide fewer than six compatible locations;
  boundary-change handling, full reach and live play remain open.
- [ ] 🟡 Daily candidate selection now includes randomly ordered house-floor
  groups and the outdoor group before filling the remaining places, rather
  than letting numerous outdoor cells crowd house floors out of the daily 30.
  A temporary probe covered 100 synthetic starter seeds and ten actual starter
  SceneKit projections with telephone enabled: each produced ten quests and
  at least three finds, including indoor and outdoor objects. This does not
  establish interior reach or six mutually compatible locations.
- [ ] 🟡 The historical 136-test App measurement predates inclusion of the
  16 restored files. The current combined run includes them and passes all
  233 tests; see `test-coverage-baseline.md` for the instrumented measurement.
- [ ] 🟡 The four previously failing `VisitorOrderTests` used outdated
  expectations: market interruption now retains typed carried property,
  completed crafting cannot still have a reservation, and home orders can
  be previewed at dinner. The targeted suite passed after updating its
  fixtures and assertions; it also checks save/replay of carried market
  property and rejects a completed craft with an unsettled reservation.
  The then-current App suite passed (136 tests) and Persistence passed
  (24 tests); these are historical, not the current combined App result.
- [ ] 🟡 Immigration creation now checks ID exhaustion before constructing
  person and workplace IDs, rather than trapping before its existing atomic
  rollback check. Its boundary test checks three near-maximum values. An
  outdated dinner test now checks that a traveller away from home misses the
  meal (D-166) while keeping the route. The combined immigration, dinner and
  visitor-order suites passed (30 tests), and a separate app bundle built.
- [ ] 🔴 The complete optimized GameCore run finished without the earlier
  immigration crash, but failed: 22 of 575 tests, with 71 reported issues.
  Failures remain in the engine and risk soaks, farm construction, market,
  queen intervention, resident moves and work instructions, and school/work
  tests. These need individual investigation against current decisions; the
  results do not establish that the remaining behavior or expectations are
  correct.
- [ ] 🟡 The seed-42 farm-construction regression still fails: residents
  die from day 8 onward, an empty house later collapses, and a house upgrade
  remains in progress rather than a farm appearing by day 30. The simulation
  does not fail or end; the cause of the food and construction outcome still
  needs investigation against the decisions, not a weakened assertion.
- [ ] 🟡 Six distinct search shapes and their seven localizations are available
  for the six-find mix, but the current selection may find fewer than six
  compatible locations. The app builds and all localization files parse; the new
  shape has not been visually verified.

- [ ] 🟡 Walk hunt sidebar: the hunt and backpack controls now share their
  width and appearance; the open hunt panel fills the available map height
  above them. Daylight before the first generated day shows the next-sunrise
  message rather than the night-only message. The app builds; running-app visual
  verification remains open.

- [ ] 🟡 Implement D-643–D-645/D-665: provide and measure at least 30 distinct,
  practical candidate hiding places, select 30 daily and choose six, and fill
  search-location shortages with other playable daily tasks. The actual
  starter SceneKit projection returned 400, 401 and 399 candidate grid
  positions for seeds 0, 42 and 100. Daily generation now selects a seeded,
  group-balanced pool of up to 30 and up to six compatible placements. Temporary probes
  covered zero, one, two, three and five placements and all five rewards
  without a projection. With no projection, action reach is not established;
  fallback can repeat the school bell if other actions are insufficient.
  The potential locations are selected independently of the configurable
  daily quest count.
  Other layouts, visibility, actual reach and running-app play remain unverified.

- [x] ✅ Close the implementation-catalog TODOs and record the confirmed
  reward-pool, reward-quantity and do-action rules in the spec and decision log
  (D-635–D-637).
- [ ] 🟡 Resident and visitor XP progression, v40 progress snapshots and
  read-only find-reward previews are implemented. v41 persists a daily hunt
  state and exposes it in daylight snapshots. GameCore targets ten quests
  with normally at least three and at most six find quests and a seeded mix of find, resource-collect,
  school-bell, call, gift, go-home, work, outdoor chicken and numbered farm-animal quests. It grants each reward once. Generation uses a
  practical closed-bridge Walk projection installed just before sunrise;
  D-641 removes the formal completeness-proof prerequisite. A failed projection
  now falls back to existing non-search actions. The App has a restricted
  spawn selector; truly nearest starts and complete geometry remain unproven. Shared
  candidate search now uses a single bounded component search when possible;
  bridge-state transitions no longer discard closed-bridge hunt proof.
  Daily selection currently permits one outdoor item and one per house floor;
  this conservative strategy can yield fewer than six compatible positions.
  When placements are insufficient, eligible non-search actions fill the
  remaining slots where possible. Search descriptions must also have distinct localization keys.
  Search-object rendering, Walk hit testing, save and feedback are provisionally
  connected. Five distinct search-object shapes and their seven-language quest
  labels are installed for generation. The shared map separates walk-through scenery from placement
  exclusions, so foliage need not invalidate walk starts. Visibility/occlusion,
  complete geometry and interactive validation remain open. The App's restricted
  spawn grid is now enumerated by the same bounded GameCore component traversal
  used for placement routes. A temporary probe checked traversal against routes,
  ordering and fail-closed limits; this does not prove the finite grid is complete.
  The projection refreshes before 07:00 even across multi-minute ticks;
  a sunrise blocked on missing projection is retried during daylight when the
  App can install a new practical projection, including after reload and while
  paused. A shortage of both placements and available fallback actions, or an
  invalid ID allocator, can still block generation. The
  resident/visitor XP threshold formulas and both UI progress fractions now use
  shared helpers. The focused pencil-skill test and App release build pass.
  The existing App suite reported 135 passing tests and one storage-hinge test
  failing with eight assertions; no feature tests were added. Full and filtered
  GameCore test attempts still have variable failures; a baseline copy also
  failed, including one unconfirmed skill-level mismatch. An isolated probe
  covered five seeds, a 60× day boundary, save/reload and one-time find reward.
  Running-app verification remains open.
- [ ] 🟡 Visitor and resident skill progress bars with numeric levels are wired
  into Player settings and the Workers tab. The General-settings toggle is
  present and can be enabled. The snapshot-driven Walk button and panel are wired. Quest
  completion/reward settlement exists for find, gather, school-bell, call, gift,
  go-home, work, outdoor chicken and numbered farm-animal quests.
  The App has object rendering, Walk-only clicks, reward saving and localized
  feedback. An isolated probe covered generation, successful gather, actual
  bell animation completion, one-time rewards and controller save/reload.
  Existing gathering and school-bell regression suites pass. Temporary probes
  cover the new target selection, call/gift/home settlements and save/reload.
  Farm-scene animal numbers identify presentation slots, not simulated livestock.
  Temporary optimized-build probes covered 80 sunrise seeds, exact work and farm
  targets, one-time rewards and reload. The reproduced debug stack overflow in
  work-order dispatch and sunrise previews was addressed by splitting large
  stack frames; focused constrained-stack probes passed, but the separate
  MarketTests crash and running-app verification remain open (see above).
  The existing VisitorOrderTests suite reports four failing tests (nine issues);
  several failures also occur in its unchanged preview path and need investigation.
- [x] ✅ Add localized catalog entries for the setting, quest/button labels,
  daylight message, supported action text, completion feedback and reward
  quantity in all seven bundled languages. The setting and blocked-state labels
  are wired; running-app verification remains.
- [ ] 🟡 Verify exact save/reload, next-sunrise behavior and deterministic daily
  generation without overwriting existing saves. An isolated probe covered
  save/reload and a high-speed next sunrise; broader checks remain.
- [ ] 🟡 Reward popups use the earned item's icon and an exact-save FIFO queue;
  after each popup the quest is crossed out and the reward reaches the backpack.
  Quest icons identify their targets. Daily generation avoids repeating the
  visible search labels when an eligible alternative exists; identical labels
  remain possible when no alternative exists or a blocked day replaced history.
  Craft-first gift quests use the existing decoration recipes and practical
  workbench, skill and material/source availability (D-642); giving the item
  completes the quest. The practical placement retries using the search
  marker's footprint if the standard clearance cannot fit five; insufficient
  additional actions or an invalid ID allocator can still block generation.
  Temporary probes cover
  deterministic generation with three, four and five positions and shortages.
  Separate temporary probes exercised gathering, making and giving a missing
  decoration, reload and one-time settlement, plus the crafting daylight
  boundary. These do not validate actual travel or the running App.
  A temporary seed-42 probe covered blocked sunrise, insufficient placements,
  save/reload recovery, deterministic generation and seven daily transitions;
  it used a synthetic map, not the App's SceneKit projection. The integrated
  release app bundle builds and 33 existing crafting, gift-delivery and
  contract checks pass. A separate
  temporary engine probe covered FIFO rewards, delayed backpack delivery,
  save/reload, duplicate acknowledgements, daily reset and disabling the hunt.
  Live validation of the queue, icon layout and recovery remains open.
- [ ] ⬜ Build and manually check day/night, toggle timing, all quest types,
  reward delivery, map interactions and narrow/wide layouts; add tests and QA
  scenarios after running-window validation.
