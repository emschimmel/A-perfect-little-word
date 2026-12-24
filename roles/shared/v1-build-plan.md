# v1 build plan

## Progress

- 🟡 Weekly newspaper implementation (D-800–D-813): recorded in
  `roles/specs/weekly-newspaper.md`; the queen may also give. The user delegated the remaining
  operational details; these still need implementation and calibration.
  The
  request, publication days, 24-hour
  availability from 05:30, risk direction and free advertisements for
  tradeable goods, and a potentially late work start with proportional production
  are recorded; gathered objects retain their normal yield. Gifts are limited
  to acute need to keep the market necessary; households decide sceptically
  because gifts earn no money. Acute need, advertisement selection, travel and
  content generation need operational definition. Saved publication state
  captures the preceding week's events at 05:30 and expires the next day.
  Contract v70 projects a suitable event and Walk presents a preliminary
  localised newspaper, with event-specific humorous commentary in all
  supported languages and an event-related pictogram; the advertisements
  section explicitly says it is unavailable. An isolated diagnostic checked
  the 05:30 publication and expiry boundaries, save/reload, and recovery of
  an active issue from a pre-newspaper save without including later events.
  Running-app presentation, illustration and story quality remain unverified.
  Advertisement generation, resident and queen gifts, real travel, late-work
  settlement and risk/market calibration are not implemented. Existing
  contract checks include a failing resident-route assertion, reproduced in
  the earlier food-planning comparison copy; its cause remains unverified.

- 🟡 Beginner plant gathering (D-789): allow adults without farming skill to
  select plant gathering even without a village food shortage; require an adult
  study food buffer interpolated from two days at low risk to one day at high
  risk. Isolated candidate, buffer-boundary and actual study-choice checks and
  the GameCore build passed. Fixed-risk balance results are recorded below;
  running-app verification remains open. In a separate low-risk seed-101
  diagnostic through day 31, seven adult days had no morning job; examples
  had fewer than two plants or wild animals and no eligible non-food skill.
  Further work is needed to eliminate unintended non-pregnancy/non-feast
  missed days without guessing a replacement for D-393.

- 🟡 Balance benchmarks: all 15 fixed-risk runs reached their prescribed end
  day without a simulation failure or risk mismatch; the debug result tables
  and top 15 are updated. No run met every benchmark. The perfect-game batch
  was stopped after all 15 friendly runs failed during forecasting. The
  measurement omitted immigration language options; after configuring them in
  both live and forecast engines and checking a matching immigration arrival,
  both series were restarted. All 15 friendly runs completed; the best one
  by economic value is recorded in its template. The best of 14 completed
  queen runs is recorded in its template; the fifteenth was stopped. Both
  saves remain open. For
  the two perfect-game templates, the designer allows risk settings to change
  every two days as those templates specify; select the best run by household
  money plus the sale value of household stock, excluding buildings. The
  settings should be tuned during each run using earlier benchmark evidence.
  Correct the missed-work measurement to exclude actual adult lessons, while
  retaining genuinely unassigned days; do not change housing eligibility. The
  queen template contains the best verified result from the 14 completed runs,
  not a result from the stopped fifteenth run.
- 🟡 Rerun all three balance templates after the restaurant work: the isolated
  measurement and existing-table writers have passed short and fixture checks.
  All 15 fixed-risk runs completed without failure or risk mismatches and their
  existing tables were updated. None built a restaurant or earned restaurant
  income; investigate the construction and supply bottlenecks before calling
  the restaurant work complete. The previous perfect-game batch stopped after
  queen seed 201 (34,750, below the recorded best). The new fixed-risk batch
  against the current engine completed and updated the debug template; no
  scenario satisfied all applicable benchmarks. The new perfect-game batches
  were stopped at the user's request before either first seed completed. The
  user reports that mortality must not be highest at low risk; the debug
  template shows the highest mean mortality at low risk through day 30.
  D-799 additionally limits each low-risk run to at most one death through day
  60; seed 105 had three deaths by day 30, a serious defect. An isolated
  reproduction identified a food-planning chain: on day 25 three adults were
  assigned the same two plants; the hungry household's two gathered none. On
  day 26 the shortage forecast counted 26 potentially saleable food from the
  other household, but assigned both its adults to school and no food seller.
  The hungry household's teacher visited the market, which only offered its
  own household's wood. On day 27 the shortage was recognised but seller
  selection protected potential food workers instead of assigning a food
  seller; the only hunting place was taken by the other household and the
  hungry adults fell back to wood and stone. The three deaths recurred on day
  28. Fixing and validating the coupled scheduling and market failures remain
  open; this single-seed diagnosis does not establish a general balance result.
  A subsequent scheduling change yielded zero deaths through day 60 for this
  seed in an isolated run, but existing market and early-food-commute suites
  reported failures; their causes remain unverified and the fix is not accepted.
  Update a
  perfect-game template after each completed run only when its economic value
  exceeds the recorded best; rerun if the simulation changes.
- 🟡 Restaurant end-to-end diagnosis: an isolated low-risk run built and
  supplied restaurants only with experimental market, food-reserve and work
  changes; those changes are not in the game. Booked households then missed
  their restaurant meals despite an open, staffed restaurant with food: daytime
  activities and journeys left guests too little time to arrive together.
  A further trace showed a booked diner reassigned to restaurant work after
  school, making that household's original reservation impossible.
  Experimental return and departure changes alone did not produce successful
  meals. Excluding booked diners from later restaurant-worker assignment in
  the isolated experiment produced one paid meal on day 83; these combined
  experiments have not been adopted or validated as a complete fix.
  Resolve the full scheduling and supply chain before rerunning the templates
  against a corrected game.

- 🟡 Household-income measurement: the original `Geld verzameld` figures were
  queen income, not household income. The designer
  confirmed cumulative household income; measure it and household-produced stone
  before completing the three result templates. Instrumented replays match all
  15 fixed-risk runs and the winning friendly run; their income and stone
  figures are recorded, as are those of the best completed queen run.
  In high-risk seed 103,
  house 3 had 1,592 coins and wanted an upgrade on day 9, but had 18 of the 20
  wood needed; the same shortfall persisted at end of days 12, 15 and 18.
  The reason it did not obtain the missing wood remains unverified.

- 🟡 Perfect-game save names: D-790 approves exceptions to the 20-character
  limit for these two saves. The game list uses the village name as its save
  name; a safe, compatible creation and comparison path still needs verification.
- 🟡 Feast-interrupted bus reload: accept the existing zero-wait state when a
  bus remains stopped through a feast. A winning benchmark save exposed the
  load failure; isolated round-trip and running-app checks remain open.

- 🟡 First restaurant priority (D-788): prioritize the first restaurant among
  eligible workplace types once an adult has Cooking level 10, without changing
  study, survival or housing rules. An isolated priority check passed, and the
  GameCore and App packages build. Running-app verification remains open.
- 🟡 Restaurant after-school planning: include a planned school-day worker as a
  food carrier and keep their restaurant assignment when they return home for
  pickup. A teacher changing to restaurant work keeps the earned food wage.
  Isolated checks cover pickup, meal service, household income, the teacher wage,
  save/reload during the return from school, an ordinary home return, and
  a reservation removed before arrival.
  GameCore builds and existing restaurant planning/transport checks pass. The
  separate feast boundary test exits with signal 10 on the normal test stack;
  running-app behavior remains open.
- 🟡 After-school household gathering (D-792): adults can shop for needed
  household goods or gather food and needed construction materials after
  school, with the existing risk-dependent adult food buffer and dinner
  deadline. Isolated checks cover risk, shopping, gathering, capacity,
  insufficient time, children, save/reload and teacher food wages.
  Running-app verification remains open.
- 🟡 Additional restaurant construction: the D-794 demand measure counts
  affordable households and detects insufficient tables, including before the
  first restaurant. The first restaurant still requires a qualified adult.
  Fullness requires actual restaurant work, not an earlier school-day shift,
  and blocked qualified workers are recorded. D-796/D-797 permit multiple
  restaurants with travel-based selection and home fallback for an unclear tie.
  Isolated checks cover two simultaneous plans and meals, save/reload, demand,
  occupancy and school-day staff. Running-app verification remains open; the
  full workplace-capacity suite exited with signal 10.
- 🟡 Autonomous cooking-study choice (D-791/D-795): the designer has chosen
  equal comparison with other suitable studies by skill and seeded tie-break.
  Eligible adults can choose Cooking and the village-wide single food-learner
  limit is removed. Isolated multiple-household and save/reload checks pass;
  household tradeoffs and running-app behavior need further verification.

- 🟡 Food access and feast forecast: market sellers waiting at home for a
  planned bus departure no longer have their offer cancelled as a failed
  journey; closing and genuinely failed departures still end the offer.
  The D-785 first-farm forecast excludes food production on feast days while
  retaining food consumption. In an isolated low-risk seed 101 reproduction,
  residents bought food from each other and both previously starving residents
  survived through day 23. Temporary checks cover departure, closing, reload
  and forecast boundaries; GameCore and App packages build. A fresh 15-village
  run is recorded in the balance template: none meets every benchmark.
  Running-app behavior and market-food accessibility estimates remain
  unverified. Housing and pregnancy eligibility are unchanged.

- 🟡 Farm bus stops (D-787): plant and animal farms use the existing stop
  placement and synchronization path, including existing farms in saved
  games. Contract v69 and the mock reflect the additional stop targets.
  No tests or running-app checks have been performed for this change.

- 🟡 Farm forecasting and two-bus service (D-785/D-786): implemented household
  production history, risk-dependent farm forecasting, beginner farm work and
  two independently saved buses, with planned departures for ordinary
  commutes. Temporary focused checks cover food history, forecast interpolation,
  beginner selection, old saves, both vehicles' stop intervals and passenger
  separation. The full balance rerun is recorded in the template. Special-purpose journeys
  still include direct walking paths outside the ordinary bus planner;
  end-to-end travel and running-app verification remain open. Long rounds
  cannot guarantee 30-minute intervals with two buses.

- 🟡 Balance and market-bus follow-up (D-782–D-784): pregnancy scaling,
  market stops, ordinary-journey bus comparison and experimental housing
  and urgent-farm priority are implemented. The child-desire trigger uses a
  full house with an eligible adult couple and is not final. Special-order
  journeys that bypass the ordinary planner have not yet been integrated.
  The D-785/D-786 rerun filled the 15-run template and ranking: no run meets
  every criterion. Birth thresholds pass in 4/5, 2/5 and 1/5; survival
  thresholds in 2/5, 4/5 and 5/5 (different deadlines); farm thresholds in
  0/5, 1/5 and 0/5. No self-built-home criterion passes. Every run reached its
  endpoint without simulation failure or a household-risk mismatch. By day 60,
  resident bus boardings total 102, 85 and 59 across the five low, medium
  and high runs respectively. All 11 recorded deaths were starvation.
  Temporary bus and farm checks and GameCore/App builds passed. A legacy bus
  test exited with signal 10 on the normal test stack; running-app verification
  remains open.

- 🟡 Previous balance template measurement (23 December 2026, before D-782–D-784): recorded 15 seeded
  runs in `gama-balance-debug-template.md`, with new houses given the selected
  household risk at creation in an isolated test copy. All survival targets
  passed; no run met every template condition. The live engine still defaults
  newly constructed houses to risk 0. A repeated run also recorded adult days
  without work, including adults without an assignment. The template's farm
  and self-built-home criteria are reported as requested; they do not amend
  the separately recorded design decisions.

- 🟡 Historical balance and bus investigation, before D-782–D-784: with matching general/household risk and
  a friendly queen, conditional daily pregnancy chances are 20%, 32.45% and
  100% at levels 0, 3 and 6. The starter-house work planner explicitly
  suppresses food-risk effects until expansion. Full starter houses have no
  birth slot until level 3, and midday samples in high-risk seeds 101–103
  found no free slots in all 60 house-days per seed through day 30.
  Construction-priority comparison and calibration remain open; the samples
  do not prove every cause of delayed expansion.
  In a separate day-1 probe, starter home-to-school/workplace walks were
  0.71–4.54 game minutes; the current bus planner rejects routes of at most
  eight minutes, so these trips cannot use the bus. Longer routes and
  running-app behavior remain unverified. No game rules were changed.

- 🟡 Newly adult moving food (D-781): implementation in progress. Transfer 100
  food from the old household on the first move, or wait when unavailable;
  verification and running-app acceptance remain open.

- 🟡 Balance follow-up (D-778–D-780): the shared skill curve and proportional
  work XP, farm-food ownership, food-output comparison and concurrent projects
  have implementation changes in progress. The snapshot contract is v66.
  Complete validation of saved skills/projects and household-owned farm food;
  the general comparison of non-emergency construction needs remains open.
  The latest 15-village rerun meets neither the full benchmark nor the
  three-day farm target in any village. Birth targets passed in 5/5, 5/5 and
  1/5 low-, medium- and high-risk villages; survival targets in 3/5, 5/5 and
  5/5. Two low-risk villages completed two buildings and two had a child
  grow up and move into a newly built house; no medium- or high-risk village
  met the latter condition. No risk-setting mismatch was reported in this
  rerun. The 109 selected construction, workplace, farm-stock, skill, school
  and contract checks pass. Further balancing, complete migration validation
  and running-app verification remain open.

- 🟡 Day-50 mortality and day-60 population: reran the same seeds, extending
  medium- and high-risk villages through day 60. In seed order 101–105,
  deaths through day 50 were low `0, 0, 1, 0, 0`, medium `0, 0, 0, 0, 0`
  and high `0, 0, 0, 0, 0`. Living children/adults at the end of day 60:
  low `1/5, 0/6, 2/4, 1/5, 0/6`;
  medium `0/6, 0/6, 1/5, 2/6, 1/5`;
  high `0/5, 3/3, 0/6, 0/6, 2/4`. Medium seed 104 and high seed 105
  reported a household risk-setting mismatch during the extended simulation;
  their population counts therefore require cautious interpretation.
  Low-risk seed 103: Iris moved into an empty house on day 48 with no food or
  money (D-427 Q12) and died after four missed meals on day 49. At both morning
  assignments the village-wide shortage check counted food offered by other
  households without checking whether she could pay; with no food-work skill,
  she therefore had no eligible autonomous work candidate. Her old household
  and another household had food available. This violates the D-773 survival
  benchmark; the work-selection/food-access issue remains open.
  A further day-60 event trace found eight born children who moved after
  becoming adults: five moved into newly built houses and three into existing
  houses. Of the five, low seed 103's Iris and high seed 105's Bram died of
  starvation by day 60. Medium seed 104 and high seed 105 had the risk-setting
  mismatch noted above; these extended-run outcomes are not clean benchmarks.

- 🟡 Pregnancy chance (D-777): implemented a 20% daily base chance for
  eligible households, preserving risk and queen modifiers and the chance cap.
  Birth consideration and pregnancy tests pass. Further balance calibration
  and running-app verification remain open.

- 🟡 Farm production (D-776): implemented a full-day base of 70 food at
  farming skill 1 and farm level 1, with the growth factor and crafting
  unchanged. Production-formula and affected farm-stock tests pass. Further
  balance calibration and running-app verification remain open.

- 🟡 Balance and travel (D-773): the new per-village benchmarks are decided;
  15 new villages were simulated in parallel at seeds 101–105 per risk.
  None met all conditions: no village had a full-time farmer by day 20 or a
  child grown up and moved into a newly built house by its deadline, and no
  low-risk village completed two buildings by day 60. Births/deaths through
  their respective deadlines, in seed order 101–105:
  low `1/0, 0/3, 0/2, 0/2, 1/0`;
  medium `1/0, 0/3, 0/2, 0/2, 2/0`;
  high `1/0, 0/0, 0/0, 0/2, 1/0`.
  Repeating the same 15 seeds with D-774 gives births/deaths:
  low `1/0, 1/0, 2/1, 1/0, 1/1`;
  medium `1/0, 2/0, 1/3, 1/0, 2/3`;
  high `1/0, 1/0, 1/0, 2/0, 1/0`. One low-risk village completed
  two buildings by day 60, and one medium-risk village completed three by
  day 50. All 15 still fail: none had a full-time farmer by day 20 or the
  required adult child in a newly built home by its deadline.
  D-775 replaces the full-time requirement with three days of actual work at
  one newly built farm by day 20. The 15 villages were rerun: none met this
  farm requirement or all balance conditions; the birth, survival and building
  results above were unchanged. These results predate D-776/D-777. Calibration
  remains open. After both changes, the 15-village rerun still had no village
  meet the farm, independent-home or complete benchmark; low/medium/high birth
  targets passed in 5/5, 2/5 and 1/5 villages, and survival in 3/5, 3/5 and 5/5.
  No low-risk village built two buildings by day 60; low-risk seed 103 worsened
  from one to three deaths and from two new buildings to none.
  The benchmark flags a new household whose risk differs at the end of the
  atomic midnight transition; applying the selected risk inside that
  transition is not yet possible through the settings API. No new houses
  were built in the original baseline.
  Calibration, Knetterveen immigrant work and school investigation, and
  their verification remain open. Before D-774, in a copy of the day-35
  Knetterveen save, walking
  from Sloffen Villa to the school takes 47.89 game minutes and to the masonry
  workplace 69.84; its early-departure work window is 60 minutes. The longest
  measured route between saved houses and workplaces takes 73.55 minutes; this
  does not measure every map cell. Hobbit Hol wants an upgrade but is short
  nine wood. The saved bus legs total 76.55 minutes plus four 24-minute stops.
  The new travel timings and remaining visual verification are listed below.

- 🟡 Clock and travel (D-774): 15 real minutes per day at 1× and faster
  movement are implemented, including legacy in-progress bus timings. On the
  copied Knetterveen save, all 305 measured village points are connected and
  the longest route takes 17.03 game minutes; the next bus round takes 39.66
  game minutes including its four stops, with departures each hour. Legacy
  bus-round continuation and App clock/persistence regressions pass;
  interactive Walk animation and app-level save/reload verification remain open.

- ✅ Distinguish plant gathering from farm work: workers collecting wild edible
  plants now report `gatheringPlants`; farm-building workers remain `farming`.
  This clarifies food work in villages without farms; snapshot contract is v64
  and existing v63 farm-activity values still decode. Focused contract tests and
  App map integration tests pass; running-app verification remains open.

- 🟡 Current integration verification: focused GameCore restaurant/feast tests
  (9), GameCore road tests (29), App bridge/portal and geometry tests (14), map
  tests (13), and focused castle, feast, preference and localization tests pass.
  The full App suite passes 258/260; `BuildingInteriorTests.nightLightsAndWindows`
  has nil exterior-window `NSColor` casts, and
  `WalkConversationSourceTests.sourceSpecificPresenceAndSceneContext` fails its
  classroom-context expectation. The full GameCore suite terminated with signal
  10 and reported two `QueenWorkChoiceInvestigationTests` market-choice
  expectation failures. No app bundle is present and no running-app acceptance
  has been performed.

- 🟡 Map bug fixes: the user reports that the moat looks laid on the map rather
  than dug into it and that castle entry still fails. The bridge has been
  widened, the entrance approach adjusted, and moat water lowered into a
  ground opening with its bank lever moved outside the water. The castle-side
  lever and its hit target were moved away from the entrance after the user
  reported door clicks activating the lever instead. Automatic bridge closing
  remains timed by the engine; manual closing is not implemented because safe
  occupancy tracking is unresolved. The reported apparently permanent opening
  still needs reproduction. Interactive
  verification remains open. The App package builds and the focused bridge,
  portal and map suites pass. Earlier work removed bridge-lever controls from
  Walk collision, aligned parked-bus yaw with its road approach, and enlarged
  the castle entrance hit target. Closed-bridge retreat is enabled only when
  the bridge closes with the visitor on the deck; entry from either bank remains
  blocked. Running-app visual acceptance remains open.

- 🟡 Meadow clicks: D-771/D-772 connect the farms menu and map to a
  cow-farm-style pasture/stable overview and Walk entry. Walk horse clicks
  open the horse menu above the modal scrim; petting and brushing animate,
  and mounting from the interior uses a safe outdoor position. Returning,
  waiting and mounted horses are excluded from the meadow view. The entry and
  complete interaction flow remain unverified in the running app and in the
  user's saved village; do not treat prior new-game probes as acceptance.

- 🟡 Localization keys: migrating the existing catalog and lookup call sites to
  stable, contextual dotted `lowerCamelCase` keys (maximum 25 characters).
  Keys describe purpose and UI location, not current wording; shared actions use
  a common namespace, distinct contexts get distinct keys, and complete
  sentences use placeholders rather than translated fragments. The
  AppLocalization skill is updated in both `.github` and `.opencode`; locale
  catalogs and lookups are largely migrated across all seven languages, with
  compatibility mappings for existing lookups. Fourteen legacy catalog keys
  still lack a safely established context; legacy slug-based lookup remains
  for compatibility and needs removal after remaining uses are resolved.
  Focused localization checks pass.

- 🟡 Hotel (D-765–D-770): added a permanent road-connected hotel to new and
  migrated villages; hotel booking, room access, checkout, snapshot state,
  receptionist/room scenes and chair seating are integrated. Bed sleep uses a
  temporary 60× controller clock and normal engine ticks to reach 07:00 even
  when paused, then restores the selected clock settings. If a safe site cannot
  be found, loading is refused without saving the migrated world. The general
  GameCore contract/engine suites pass (37 tests), and the App suite compiles;
  the user confirmed the sleep timing and 10:00 hallway placement but reported
  poor staff figures, missing windows and stairs, bare lounge and rooms, overly
  wide spaces, unmarked doors, no visible sleeping figure, no checkout
  animation, an exterior unlike the houses and a missing buildings-list entry.
  A hotel entry and house-style map/list overview with inaccessible rooms
  darkened are now present. Hotel visuals, village-facing windows, sleeping
  figure and checkout presentation have been revised. Hotel stairs now reuse
  the house/school staircase with a side placement, direction arrow and a
  recessed downward opening; Walk ceilings share the house/school helper.
  The outside control navigates through the required hotel locations. The
  upper-floor front has window openings and real-village window rendering, but
  the user's missing-window report remains visually unverified. The App package
  builds; renewed running-app visual and interaction acceptance remains open.
  Hotel map-overview stairs now switch floors, and the overview no longer cuts
  the Walk-only descending stair opening into its floor; verification is open.

- 🟡 Multiplayer: recorded the user-requested LAN multiplayer baseline in
  `roles/specs/multiplayer.md` and D-764. No network or synchronization code is
  implemented; authority, clock, train travel, shared hotel sleep and recovery
  decisions remain open.

- 🟡 Bus service and feast interruption: migration, resident trip phases,
  next-safe-stop disembarkation, on-foot continuation and impossible-route
  cancellation/event handling are wired in GameCore. Old-save migration safety,
  edge-case journeys, save/reload and running-app behavior remain open; there
  are no focused bus/feast regression tests in the current test suite.

- 🟡 Restaurant planning and service: after-school staff, saved household stock,
  donor/carrier planning, FIFO settlement, guest journeys, cancellation and
  return handling are connected to the day loop. Focused tests pass for scarce
  food with multiple employees, carrier failure and recovery, midnight return
  after reload, and meal settlement. Full end-to-end and running-app service
  acceptance remain open.

- 🟡 Feast state and presentation: saved stall/meal transactions, day-loop
  settlement, queen/jester positions, event, v63 snapshot, localized event
  strings, stalls, decorations and synthesized local music are implemented.
  Focused tests pass for shortages, unaffordable meals, duplicate purchase
  prevention, saved meal settlement across day boundaries, stall/queen/jester
  scene presentation and the feast event in all bundled languages. Goods-sale
  shortage behavior, audio playback and running-app acceptance remain open.
  A full GameCore suite/100-day verification is not successful: the current
  full suite exits with signal 10, and earlier 100-day runs had failures.

- 🟡 Restaurant layout: two downstairs tables, level-10/15 terrace tables,
  level-20 upper-floor table, stairs and floor navigation are now represented
  in the workplace interior and map façade. Focused tests pass for the level-10
  terrace and level-20 floor/stairs; restaurant-specific visual acceptance in
  the running app remains open.

- 🟡 Walk movement speed (D-798): outdoor visitor and mounted movement are
  halved; enclosed indoor translation is unchanged and the walking gait is
  slower while running or paused. Resident movement and risk balance are
  unchanged. Running-app verification remains open.
- 🟡 Horse riding (D-723/D-798): the Walk Around horse menu, mount/dismount,
  movement, blocked world clicks, jump/collision behavior, 15-second wait and
  return-to-meadow route are implemented. Scene refreshes preserve the active,
  waiting or returning horse and retain mounted collision dimensions. Map
  selection is wired to a pasture/stable view; D-771 removes direct riding
  from this view and connects a cow-farm-style Walk interior and outside ride
  start. Map hit testing now searches past
  filtered seasonal decorations instead of stopping at the nearest geometry;
  a standalone SceneKit hit-test probe confirms that case.
  Existing focused App tests cover
  scene-refresh continuity, obstacle routing, collision and jump height.
  The ridden horse now faces forward; the outdoor model is rounded, and
  petting/brush interactions use the visible visitor arm with a brush.
  Return uses real time even when paused, routes through a pasture opening and
  retries/logs an unavailable route. These changes, the reported meadow-click
  failure, winter slipping and running-app acceptance remain to be verified
  interactively.

- 🟡 Walk start regression: square-corner lamps obstructed all four integer
  square centres, so the placement projection returned `spawnSetIncomplete`
  and Walk immediately returned to the map. The projection now finds a clear
  road cell with a collision-free connection to the square, and logs failures.
  The user confirms that Walk works again in the running app. After the later
  sidewalk-position change, the placement checks still find safe starts; the
  regression checks now use the current square bounds. Interactive validation
  of the new layout remains open.

- 🟡 Bus appearance and parking: the user reports an implausible bus, invisible
  driver and passengers, and parking partly in grass. The body now has window
  openings and transparent glass, with occupants at window height. The station
  parking surface is road-coloured, its shelter is outside the parking bay,
  and the bus rests at road height. During a visitor ride, the camera now stays
  inside the bus, follows its heading while preserving mouse/turn look-around,
  and keeps the model visible; the six modeled passenger seats are filled in
  stable order. `MapSceneTests` (13) pass; running-app visual verification
  remains open. Keeping the moving bus entirely on the carriageway remains
  unresolved with the road-layout work below.

- 🔴 Highest priority, excessive road width (D-744): new villages now use
  two-cell starter streets instead of widening all nearby streets together.
  Bus-station road extensions and immigration additions reject new filled
  3×3 road blocks. New bus stations are placed at a two-lane road end, with
  their paved parking aligned to the lanes. Sidewalks are positioned at road
  edges instead of road-cell centres. A 3×3 check alone does not prove the requested width
  limit for every shape, junction or bus parking surface; rendering, sidewalks,
  vehicle clearance and long-term growth still need correction and validation.
  Existing saves are not deleted or migrated for this correction. D-671/D-739
  retain a two-house-width carriageway plus sidewalks; D-744 no longer requires
  compatibility with old saves for this correction. The current widened
  layout in older saves merges closely spaced streets; a starter-village probe
  showed a continuous eleven-cell-wide paved block. D-739 also requires the bus and
  carriage to stay entirely off sidewalks and their fixtures. Road geometry,
  vehicle paths remain open; no saved roads have been changed. A starter-village probe confirms that an existing
  bus route in the old layout crosses the light-coloured village square.
  New villages have a connected ring road separated from the square, so the
  grid-planned bus route goes around it. Full vehicle clearance at turns and
  the D-741 connecting-road behavior for other layouts remain open.
  A temporary GameCore probe found a grid detour for 100 starter seeds, but
  did not establish vehicle clearance or existing-save safety.
  Focused App road tests now pass: 8 `RoadVisualTests` and 1 road/square depth
  test. The GameCore Road filter passes all 29 tests, including construction at
  a reachable frontage site. These tests do not establish vehicle clearance in
  the running app. A temporary 100-seed check found no
  filled 3×3 road blocks or engine failures during the first 120 minutes.
  The starter-layout checks now reflect the separated square and connected
  roads. Vehicle routes cannot cut diagonally across missing road cells.

- 🟡 D-742 village centre: new villages start with a 6 × 6 square, buildings
  around it, four footpaths and a two-cell road behind the buildings. Square
  and paths are separate from vehicle roads in contract v62. Growth after
  every 10 additional houses, safely relocating obstructions, and running-app
  verification remain open. Temporary checks cover 100 new seeds, bus routing,
  snapshot/save round trips, one simulated day and Walk placement. No existing
  save is relaid out.

- 🟡 D-743 castle spacing: new villages place the square and buildings beyond
  the five-tile buffer, with one carriage approach through it. New building,
  immigration, meadow, gatherable and bus-extension placement reserve that
  buffer. Existing saves are not relaid out; running-app verification remains
  open.

- ✅ Release v1.0.0 player descriptions: integrated horses, bus travel,
  restaurants and the seasonal feast into the relevant sections of
  `releases/v1.0.0/README.md` and `Speluitleg.md`. Both distinguish the intended
  game from features still in development. The player guide now uses
  accessible examples for animals, horse riding, the bus and the queen's
  carriage; it identifies restaurants and the feast as unfinished.

- ✅ Documentation consistency: updated the main README, glossary and
  relevant gameplay specs for Cooking, the restaurant and feast rules, horse
  riding and bus status. The duplicated D-719–D-726 decision
  IDs are documented by topic; their existing identifiers remain in place.
  The designer brief now has one current open-decision list and a concise role
  intro; all 748 decision-log rows remain unchanged, with D-345 and D-719–D-726
  marked as historical duplicate identifiers.

- 🟡 Bus stops: D-725 (bus)
  confirms a separate stop for every house and school, a 24-game-minute stop
  wait, and the next whole-hour departure after an overlong round. D-726
  requires road extension when an existing save has no suitable connected
  station site; migration must preserve its existing journeys. GameCore now
  saves the station, individual stops and nearest-next road service, including
  movement, 24-minute stop waits and the next hourly departure. Old saves are
  backed up before the migrated state is saved; a temporary probe checked a crowded-village road
  extension and preservation of an active journey. The map shows the station,
  stops and moving bus. Contract v58 adds a saved visitor bus action. Walk Around
  now has a stop picker, route, countdown, boarding and disembarkation;
  running-app verification and autonomous resident travel remain open. D-727
  requires waiting and destination to survive reload, and D-728
  compares the complete walk/wait/bus time with walking. D-729 keeps a removed
  house stop through the active round. D-730 cancels the player's wait if the
  chosen destination stop disappears; D-731 handles a removed destination
  after boarding, and D-732 cancels a wait at a removed origin. Running-app
  checks have not been performed. D-737 specifies cancellation, notification
  and continuation on foot if a queued telephone work instruction is no longer
  executable at the next stop. D-738 applies the player's stop-removal rules
  to residents. Existing breakfast and 100-day birth assertions also fail
  without the bus service; they are not resolved here.
  Resident route planning, saved journey state, queued-instruction handling and
  v60 passenger presentation are partially implemented. `send()` selects a
  `residentBusPlan` for workplace journeys when it is faster than walking and
  sets the approaching bus trip; school reachability in job assignment accepts
  a bus plan as fallback when no walking route fits. Existing bus-travel code
  already handles missed buses, removed stops, waiting/riding/walking phases,
  queued instruction cancellation with `busInstructionFailed` notification and
  save/load via Codable fields.   D-726 also parks
  the bus service (no bus runs). GameCore and App SwiftPM builds were reported
  passing after these changes. Subsequent temporary probes exercised bus
  planning and a saved-state round trip, but running-app verification is open.
  Work/school assignment has additional bus-aware outward and return planning;
  construction and accessibility checks now also consider bus trips and
  return deadlines. The same three existing construction checks fail, with
  four issues, before and after that change on a source copy; no new
  end-to-end construction bus journey has yet been verified.
  Market closing and selection have additional bus-aware planning. On a
  source copy after the stack split, all 68 market checks ran without SIGBUS;
  six tests reported 11 issues, including seller travel and settlement.
  Final verification after the current integration remains open.
  Complete assignment
  timing, D-729-D-732/D-738 edge cases, contract/passenger presentation checks
  and app validation remain open.
  The current feast transition continues the bus to its next stop, retargets
  riders to disembark, and attempts the original destination on foot; an
  impossible continuation clears the trip/job and emits `busJourneyFailed`.
  The no-future-round case follows the same D-746 walking-or-abandon rule.
  This code has not had a dedicated bus/feast regression run.
  A temporary probe confirmed a failed queued home instruction is cleared even
  when the original destination has no walking route.
  Removed-stop and station boarding/disembarkation changes passed temporary
  probes, but have not been accepted in the running app.

- 🟡 Cooking skill: D-733/D-735 add Cooking to contract v59 and let
  children learn it automatically, including from an unknown starting skill,
  or through a school instruction. Existing school XP and skill limits apply.
  The school classroom, skill icon and seven translations are implemented;
  D-736 adds 1 XP for a randomly selected adult present at each served home
  dinner, including later meals for returning residents; simultaneous arrivals
  share a meal. A temporary probe checked XP, save/reload and deferred meals;
  the existing household dinner checks and App SwiftPM build pass. Running-app
  validation remains open. Restaurants are separate     work. Four school/workday checks now pass after making their food and
  reachable-location fixtures explicit and avoiding unaffordable accessibility
  searches. The full WorkDayTests suite still has three failing scenarios;
  four ConstructionTests scenarios also fail, and small-stack behavior when
  construction is affordable remains unresolved.

- 🟡 Investigate the reported long-running game's farming workplace, frequent
  resting and slow childhood, and households not starting upgrades despite
  high risk and apparent resources. A copy of Mopperwijk at day 71 08:12
  shows Odin gathering plants, which displays as farming but has no workplace.
  Daan's house has 17 food for a household needing 25 per day, below the
  D-414 school threshold. Zora's school is more than 30 minutes from home
  even on an unobstructed all-road route at the D-595 speed, so the existing
  morning eligibility check excludes her. D-719 now specifies earlier
  household-wide breakfasts no earlier than 05:30, plus seeking appropriate
  new buildings if destinations remain unreachable. D-720 limits early
  work/school planning to the affected households; D-721 lets an active
  project finish before starting an additional school or workplace; D-722
  locates it as close as possible to the first household concerned. D-723
  preserves existing food, housing and work priorities.
  GameCore now considers an additional school or workplace after existing
  construction priorities, using a reachable road-frontage site nearest the
  first affected household. D-431 food production now takes priority across
  households when reachable market food does not cover the village shortfall;
  D-719/D-720 schedule one early shared breakfast and 06:00 travel for a food
  worker or market seller who otherwise cannot arrive on time. D-763 resolves
  starter capacity by allowing beginner food work at effective skill 1, with
  skill gained only through actual work experience and no automatic workplace.
  Seed-42 regressions cover the meal/save-reload path, sellers reaching the
  market before 07:00 without premature trading, and 30-day survival with
  additional food-skill growth. Early planning for other work and school
  destinations and running-app verification remain open. Nora's iron office is also more than
  30 minutes from her house even on an unobstructed all-road route, so the
  ordinary work candidate rejects it. The level-3 high-risk
  house has no bricks for its next builder upgrade. These observations do not
  establish every earlier or other-game cause.
- 🟡 D-716: a resident construction instruction can now start an affordable
  house upgrade when no other project is active. A local probe checked option
  preview, payment, contention and world encode/decode; the existing order
  validation check passes. Running-app confirmation and regression tests remain.
- ⬜ Implement D-717's seven-luxury-item house upgrades and its project
  interaction. Carry surplus additions forward and stop counting items removed
  before contributing to an upgrade. Numerical D-80 birth/risk effects remain
  undecided. Existing saves and acquisition/removal need careful handling.

- 🟡 Houses tab crash: corrected the adult-women count passed to the localized
  birth-details text, whose translations expect a string rather than an integer.
  Ten focused presentation tests pass, including the count in all supported
  languages; running-app confirmation remains open.

- 🟡 Behavior-neutral cross-package refactor:
  - ✅ Visitor gathering: extracted inventory-ID and existing-world-ID checks
    without changing their order; a characterization test fixes ID-error
    precedence and atomicity against the pre-extraction implementation.
  - ✅ Accepted visitor gift and house-storage transfers share their nonempty,
    unique selection check; a pre-extraction characterization records their
    different game-over/error precedence and atomic rollback. Twenty-three
    focused visitor tests pass after extraction. Other visitor selection
    flows remain unchanged.
  - 🟡 Accepted gathering, market purchase and house withdrawal share their
    identical available-ID-range check; item construction, event allocation,
    overflow errors and mutation order remain local. Pre-extraction tests
    cover the one-ID and two-ID boundary and withdrawal error precedence;
    36 focused visitor, fruit and scavenger tests pass after extraction.
  - 🟡 Accepted scavenger reward settlement shares the visitor item-ID check;
    reward type, queue ordering and inventory disjointness remain local.
    A pre-extraction characterization covers invalid and duplicate reward IDs,
    wrong item types, inventory collisions and atomic rejection; 24 focused
    scavenger and visitor tests pass after extraction.
  - 🟡 Gathering and scavenger allocation share their identical common world-ID
    collection; scavenger-specific stable, inventory and reserved crafting
    IDs remain separately checked. Pre-extraction tests cover invalid IDs
    from common and scavenger-only sources and atomic rejection; 42 focused
    visitor, fruit and scavenger tests pass after extraction.
  - ✅ Resident gathering instructions now reuse the existing identical plan
    application helper. Gathering and crafting share resident, pregnancy and
    household validation; a pre-extraction characterization fixes failure
    ordering and preview atomicity. Focused interruption and preview checks pass.
  - 🟡 Divine gathering and craft share the identical ID ordering, absolute
    minute calculation and journey step. Focused checks cover competing
    gatherers, the gathering cutoff and late unit, craft cutoff and shortage,
    and partial journey progress across reload. The duplicate gathering
    work-start and late-arrival state update is now shared within that flow;
    five focused tests pass after extraction, but its separate arrival branch
    remains without dedicated boundary coverage.
    The accepted school-order travel now also uses that ordering and journey
    step; pre-extraction tests cover multi-edge progress, blocked travel,
    returning home and JSON reload. Seven focused school and divine tests pass.
    School attendance and settlement remain local; other divine flows remain
    unchanged. The broader WorkDay suite
    has six failing tests (12 issues); the same failures reproduce with the
    original school travel loop.
  - 🟡 Persistence timestamp, paths and row accessors are now wired to the
    extracted helpers; migration separation already existed in the working
    tree. All backup prefix literals use `GameStorePaths.backupPrefix(for:)`,
    and the remaining checkpoint/recovery row parsing uses `SQLiteRow`
    typed accessors without changing schema, save format or transaction
    behaviour. Legacy saves and game-over backups share summary metadata
    reading while retaining their different terminal-flag semantics and
    errors; a pre-extraction characterization covers those distinctions.
    Latest-backup lookup and recovery share their existing filename filtering
    and sorting without sharing recovery's database validation; all 27
    Persistence tests pass. Verification with a copied real legacy save
    remains open.
  - 🟡 App gathering and crafting share the identical sleeve and hand geometry;
    accepted outdoor gathering also shares its horizontal reach check between
    initial selection and continuation, without changing coordinate conversion.
    A pre-extraction SceneKit test covers the reach boundary, height and a
    translated root; 11 focused gathering and interaction tests pass.
    Running-app verification of the refactor remains open.
    House cat display shares its fallback lookup, and repeated availability
    and yes/no localization keys use shared presentation helpers, including
    the reviewed detail and village tables. Thirteen focused detail and
    event-presentation tests pass in a fresh SwiftPM scratch build; the
    ordinary build graph omitted newly added GameCore helper files.
    Running-app visual verification remains open.
  - 🟡 SceneKit presentation deduplication: `SceneKitPresentationSupport` now
    centralizes node removal, node/scene pause, the identity-based node
    replacement used by crafting hands, and local bounds/camera-distance
    checks. `WalkPresentationState` holds small Equatable rebuild inputs for
    crafting, carriage, window-village and coop replay presentations next to
    the existing `WalkSceneFingerprint`; map and interior controllers use the
    shared pause helper. No gameplay rules moved. SwiftPM App build and focused
    SceneKit, crafting, carriage, coop, map and interior suites pass;
    running-app visual regression remains user-validated.
  - ✅ Full App run: 245 tests in 52 suites pass in two consecutive runs.
    Road presentation tests now sample the current 0.39-wide sidewalks
    (`sidewalkOffset`) instead of the pre-widening 0.435 edge, and the square
    depth test expects no road/square overlap now that `roadSurfaceWidth` is
    1.0 while still checking the depth ordering. The house-storage hinge
    animation now applies its final model angles synchronously in an implicit
    0.35 s SceneKit transaction instead of driving them from a timer/task, so
    it cannot be starved under a concurrent test suite; the running-app visual
    check of the door motion remains user-validated.
  - ⬜ Share visitor crafting validation and allocation only after the relevant
    current crafting behavior is accepted and its failure cases are covered.
  - 🟡 Resident instruction APIs (preview/execute): added
    `ResidentInstructionSupport.residentInstructionPreviewCopy()` and
    `residentWorkInstructionPerson(_:)` (resident-not-found/dead lookup for the
    `ResidentWorkInstructionError` domain) without changing pregnancy/household
    ordering or domain-specific mappings. Craft preview now uses the shared
    preview copy; options/direct issue share the resident+dead guard only.
    `ResidentWorkInstructionTests` gained a characterization for
    options/direct validation order (including the existing pregnancy-before-
    death order in direct issue) before extraction; that test passes. Known
    pre-existing `ResidentWorkInstructionTests` failures remain unchanged
    (3 tests, 7 issues). Further divine-work/resident instruction extraction
    stays blocked on those accepted cases.
  - ⬜ Extract further App presentation and localization duplication only for
    flows with adequate coverage or running-app acceptance.
  - ✅ GameCore test helpers: `Support/DeterminismAssertions.swift` now owns
    sorted-key JSON (`sortedJSON`, `encodedWorld`, `encodedSnapshot`,
    `roundTrippedWorld`) and the `expectWorldRoundTripPreservesState` and
    `expectSameSeedRunsMatch` assertions. `Support/WorldFixtures.swift` holds
    the shared interrupted-home and market visitor worlds. Three tests in the
    new `Support/DeterminismCharacterizationTests.swift` were added and passed
    before extraction; they fix sorted-key byte stability, encode/decode/
    encode round trips, same-seed/same-state continuation and visitor error
    precedence with atomic rejection. Duplicate inline encoders in visitor
    order/commerce, `QaTestsSoak`, `QaTestsRound2/3` and `D595MovementTests`
    now call the shared helpers. Focused verification: 65 tests in 11 suites,
    with the same three pre-existing QA failures as before extraction (two
    30-day `day == 31` expectations and one birth-search seed); the new suite
    passes 3/3. No contract or save-format change. Other one-off local
    encoders and broader abstractions remain out of scope.
  - ⚠️ Full `ResidentWorkInstructionTests`: 23 tests, three failing tests
    with seven issues, covering a late order, workplace capacity and
    interruption/skill assumptions. The late-order failure occurs before
    the JSON round trip and also reproduces with its original decoding code.
    Resolve the existing discrepancies before using these tests to justify
    further instruction-flow refactoring. Three focused instruction and
    journey tests pass with a 512 KiB process stack limit; this does not
    establish the stack size used by Swift Testing's worker threads.

- 🟡 Bycatch and crafted-item subcategories (D-687–D-712): existing visitor
  craft products use fixed single-item duration and material
  reservation, with old continuous actions settled on load (contract v50).
  Stored action duration, material reservation and inventory IDs are checked
  before stopping or advancing. Targeted visitor and scavenger tests and App
  workbench-clock/presentation tests pass.
  Contract v52 adds a workbench selector for the established furniture, fence,
  nails, tools, bricks and grinding stone, applying their skill thresholds.
  Focused engine checks cover each product's skill gate, completion, reload,
  house deposit and retrieval; the App package builds.
  Contract v53 includes the nail reserved for visitor wood crafts above
  skill 20; old active single-item actions retain their original reservation.
  Focused nail and scavenger regressions pass; interactive acceptance remains open.
  Contract v56 connects ten crafted subtypes to visitor production, household
  storage, mixed market offers, transport, gifts and phone requests. Existing
  category-identified stock migrates deterministically without changing
  category effects or drawing gameplay randomness; unclassified goods remain
  unknown. The workbench, chest, backpack, market and gift UI show subtype names
  in the seven supported languages. The App package builds. Temporary probes
  checked all ten products, reload, legacy allocation, mixed-stock market sales,
  interruption, return and queen shopping; focused engine and App regressions
  pass. Interactive acceptance in the packaged app remains open.
  Market and visitor-commerce regressions pass and cover the clarified original-house
  ownership after a move (D-724), multiple owners, collapse, death and reload;
  a departing seller also retains the market job. Old carried-property saves
  without an owner ID use the carrier's household at load; an earlier move
  cannot be reconstructed if it was not recorded. The focused GameCore
  selection passes 121 tests; all 27 Persistence tests and 14 App
  persistence-integration tests pass. The
  related resident-work instruction suite still has three failing tests
  (seven assertions), also recorded in the existing baseline below.
  The broader `ResidentMovesTests` suite has one failing adulthood/move test
  (four assertions); its cause has not been investigated in this task.
  The existing engine does not yet implement the D-80 furniture counter or
  its household effects. The numerical birth/risk effects require a designer
  decision; see the open implementation choices in the designer brief.
  Sheep-farm wool production, stored remainder, transport and house/backpack
  storage are implemented in contract v51. Focused wool, visitor inventory,
  movement, persistence and scavenger checks pass; running-app acceptance
  remains open.
  Whole-item meal/transfer selection is wired into production meals, wages
  and markets. The existing aggregate-stock load migration converts incomplete egg, apple and pear
  points to bread without changing totals or random streams (D-697/D-713).
  The conversion remains idempotent on each load. A temporary save/reload check covered household,
  queen and carried stocks, randomness and repeated loads; existing focused
  food, fruit and storage tests pass. Legacy one-point visitor items are now
  grouped into whole items by kind in the backpack, carried gifts and pending
  rewards; any remainder becomes bread and total points are preserved.
  Temporary save/reload verification covers backpack, carried gifts and pending
  rewards; 38 focused existing tests and the App package build pass.
  Contract v54 adds fruit-tree kind and fixed bearing state, a separate saved
  RNG, deterministic ID-ordered migration, map fruit and apple/pear food kinds.
  Resident ordinary/divine gathering carries fruit separately from wood and
  delivers it on arrival or death; visitors receive a whole five-point item,
  which can be deposited or retrieved from a house. New visitor food items store
  their point value; older items retain their previous one-point value.
  Focused fruit, visitor commerce, household storage and contract checks pass
  (45 tests in five suites), including normal arrival, death, overflow, market
  purchase and reload. The SwiftPM App executable builds; no app bundle was
  built. Running-app
  acceptance remains open.
  Running-app acceptance is open.
- 🟡 Food subcategories (D-685): aggregate food rules are unchanged; saved
  subtype inventories, separate composition randomness, typed transfers and
  fridge/market/coop/farm presentation use the v48 food fields retained in
  active contract v54. Fridge selection and deposits now consistently treat
  older backpack food without a subtype as bread; the coop chest only offers
  chicken legs. Its display and deposit selection now also treat legacy
  untyped food as bread instead of chicken legs, and the engine rejects such
  deposits rather than converting them. Running-app confirmation is open.
  The three existing focused App storage tests pass; running-app verification
  of these corrections remains open.
  Food-specific gift requests now select a carried subtype absent from the
  household, and the gift menu selects that subtype. A fresh App scratch build
  and 16 existing telephone, instruction and storage tests pass; interactive
  acceptance remains open.
  Fridge withdrawal now allocates one inventory ID per item rather than per
  food point, and commits composition randomness only after allocation
  succeeds. A temporary boundary check covered explicit and random egg
  selection, ID exhaustion, atomic failure, deposit and save/reload; 42
  existing focused GameCore tests passed at that point.
  The ordinary farms tab now shows only aggregate food stock; the farm detail
  retains its subtype breakdown. The App package builds; interactive
  confirmation is open.
  D-713 migration is implemented for aggregate and visitor food stocks.
  D-714 settlement, both wage routes and their forecasts now use whole-item
  allocation without spending protected previous wages. Household and queen
  meals discard unused points; mice still eat exactly five points. Market
  reservation, household and queen purchases use whole items and point-based
  prices. Temporary checks exercised exact wages, multiple donors, protected
  stock, failed-payment atomicity, market surplus, affordable purchases,
  queen purchase rolls and save/reload. The App package builds. The focused
  food, visitor, fruit and wage suites and a market scenario pass 65 tests;
  a broader run had the same 44 existing
  market issues and the two previously recorded 30-day soak issues.
  An earlier full App suite passed 238 tests, and the
  Persistence suite passed 25 tests; these full suites have not been rerun
  after the workbench changes. Running-app verification remains open; the known
  market and soak failures still require separate investigation.
- ⚠️ Work-day regression checks: three outdated test assumptions were updated
  for D-632 XP, valid legacy school progress and seeded job choice. All 13
  `WorkDayTests` passed previously; the current run has six failing tests
  with 12 issues, also reproducible before the school travel extraction.
  The separate 100-day farm soak also completed previously for all
  four seeds after the work-minute stack reduction; all four runs ended with
  no farms, so this is not sustained-farm-production coverage.
- ✅ Risk regression: the existing low-food birth check now expects pregnancy
  first and birth on its due day (D-522), rather than an immediate child.
  The focused risk check passes; this does not establish full-suite coverage.
- 🟡 Immigration settings (D-674): the snapshot exposes the next planned
  attempt and the enabled setting shows a localized days/hours countdown with
  a blocked-site retry explanation. Build and existing schedule tests pass;
  running-app verification remains open.
- ✅ Scavenger hunt (D-625–D-645, D-662–D-667, D-672–D-673, D-675): the user
  tested and accepted the complete feature in the running app. No additional
  manual verification is requested. Seeded sunrise/save restoration and
  find-reward queuing/settlement regressions pass again after the road/fruit
  integration, without changing the accepted feature. App presentation coverage
  under `App/Tests/APerfectLittleWorldTests/Features/ScavengerHunt/` now checks
  the 30-item localized catalog and outdoor/interior search-object visibility.
- 🟡 Farm-animal hunt targets no longer display floating numbered markers;
  their existing interaction and quest target identities remain unchanged.
  Running-app visual verification remains open.
- 🟡 Walk school bell: the map bell's cup, rim and clapper animate together;
  the schoolyard bell on floor -1 now accepts the same interaction and hunt
  completion as the ground-floor bell. The app builds and existing bell tests
  pass; running-app verification of both exterior bells, the teacher reaction
  and quest reward remains open.
- 🟡 Road widening (D-671/D-686): new villages and saved-world loading use the
  widened layout and relocate affected objects. Journey migration and App
  rendering are connected; targeted layout, resident, animal, carriage and
  migration checks pass, and the SwiftPM App executable builds. Failed
  migration leaves the original geometry uncommitted. Broader old-save and
  journey coverage, junction geometry, backup ordering and interactive
  verification remain open. The latest full App test run reports failures in
  three road/square rendering tests; their cause remains to be investigated.
  Walk frame performance has not been measured.
- 🟡 Walk-mode performance: spawn placement is now projected when entering Walk
  rather than at every scene refresh. While walking, snapshot updates now
  retain the SceneKit scene when only movement, route progress, clock ticks,
  visitor countdowns or resource totals change, while recalculating and applying
  motion data each update. Streetlamp positions are cached and collision
  geometry is rebuilt only when the scene or bridge passability changes.
  Interior window views also reuse the unchanged exterior during interior-only
  refreshes. Forty-one existing map/animation tests pass; the previous
  fridge-hinge failure report was not reproduced by the latest full App run
  (238 tests in 51 suites). Performance measurement and user-run verification
  remain open.
- 🟡 Walk interiors flashing to the map-style view: retain the active camera
  during house, school, workplace, market and carriage scene refreshes; the
  castle already retains its camera. The app builds; live verification remains
  open for all affected views.
- 🟡 Walk school: the window-village layer is now removed when leaving an
  interior or when its rendering setup fails, instead of leaving the map and
  carriage attached without their window mask. Exterior actor updates are
  restricted to that layer so they cannot move an interior queen. The App
  Swift package builds; running-app verification of the reported carriage
  appearance remains open.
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

- 🟡 Persistence migration refactor: removed the duplicate old migration
  implementation so `GameStoreMigration.swift` is the single implementation.
  All 25 Persistence tests and the SwiftPM App build pass; verification against
  a copied real legacy save remains open.

- 🟡 D-522 pregnancy: implement saved pregnancy and sex, reserved housing
  capacity, birth and work restrictions, permitted errands, the pregnancy
  event/notification and house display (D-646–D-650/D-657/D-677–D-684).
  Existing-save decoding, active-order cancellation, contract/UI integration
  and interactive acceptance remain open.
- 🟡 D-509/D-511 chicken laying: scheduled nest visits, group
  following and laying-hen leadership, including brooding, manual additions and
  initial saves and occupied nest boxes (D-651–D-656/D-658–D-661/D-676), plus
  egg collection presentation. GameCore now projects assigned nests, visit
  timing, per-hen incubation counts and collection events in contract v49; coop
  interiors and detail views show the actual collector and count. Both coop
  interiors now replay collection events observed while open as a 3D collector
  and eggs, driven by the snapshot clock; this is presentation only and does
  not delay the engine's instantaneous transfer. Events are not replayed on
  opening an old screen. Legacy v47/v48 snapshots still decode. The overfull-coop
  save/reload continuation and focused chicken regressions pass after reducing
  day-loop and strict job-planning stack use. Interactive acceptance and
  post-acceptance collector-presentation tests remain open.
- 🟡 Workbench state across tab switches: crafting and the open workbench
  remain active when leaving the Map tab, progress continues while the tab is
  hidden, and completed items are saved immediately. Running-app verification
  of the updated single-item action remains open.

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
Current production and automated-test totals are 70,983 lines versus the
65,241-line baseline; restored tests and other uncommitted changes are included,
so this is not an isolated refactor measurement.
Preserve behavior and existing validation; do not expand unaccepted feature
tests before running-app acceptance. The pre-refactoring line-count benchmark
is recorded in [code-structure-baseline.md](code-structure-baseline.md); the
documentation counts are in [specification-baseline.md](specification-baseline.md).
The measured [test coverage baseline](test-coverage-baseline.md) records the
current full App and Persistence runs and a limited GameCore selection. Full
GameCore coverage remains unmeasured for the full suite. The latest full App
run executed 238 tests in 51 suites with 35.79% line coverage, but three road
rendering tests failed; the earlier 35.96% App run passed before later changes.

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
| Scavenger hunt and skill XP | 6/6 | 100% |
| **Overall** | **72/130** | **55%** |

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

- 🟡 D-522 pregnancy implementation is in progress: v49 carries saved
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

- 🟡 All user-facing App text now uses locale keys: the `pair(...)` helpers,
  `isDutch`, `Preferences.Language.nl/en` and `mapText` were removed from
  production code. Generated-name vocabulary (D-426) comes from the
  `names.generation.language` key, and the default language is derived from the
  bundled locales. All 225 identifier keys and 171 Dutch-literal keys used in
  code exist in all seven `.lproj` files. The App builds; localization,
  preferences, detail-presentation and scavenger-presentation suites pass.
  Visual acceptance of every language in the running app remains with the user.
- 🟡 Verify all seven languages in the running app. Each `.lproj` has the
  complete key catalog; keys and placeholders match, and the App builds.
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
- 🟡 D-522: the Houses tab now marks a pregnant resident from v49, with an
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
- 🟡 Dining table seating: the house dining table now has six permanent chairs
  independent of house capacity; diners are assigned distinct positions and
  seated poses. The App package builds; running-app verification remains open.
- 🟡 Walk-mode performance: routine simulation updates retain the existing
  SceneKit scene; motion/lighting still update, streetlamps are cached, and
  collision geometry changes only when scene/passability changes. Focused
  map/animation tests pass; running-app performance verification remains open.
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
  Recessed coop food and water troughs and the new event-driven collector
  presentation are ready for inspection. Egg collection changes live stock
  immediately; the subsequent short visual replay does not change stock.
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
  or at maximum risk. In a fresh default-risk seed-42 run, an existing-house
  upgrade has started by the start of day 3, completed by day 4, and another
  has started by day 5. The second project is abandoned and needs a restart
  payment by day 8; it targets the other, still existing house and continues
  to await payment through the start of day 31. Two residents of the first
  house subsequently die after missed meals; their vacant house has collapsed
  by day 12.
  D-386 does not permit cancelling
  projects, so no change of priorities has been made from this observation.
  The test's assumption that both starter houses remain is also violated by
  that collapse. In a safe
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

Status: accepted by the user after testing the complete scavenger-hunt feature
in the running app. The older implementation log below records historical
work and blockers; its open/unverified status statements are superseded by this
acceptance. Targeted GameCore lifecycle and App presentation regression tests
pass.

- [x] ✅ App test reorganization: the active SwiftPM test target is
  consolidated under `App/Tests/APerfectLittleWorldTests/`, with `Application`
  and `Features/<area>` following the source tree. The 16 restored test files
  are included and their outdated fixtures and expectations were updated.
  The four original standalone checks are preserved separately under
  `App/Tests/Manual/` and are not part of the automated target; their current
  executability remains unverified. The combined automated suite passes
  238 tests in 51 suites; both baselines include the current measurement.
- [x] ✅ D-662–D-667: quest composition, indoor/outdoor hiding placement,
  changing-boundary handling, visibility constraints and panel behavior were
  tested and accepted by the user in the running app.
- [x] ✅ The historical 136-test App measurement predates inclusion of the
  16 restored files. The current combined run includes them and passes all
  238 tests in 51 suites; see `test-coverage-baseline.md` for the instrumented
  measurement.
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
- [x] ✅ Search-object variety/localization, hunt sidebar and D-643–D-645/D-665
  quest and placement behavior were tested and accepted by the user in the
  running app.

- [x] ✅ Close the implementation-catalog TODOs and record the confirmed
  reward-pool, reward-quantity and do-action rules in the spec and decision log
  (D-635–D-637).
- [x] ✅ Per-day quests, visitor skills and reward previews, presentation and
  placement projection, exact-save state and reward delivery were accepted by
  the user as part of the complete feature.
- [x] ✅ Quest actions, progression and skill displays, Walk controls,
  object rendering, interaction and earned-order reward delivery were accepted
  by the user as part of the complete feature.
- [x] ✅ Add localized catalog entries for the setting, quest/button labels,
  daylight message, supported action text, completion feedback and reward
  quantity in all seven bundled languages; accepted in the running app.
- [x] ✅ Exact save/reload, next-sunrise behavior and daily generation were
  accepted by the user; deterministic generation and saved-state restoration
  also have targeted regression coverage.
- [x] ✅ Earned-order reward popups, quest completion indicators, backpack
  delivery, eligible reward selection and craft-first gifts were accepted by
  the user in the running app.
- [x] ✅ The user tested and accepted day/night, toggle timing, quest types,
  reward delivery, map interactions and layouts in the running app.
- [x] ✅ `ScavengerHuntRegressionTests` cover seeded sunrise generation,
  exact-save restoration, find-reward queuing and idempotent settlement; both
  tests pass.
