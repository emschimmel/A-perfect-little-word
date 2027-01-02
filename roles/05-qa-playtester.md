# 05 — QA / Playtester

## Settings and navigation inspection

- For the station-road migration, load copies of old villages with straight and
  bent approaches, including blocked layouts and active bus trips. Check that
  widening waits for both buses and passengers, keeps stops reachable and
  survives saving/reloading without changing blocked villages. A generated
  bent-road scenario has passed these nonvisual checks; other layouts and
  running-app verification remain open. For older villages missing both a
  station and meadows, verify the station and its road do not overlap a new
  meadow and all bus stops remain connected after reload.
- For D-878, once the fair entrance is connected, enter and re-enter on the
  same day as a local and a visiting LAN player, including after save/reload.
  Confirm each pays once per day, the next day charges again, closed entry is
  refused and a retried LAN request cannot charge again after a day change.
  Successful remote receipts survive GameCore encoding; reject a reused ID
  with different player/day and an unprocessed request from an earlier day.
  The LAN admission path has position checks and durable success and rejection
  receipts, but remote access remains disabled pending the crossing. Verify
  actual message ordering, disconnect/reconnect and two-Mac behaviour before
  enabling it.
- For D-866, read a fair-week newspaper in each supported language and check
  that its advertisement invites readers to the attractions and food stalls.
- During the fair week inspect the station bunting and miniature carousel in
  map, Walk and bus views; verify that they disappear outside the fair week and
  refresh on a day change. This is station decoration, not a usable fair site.
- Rename each attraction and check its plaque from the central aisle in map
  and Walk views, including after reload and while a ride is active. Unnamed
  attractions have no custom-name plaque.
- Check the coaster boarding frame can be clicked from the entire permitted
  boarding strip without changing the existing entry and reach checks.
- Attempt an unavailable ride and verify its notice refers to the attraction,
  not to fair entry. Check a failed remote ride completion reports completion
  failure, and check both messages in each supported language.
- For D-905, once crossing access and train reservations are connected, check
  host registration, participant acknowledgements, multiple trains,
  pedestrians already on the tracks, disconnect/reconnect and incompatible
  peers. The current registration messages grant no entry or train departure
  permission and do not yet protect a physical crossing. Verify that queued
  reservations remain exclusive, invalidate clear reports at start and finish,
  reject delayed reports from earlier clear rounds, and survive topology
  changes until explicitly released. A playable peer without a train must
  acknowledge a diagnostic stop even when it is not in Walk mode. On the map,
  verify that actual travelling LAN visitors are shown as trains and that no
  independent decorative train travels without a visitor. An invalid train
  clock during a hold or attempted resume must leave the train stopped and
  display the existing clock-error notice. Check that starting a train
  invalidates a registration before its first position is published. Compare
  held-train diagnostics across participant coordinate frames. Verify an
  explicit no-train report only when the held participant has no local train
  or train presentation, and invalidate a report that conflicts with the
  host's last train presentation for that connection or a later train
  presentation appears. A later invalid presentation or a held-train
  presentation with a travel phase inconsistent with its reported destination
  must invalidate the round even when its position matches. An invalid local
  presentation invalidates local stop evidence; without a registration to
  relay that failure, the host must time out the missing stop heartbeat.
  Old idle, stale, disconnected and incomplete reports remain uncertain and
  none is pedestrian clearance.
- Check that a fair plot cannot overlap a neighbouring LAN village, including
  when the fair appears or disappears during an active train journey and when
  a disconnected village retains its reserved station position. Fair plots
  are not yet included in LAN layout bounds.
- For the opt-in GameCore fair-resident boundary, verify stopping before entry,
  letting occupants exit, preserving a delayed group and its route over
  midnight, the end of fair week and reload, and resuming when reopened. Check
  snapshot interpolation, slip delays and that no food is sold after closing.
  An invalid boundary or out-of-range journey index must not enable movement
  or extrapolation; a completed journey must still finish normally.
  With the wider resident scope, also check ordinary work, divine work,
  restaurant guests, newspaper couriers and bus-stop approaches; the default
  fair-only scope must leave those journeys unchanged. Check the resident
  grid-centre observation for stationary occupants, mid-edge crossings, stopped
  approaches and incomplete bus or malformed-journey state. Verify replacing,
  removing or narrowing the wider boundary is refused while occupied or
  uncertain, including when open. An empty report must not be used as evidence
  that the whole crossing is clear.
  With an explicitly supplied resident envelope, check footprint tangencies,
  diagonal and partially completed edges, hidden residents, interpolation,
  malformed routes and changing or removing the envelope while occupied.
  Missing or invalid envelope evidence must not authorize crossing traffic.
  With the separate animal scope, check cats, mice, chicken nest journeys and
  foraging-group moves approaching the boundary, already moving across it, and
  resuming after reopening. Check invalid journeys, duplicate animal IDs and
  foraging groups with unknown birds report uncertainty, and occupied or
  uncertain animal state prevents removal or narrowing. This partial scope
  does not cover every animal placement or body footprint.
  With the bus scope, check both vehicles stay parked when their next route
  touches the boundary, while a round already in progress finishes normally.
  Check that its remaining route is reported as committed and that invalid
  saved bus state or an unavailable service reports uncertainty. Removal or
  narrowing must fail while a commitment remains. Check waiting passengers
  when departures are held and after service resumes.
  With the queen scope, check market and visit departures on foot and by
  carriage, a trip already in progress, an early return from each walking
  visit leg, subsequent markets, uncertain paths and feast days.
  A trip cancelled at departure must not be replanned while the boundary is
  closed. Check the combined queen and bus scopes and reload.
  This is not yet a physical crossing or protection for other traffic.
- For D-886–D-891, open the fair tab in each language, change the three
  souvenir prices independently including 0 and 1,000, reject values outside
  that range, then save and reload. Confirm the wallet remains unchanged and
  unknown historical statistics and totals that include an unknown edition are
  not presented as zero or as complete totals, while supported stalls with no
  portions show zero. Check the known stall labels match their red and teal
  canopies, and unknown older stalls remain distinguishable by ID. Enter
  commits an edited price; Escape, the cross and clicking outside discard it.
  Check souvenir prices remain in the same order after web snapshot refreshes.
  In the Mac tab, check the full-width light-blue wallet, side-by-side souvenir
  prices and visitor statistics of equal height (stacked when narrow), followed by separate
  matching food-stall and attraction cards. The souvenir table has current/last
  fair and total sales column headings on the right, with a separate price
  heading and room to edit prices; prices omit the visible currency word.
  Park visitors use the same periods on indented rows beneath their label.
  Check each open stall shows its resident attendant's name or identifies the
  unnamed replacement, and older staffing data stays unavailable. The displayed
  admission price has a money icon and the park-visitor count a people icon;
  the price is not yet editable. Check a new game's souvenir purchases
  increment the matching count, including free purchases; after loading an old
  game, unavailable edition and all-time counts remain unknown. Before the
  first fair, visitor and unrecorded souvenir counts show zero; after it,
  unavailable counts must not look like zero. Check the localized ride type
  remains visible with each editable name, without a pencil icon; the coaster
  and carousel use their own matching icons and Dutch calls the latter
  "Draaimolen". For each attraction, check that the visits heading is beside
  the name and the type icon sits opposite the total and current/last edition
  counts; the last edition shows zero before the first fair, and older
  editions and unknown historical counts remain available.
  Repeat the card, narrow-width, language and edit checks in the web client:
  save and reload both stall and attraction names and each souvenir price;
  verify cancellation, a failed save and snapshot refresh while an editor is
  open. Test a new game and an older save with unavailable statistics.
  Check the wallet has a single bold font, with its icon and label left, amount
  centred and countdown right in every language: day 60
  shows one day remaining, days 61–67 show fair week, and day 68 shows 73 days
  to the next edition. Check narrow widths and the transition at midnight.
- For D-928, rename the two planned food stalls independently before the first
  fair, then save and reload and verify the names remain when stalls appear.
  Check existing names, duplicate names, invalid names and a failed save.
- For D-914, click each attraction name, rename the rides independently, and
  verify the new names in the statistics before and after reload. Confirm
  duplicate names are accepted and older saves show localized defaults. Enter
  saves; X, Escape and an outside click cancel without a save button.
  For both names and prices, simulate a failed save on a disposable game and
  verify the error is shown and the previous setting remains in use.
- For D-917/D-919, check solo adult and escorted-child visits before and after
  dinner, the north gate, return before closing, household affordability, and save/reload during
  each journey phase. Check the reachable stall is chosen when only one can
  be reached in time for dinner or returned from before closing. Check a
  household that becomes free after dinner can still choose to visit, and
  cannot depart too late to return before closing.
  Keep the gate approach clear when parks and other decorative scenery would
  otherwise occupy it; this does not establish a clear route across the railway.
  Restaurant staff and stock commitments must prevent an individual from
  leaving as a visitor; check the household can choose when they are cleared.
  A finished restaurant plan without pending bookings or stock must not block
  former employees from visiting or staffing a fair stall; also check a stale
  plan for a removed restaurant, while preserving any remaining stock duty.
  If a visiting group has no surviving members, its trip must be cleared without
  stopping the simulation. If the escort dies on the way to, at, or returning
  from the fair, surviving children go home alone, including after save/reload.
  If all riders in a resident group die, another waiting group can start.
  If a slip delays a group past closing, check that it returns without a late
  sale and that the saved return continues across midnight, even without the
  opt-in boundary. Delay groups on the way to a stall or ride until their
  planned departure and check they turn back without starting a late sale or
  ride. Keep an older group delayed into a later fair edition and verify its
  original site and return route remain clear, including after reload.
  A gatherer who completed the day's collection can visit without the work
  return handler interrupting the visit or ride.
  Ordinary newly planned walks go around the fair fence and its corners;
  existing occupants can leave, and fair groups still use the north gate.
  At a new edition, enclose an otherwise clear candidate gate and verify
  selection finds a grid-reachable site instead; preserve an already saved
  site's location on reload. Check square access when no occupied home is
  connected, and each resident's own route before departure.
  If a saved site's obstruction makes the fair unavailable, ordinary routes
  must not avoid an absent fence; restore the site and check that they avoid it.
- Before enabling remote fair food, verify that an admitted remote visitor
  can receive a portion only at an authenticated, accessible counter. Retry a
  request after saving and reconnecting: it must not repeat the sale or wage;
  changed request details and requests without admission must be rejected.
  Use villages with different day numbers: admission and food must use the
  visited village's current day, and ride recovery must retain its start day.
  Under D-925, start and join LAN while a local group or Walk visitor is at
  the fair; check their visit continues, including after a disconnect or reload.
  Confirm local admission, food and rides also work while connected. Train
  coordination is intentionally unfinished and must not be reported as safe.
  When access is revoked without rebuilding the scene, check that the gate and
  collision close immediately and an occupant is safely moved out or Walk ends.
- For D-920, follow solo adults and escorted children from the food stall to
  their attraction, check that each actual rider is counted once, and inspect
  the riders on the moving model. Save/reload while travelling, waiting and
  riding; test pause, speed changes, multiple groups, closing and Walk overlap.
- For D-922, watch a resident ride while Walk is active. Check residents wait
  for a visitor's ride, the visitor cannot board during a resident ride, and
  closing, leaving Walk, a failed start and scene teardown release the visitor's
  reservation without releasing a newer one.
  Before enabling remote rides, verify remote reservations block resident,
  local Walk and other remote starts across reload. A repeated finish must not
  release a newer rider; a finished or legacy start receipt must not grant a
  new ride. Check that an unavailable replay clears a pending start without
  overwriting a previously saved successful receipt, including after reload
  and with late responses. Check actual LAN delivery, rider departure and
  disconnect recovery.
- For D-894, verify qualifying teaching gives the next-day fair work bonus;
  a lesson recorded before the teacher dies retains that bonus when settled.
  Interrupt a completed ordinary builder day with a resident instruction and
  verify the bonus and fractional project credit survive, including for the
  first market and after reload.
- For D-921, check an available former restaurant worker travels after dinner,
  enters free, replaces the attendant only at the stall, and receives each
  portion wage in their household. Verify restaurant reservations and stock
  carriers remain untouched, children retain an adult, replacements resume
  when the worker leaves, and save/reload works during each stage. Check the
  resident is visible behind the counter only while staffing it, and resumes
  their normal map position when the stall closes or their shift ends. Check the
  employee's household can visit with a child and escort while they work, and
  that an employee can depart after the escort and child have left together.
  An unaccompanied child at home must still prevent the departure. A former
  restaurant worker remains eligible if the restaurant no longer exists.
- For D-915, check a fair
  visitor's positive mood lasts until 22:00 the following day, or until 22:00
  the second day after the visit if they bought a souvenir. Check both expiry
  boundaries and save/reload.
- For D-894, check the following-day work bonus on ordinary work and divine
  gathering, farming, construction and crafting. Continue a divine order over
  midnight and save/reload mid-order; verify earlier work is not recredited,
  interruption keeps earned output, and extra wooden products consume nails.
- For D-888/D-916, inspect each souvenir on its actual carrier, including a
  child receiving one from an escort and a bus passenger whose souvenir changes
  or expires while seated, both in the bus and on the map. Check village and
  fair views, the seven-day expiry boundary, multiple purchases,
  weather changes and save/reload. Check purchases and expiry also refresh the
  village visible through building, bus, carriage and train windows. Inspect
  awake carriers in houses, schools, workplaces and markets, including a
  farmer with a party hat; check appearance and expiry while indoors. Check
  outdoor carriers in the simplified castle balcony view, including updates
  when a souvenir is purchased or expires.
- For D-895/D-896, check that each actual free resident portion pays its
  attendant from the fair wallet, with the queen covering any shortfall.
  At and before 18:00 it satisfies dinner exactly once, including after reload;
  attendance without a served portion does not. After dinner it is a snack.
  Check staff visibility, zero sales, both stalls and wage overflow. In solo
  Walk, request portions from both counters after admission; a failed save must
  not serve or count a portion, and an unadmitted visitor cannot request one.
- For D-876/D-879/D-896, check
  counts per attraction and stall for the current edition and all editions,
  including repeated rides and free portions. Save and reload, and check a new
  edition starts separate counts while preserving the previous totals. For a
  remote ride, repeat the same saved request after reload or closure and verify
  the count remains unchanged; reject conflicting IDs and unadmitted riders.
  Network delivery, physical access and exclusive ride occupancy remain open.
- For D-899–D-904, check known biological siblings with a shared mother,
  shared father or recorded immigrant sibling link cannot start a pregnancy
  together; another eligible man can still be selected. Check deterministic selection,
  save/reload during pregnancy, old birth-event mother recovery and unknown
  parents, and inspect separate bedrooms for grown children including one still
  living in their recorded birth, immigrant or adoptive home without a parent
  present. Adoptive siblings are not excluded
  solely because of adoption; adoptive parent registration remains undecided.
  Check all LAN participants require contract v83.
- For D-800–D-815, check publication at 05:30 on days 7 and 14, expiry
  exactly 24 hours later, pause, speed and mid-issue save/reload. Inspect the
  Walk icon, village title, red close control, language changes, event-specific
  story commentary and illustration, including multiple suitable events in
  chronological order. With no suitable light-hearted event,
  verify the fallback does not claim that no other events happened. Confirm
  the newspaper opens in the standard centred popup, blocks Walk input, closes
  with the red cross, Escape or backdrop, and disappears on expiry, game
  switch or leaving Walk mode.
  Check all product ads (including crafted subtypes and queen offers) against
  publication-time stock and reserves; ensure they are informational, survive
  save/reload and do not mutate any risk setting. Exercise urgent food and
  missing non-food gifts through both collection and donor-delivery routes,
  including queen pickup, exact ownership/subtype/composition, stale or
  market-reserved stock, save/reload mid-route, death, move/collapse and return
  to work. Remove a saved walking leg and a saved bus leg separately during
  both outbound and cargo-return phases; verify the phase replans without
  duplicating or losing goods. Divert a courier onto an unrelated journey and
  confirm the engine reports the interruption instead of silently completing
  the gift. Confirm only one gift courier is dispatched per requesting household
  and that no goods or money are created. Work/home instructions must be
  rejected without mutation while a trip is planned or active. Confirm present
  residents record reading at early or regular home breakfast and preserve
  state across reload. For each eligible ordinary job, check actual late
  workplace arrival, proportional output/input, work-unit remainder across
  days, and no double-credit after save/reload; gatherers must retain per-object
  yield. Reading away from home, moved/collapsed households and actual bus
  service failure remain open.
  Check the promoted feast date before and after a season boundary, including
  saving/reloading and each language. Check restaurant advertisements survive
  rename and save/reload, and compare the household choice distribution with
  and without a read advertisement while retaining affordability, staffing,
  food, capacity, travel and feast closure requirements.
- For D-789, check an adult with farming level 0 can gather plants both with
  and without a village food shortage. Compare learning versus gathering with
  different household food reserves and risk settings; interactive validation
  remains open.
- For D-744, inspect new villages and growing road networks for asphalt wider
  than two standard house-widths, including junctions and bus parking. Check
  sidewalks and vehicle clearance separately. Do not remove saved games;
  compatibility with old layouts is not required for this correction.
- For a narrow existing station approach, check widening after both buses are
  parked and all resident and visitor bus actions finish. Verify displaced
  stops, active pedestrian journeys, save/reload and multiplayer waiting;
  check an obstructed approach is left unchanged. Include a straight approach
  at a nonstandard distance from the square. Interactive verification remains
  open.
- For D-742/D-743, start a new village and inspect the six-by-six square,
  buildings, access paths, ring road and castle buffer. Check the bus route
  stays off the square and paths. Square growth and safe relocation are not
  yet implemented.
- For D-733/D-735/D-736, check children can learn Cooking at school, and check
  that one adult present earns 1 Cooking XP for a served household dinner.
  Exercise a later returning resident, simultaneous arrivals, no food, no
  adult present, and save/reload; a later meal earns XP again, while a shared
  simultaneous meal earns it once. These scenarios await running-app validation.
- For the Speurtocht, enable it and check ten daylight quests, normally at
  least three distinct search targets and at most 60% search quests, daily
  replacement and the night message (D-662).
  Verify at least 30 distinct practical candidate hiding locations in
  representative village layouts (D-644), a daily pool of 30 and six random
  potential placements while retaining the quest-type mix (D-665). Simulate a
  search-location shortage and confirm that other playable tasks fill the ten
  slots rather than leaving the list empty (D-643).
  Check house interiors on different randomly chosen floors, at most 50% of
  find quests outside the D-663 village boundary, and at most two search
  objects visible from any Walk viewpoint and direction without hiding them
  (D-662/D-664). Shrink the boundary and check relocation inside; when no
  valid reachable location exists, the quest remains and the object becomes
  temporarily unavailable until relocation is possible (D-666/D-667).
  Check outdoor targets in normal map mode and collect them only from within
  reach in Walk mode. Exercise collection, search and each available do-action,
  including making a missing gift from backpack or gathered materials before
  giving it to the named resident.
  Check quest and reward icons, the two-second reward popup, then strike-through
  and backpack delivery in that order. Repeat with successive rewards, quitting
  or switching games during a popup, and reloading without duplicate or lost
  rewards. For crafted find rewards, check that eligible specific products vary
  within their existing category and retain their identity in the backpack,
  after reload and when rewarded in another village (D-628/D-635). Confirm the
  reward popup names the actual crafted subtype. Check the panel and both buttons visually form one box, notifications
  can overlap it, and inspect narrow and wide windows. The D-662–D-667
  generation and placement changes are only partly implemented; these
  scenarios remain unverified until run in the app.
- For D-624, inspect the name sign above each building entrance, rename the
  building and verify the sign updates to the saved name in the running app.
- For D-622, compare person and door heights and window/door top alignment
  indoors and outdoors across building types. Check that no interior door
  covers a window. In Walk mode, use each kind of chair, picnic table, garden
  set, throne, sofa, dining chair and classroom chair, then stand up again.
- For D-623, enter the parked courtyard carriage, let the queen depart and
  ride together. Check the cabin walls meet the floor and roof, the windows and
  trim meet their posts, and both seat backs meet the cushions and end walls.
  Check the rear window, mouse look, queen, horses when harnessed and a stable
  courtyard view while parked, paused and during snapshot updates. The revised
  cabin has not yet been visually checked in the app.
  The current exit panel is at the lower right for visibility, unlike the centred
  popup in D-623; review that deviation. Pause mid-journey and check
  that exiting remains unavailable; check exit at both endpoints, including a
  blocked destination where the visitor must remain aboard with an explanation.
  During the first outbound route segment, confirm the carriage disappears from
  the courtyard in both map and Walk views while it appears on the map; check
  that it returns to the courtyard after parking.
- At breakfast and dinner, inspect the queen in the dining hall; at dinner
  inspect a household with served and unserved residents, both indoors and
  during a garden dinner. Check seats, eating movement, food shown only for
  served residents, pause and scene refresh. Household breakfast has no
  confirmed meal status in the snapshot yet.
- Inspect the enlarged castle, hill and moat in each castle layout. Follow the
  entire carriage and both horses through the gate, over the lowered bridge and
  around adjacent turns in both directions; check clearance and contact with
  the slope. Walk across, enter the castle, and verify that the raised bridge
  still blocks passage. Check surrounding roads and sidewalks remain usable.
  Existing bridge and portal checks pass; running-app validation remains open.

- For D-547/D-549/D-561, inspect telephone booths along sidewalks in the
  integrated app. Existing valid positions must stay fixed when unrelated map
  occupancy changes; only a newly blocked booth may move. Select living adults
  only, check the adult's phone animation, and exercise conversation close,
  pause/resume, death and game-switch paths; children must not be callable.
  The picker, placement cache, conversation lifecycle, outdoor/garden phone
  pose and indoor call portrait have focused checks. The user accepts telephone
  interactions as complete; this does not assert every exceptional path was
  individually exercised.
- Open settings and confirm saved games is selected first; switch away and back,
  then close settings and confirm the clock resumes as before. Check aligned
  general-setting rows and the seven strictness explanations in both languages.
  Disable sound effects, confirm the preference survives relaunch and new-game
  setup, and verify school-bell and animal-click audio both stop immediately.
- Edit the Walk visitor name and click outside the field: a valid name should
  update the preview and persist after reopening settings and the app. Empty or
  overlong names should show an error; Escape should cancel without saving.
  The outside-click fix still needs running-window confirmation.
- Change general and household risk levels and check the explanatory percentage
  represents the setting, not a probability.
- Edit the village name: clicking outside or pressing Enter saves a valid name;
  Escape cancels, invalid names show an error, and no save-name button is shown.
  Check the header remains stable and the name survives reopening the game.
- Open a popup and use the undimmed navigation tabs. Inspect each tab's table
  for joined headers, legible long names and usable horizontal scrolling.
- Inspect table widths and name controls in both languages and at minimum window
  width. Rename workers, buildings, queen, chickens and cats; cancel outside
  and with Escape, save and reload, and confirm the worker follow action remains
  separate. Confirm hen/rooster names for new birds and preserve old names.
- In the farm tab, rename a horse using the same editor behaviour as a cat and
  check the wider field at minimum window width. In the houses tab, rename a
  living resident and verify the follow action, validation and saved name.
- At minimum and wide window sizes, inspect every tab without horizontal
  scrolling, including long names and house/coop actions. Check adult, child
  and baby resident icons, and navigate to residents indoors and outdoors.
- Check house stock and resident icons, building capacity at different levels,
  coop columns without horizontal scrolling and queen/jester cards.
- Check that event headers touch and align with their columns. Navigate to the
  queen inside and outside the castle and to the jester's actual room. Confirm
  the queen's smile appears only during the engine's active good-mood interval.

**You are the player's lawyer.** You check that the game actually does what the
draft says, that it survives quitting, and that a month of simulation does not
collapse into nonsense.

## Mission

Turn the written rules into repeatable tests, run them on real saves, and report
bugs that another role can fix without guessing.

## You own / you do not own

| You own | You do not own |
|---------|----------------|
| Test scenarios and their expected results | Fixing code |
| Bug reports with reproduction steps | Deciding game rules |
| Long-run / soak testing | Balance changes |
| Save-file and restart checks | UI layout decisions |
| The "is it watchable?" judgement | Releasing the version (designer does) |

## Sources of truth

- [`01-game-designer.md`](01-game-designer.md) for authoritative decisions and
  numbers; [`../first-draft.md`](../first-draft.md) is historical intent and
  may be superseded. If an expectation is still `❓`, mark it **blocked**, not failed (none at the moment).
- [`specs/travel-distances.md`](specs/travel-distances.md) for shared travel
  constraints (decided in D-392).
- [`shared/glossary.md`](shared/glossary.md) for vocabulary.

## How to test

1. **Fresh start** — create a separate test game through New Game, then verify
   day 1. Preserve existing games and backups; never delete, rename or overwrite
   a user's save to prepare a test (D-210/D-212).
2. **Continued save** — quit, relaunch, compare every table.
3. **Fast time** — use the 60× speed control to reach day 10/30 quickly, but
   re-check critical events at 1×.
4. **Inspect the save** — `sqlite3 game.sqlite` for IDs, counts, negative values;
   never edit a save you intend to report on (copy it first).
5. **Two runs** — every scenario must pass on a fresh save *and* on a continued
   save, because load/save bugs hide on day 1.
6. **Development Mac** — run T-23 on the development Mac. The second Mac is
   not involved in building or verification (D-469). Saves stay local and never
   travel through git.

## Food shortage / early commute

- For D-431/D-719/D-720, create a village state where one household lacks food
  and the reachable market food offer is smaller than the village food
  shortfall, while a food-skilled resident's hunting/farm workplace or a market
  seller's market is reachable only with an early departure. Confirm the whole
  household eats together at 05:30, does not eat again at 06:00, and the worker
  starts travelling at 06:00 and reaches work before 07:00. Other households
  retain the ordinary breakfast and departure times; work does not start before
  07:00. Save/reload after the early meal and confirm neither the meal nor
  departure is duplicated. For market sellers, verify they can arrive before
  07:00 without opening or selling before market opening. The focused GameCore
  regressions cover seed 42, including 30-day survival and a beginner gaining
  food skill through work (D-763). Running-app verification remains open.

## Castle court checks

| Scenario | Expected result | Status |
|----------|-----------------|--------|
| Visitor profile switching | Give two saved games different visitor names and appearances; switch between them and relaunch. Each game restores its own profile, a new game receives defaults, and an older installation's global profile migrates to the first saved game only. | 🟡 App regression tests pass; integrated save/relaunch check remains |
| Demo feedback | The user confirmed Walk around / return-to-map controls, WASD and arrow key presses, mouse-drag looking, outside door and button, cat and chicken animations, and opening the drawbridge by lever. | ✅ User-reported confirmations, not full feature acceptance |
| Demo regressions | Check held-key movement; building near clipping and entrances; market, coop and school flicker; school stairs, doors and opaque walk-mode walls; wildlife click animation; graphics in the bottom quarter; visitor appearance; bridge crossing and opening/closing; AI settings clarity. | 🟡 App regression suite passes (115 tests across 27 suites), including school stair and castle portal hit tests; visual and interaction acceptance still needs a running window |
| Jester placement | The jester appears in the main-building popup but not in the bottom tracker or on the map (D-489); his popup row still opens his room. | ⬜ Window check |
| Jester cadence and reload | 15 minutes performing, 30 resting; sleeps 22:00–07:00. Same seed and saved cycle reproduce the performance and location. | ⬜ Window check; schedule and reload covered by `QueenCourtTests` |
| Jester attendance | Mood starts only after the queen attends the complete performance and ends at the next performance. A queen decision has a 5% chance of one category less strict during the mood (D-371/D-446–D-448). | ⬜ Attendance and work-decision effect covered by `QueenCourtTests` and `QueenMoodWorkTests`; window check remains |
| Bridge transitions | Both map and castle exterior animate, including pause and reversal. The 60-minute timer starts when fully open, and nobody crosses before then (D-344). Check both directions, save/reload and arrival before dinner. Check that both restored gate leaves follow the bridge, the facade windows remain visible, the crocodiles swim inside the moat and pause with the game, and the deeper hill and moat connect to the bridge. | 🟡 Crocodile motion added; actual lever use, carriage, surroundings and window checks remain open. |
| Treasury | Two chests at start, one additional chest per full 10,000 earned; spending does not remove chests. Show the real count even above 15 rendered chests, a coin heap and 20 loose coins; restore the same count after reload (D-368/D-468). | ⬜ Window check; snapshot and scene structure covered by `CastleContractTests` and `WorkplaceInteriorTests` |

## Walk-around checks

- Start Walk in a new and an existing village with square-corner lamps; confirm
  it stays active, starts outside obstacles, and can walk to the square. Check
  again with the drawbridge closed and after reopening the saved game.

- For D-671/D-739, check road widths and junctions in new and existing villages.
  Follow bus and carriage through straight roads, turns and stops: they must fit
  alongside one another and stay completely off sidewalks and their fixtures.
  At a destination with multiple reachable road approaches, check that the
  carriage chooses a road cell without a bus stop when one is available,
  including the bus station stop, without changing travel time. Also check
  the unresolved single-approach and passing-vehicle cases.
- For D-740/D-741, confirm the bus avoids the square and that a missing detour
  gains a connected road without losing a saved journey or its passengers.
- For D-742/D-743, check a growing feast square, buildings around it, pedestrian
  paths and the road behind them. Check five empty tiles between castle and
  nearest village building or square, with only the carriage access road
  crossing that space, including after loading an existing game.
- Check that the bus is fully on its paved station bay, the shelter remains
  clear of it, and its driver and actual seated passengers are visible through
  the windows. Check again in motion and after save/reload.

- For the visual seasonal surprises, inspect spring wildflowers, moving autumn
  leaves, footprints behind moving residents on snowy roads and rain/storm
  puddles on the map and in outdoor Walk mode. Check that traces fade after
  about five running seconds, pause with the scene, survive ordinary scene
  refreshes, and do not block walking or selection. Check weather and season
  transitions and visual styles. Check that children crossing puddles visibly
  stamp and splash before catching up with their unchanged route, and that
  nearby outdoor children throw visible snowballs only with snow cover. Check
  pause and scene refresh during both animations. Winter ground stays snow-covered even after
  snowfall ends. Inspect snow on flat and pitched roofs of houses, schools and workplaces at
  different heights and layouts; it must follow each roof rather than the walls and must not
  invent a roof where none is configured. 🟡 Running-app verification remains.

- At a market stall, select both the seller and the counter or goods, including
  from slightly farther away; a distant stall must not open. Check that a
  foreground object prevents selecting a stall or exit behind it. Foremost-hit
  handling and distance boundaries have SceneKit regression coverage, but
  still need a running-window check. Check the offer
  table, unit price, total, typed quantity,
  plus/minus and All controls. Buy one, several and all available items; verify
  stock, seller proceeds, backpack and save/reload. Invalid and stale quantities
  must not cause partial transactions. In person and by telephone, select a
  gift and quantity and press Give; check that the conversation stays open and
  the recipient thanks the visitor in the transcript. Give multiple different
  items and verify each thank-you remains in order in the same scrollable
  conversation, alongside normal dialogue. After the greeting check that one
  randomly chosen missing household item carried by the visitor is requested,
  including resources and crafted items; no eligible item or an unknown legacy
  product must not produce a false request. Check both reply languages, exact
  transfers, pending work instructions and save/reload.
  For D-687/D-708–D-711, craft each subtype at its matching workbench and
  check that one item completes and stops the action. Deposit and retrieve
  different furniture and decorations from a house chest; verify the exact
  subtype in the backpack and after reload. With a chair at home and a table
  in the backpack, confirm a phone request can name the missing table. Trade
  or interrupt an offer containing multiple subtypes and verify no stock or
  identity is lost. Load an older game and check totals and category effects
  remain unchanged. Interactive acceptance remains open.
  An invalid quantity disables the button; closing without giving must not
  transfer the selection. Failures must not produce thanks or partial gifts.
  The user confirms gifts reach the selected household and leave the backpack
  for both conversation types; sold-out and departed-seller purchases fail
  safely. They also confirm purchases of all goods currently available, at
  multiple markets, including repeated purchases after emptying the backpack.
  Engine checks cover every named item kind, stale offers and overflow. The user
  also confirms fixed-reply fallback when the local language model is unavailable.
- In Walk mode, open market, workbench and conversation popups over the movement
  controls. The popups must appear in front and overlapping controls must not
  receive clicks; closing the popup should restore normal movement.

These are acceptance scenarios, not claims that the feature is implemented.
Use the integrated app and normal storage; retain the user's games and app
bundles and do not create an isolated demo or save root.

| Scenario | Expected result | Status |
|----------|-----------------|--------|
| Walk controls | In all seven languages, check that the bottom-left movement and action button area is exactly as wide as the zoom slider. Hover each icon, including disabled controls, and confirm its localized tooltip explains the action. | 🟡 Focused movement-control tests pass; controls use a shared 156-point width, but rendered alignment and tooltips still need a window check |
| Visitor and movement | The separately configured visitor starts at the map centre; first-person arrows, WASD and on-screen controls move and turn, with buildings, trees and water blocking movement while decorative shrubs can be walked through. Use an on-screen control and then the keyboard in each interior; in the castle, do this while the clock runs and the scene refreshes. Walk mode forces 1× and replaces the normal map controls; returning restores map navigation. | 🟡 Focused checks cover pass-through park/courtyard shrubs and a solid tree; window acceptance remains |
| Mouse look | Hold the mouse button and drag left and right outdoors and in every first-person interior to look around. A click without dragging still selects its target; dragging does not activate it. Open an overlay and ensure background input is blocked. | 🟡 Connected; running-window check remains |
| Drawbridge levers | When the bridge is closed, use the lever on each side to open it. Verify the bridge state and animation, saving and reloading, and that no manual close occurs while anyone occupies the bridge. | 🟡 Opening, rejection and reload covered by `QueenCourtTests`; running-window check remains. Manual closing is not implemented. |
| Deceased workers | Trigger a death and compare its day/time with the death event, including after saving and reopening. Open an older save with and without a recorded death event; show the recorded time or unknown, never a guess. In the workers tab toggle hiding deceased people next to house sorting, check both sort modes and toggle back; living residents and simulation state remain unchanged. Check labels in all seven languages. | 🟡 GameCore tests cover recorded and unknown times and JSON round trips. Running-window, seven-language, and SQLite checks for this feature remain open. |
| Settings | Edit name, sex and appearance; reject empty or overlong names. Restart and start a new game to check persistence and reset behavior under D-216. At the swing and slide, check that the visible hands and sleeves match the selected skin and clothing colours. | 🟡 Playground appearance and cleanup covered by standalone `WalkInteractionChecks`; window and settings persistence checks remain |
| Yard interactions | In the schoolyard and a house garden with play equipment, approach and click the swing and slide; also use the schoolyard seesaw. Check each interaction lasts at least three seconds, time pauses and restores correctly, the fixed swing frame stays still, and leaving or opening an overlay cancels safely. Inspect the schoolyard fence and ground from both perspectives and check the school door. From several house gardens, inspect the village beyond the fence, including after snapshot updates; verify it does not intrude into the garden, affect interaction or appear inside the house. | 🟡 Schoolyard terrain and a map-based house-garden backdrop are implemented; running-window verification remains. |
| Conversation | Clicking an actual resident pauses time. Five exchanges or Bye close the conversation and resume time, even if it was paused before opening (D-532/D-533). | ⬜ Not verified |
| Conversation instruction layout | Check that the home, work and gift controls fill the same width in the left column, including disabled states and longer translated labels. | 🟡 Implemented; running-window verification open |
| Conversation suggestions | In person and by telephone, choose among three random follow-up lines after the greeting. Confirm the selected line and matching reply appear in order, previously selected lines do not return during that conversation, all seven languages and immigrant replies are correct, local-model fallback works, and Bye and the five-exchange limit still close the conversation (D-620). | 🟡 Implemented; running-window verification open |
| Immigrant language | A fresh immigrant household gets a seeded-random bundled language different from the selected UI language; it remains fixed through save/reload and its house flag is visible. Original adults and children reply in that language by phone and in person through the arrival day and next 179 days. Later-born/adopted children use the normal conversation language; on day 180 the original members do too, and the flag disappears (D-589). | ⬜ Not verified |
| Instructions | Orders take effect when the conversation closes and time resumes (D-531). For divine orders check immediate interruption and the cutoff, earned output, carried goods and money, missed meals and material shortage (D-586–D-588). Interrupt an active divine craft with craft, gathering, farm and go-home orders; check earned product identity, input rounded up, nails consumed per whole product, returned reservations, save/reload and delivery after arrival or death (D-596). Replace active divine and ordinary gathering with a different gathering, craft or farm order while travelling and after collecting; check mixed carried resources, skill attribution, shortage, save/reload and delivery after arrival or death. Send a farmer home while working and during travel; check farm stock, carried food and skill attribution. Send builders, teachers and pupils home before and after their daily work is credited; check wages, construction and learning. Replace uncredited school or construction work with supported orders, including a farm order partway along a route. Check slot contention, same-day replanning and other activity types (D-592–D-594). | 🟡 User confirms residents carry out instructions after the conversation closes, including attending a lesson, going home and work; specific work types were not enumerated. Other scenarios remain unverified, and some activity interruptions and replanning are incomplete. |
| School instructions | Select a teacher or student and a study skill; check school capacity, travelling counterparts, arrival at a displaced place, partial learning, wage and pencil roll, and a single attendance day (D-602–D-610/D-612–D-615). Check interruption, returned property and save/reload, including explicit refusal for an older save with unknowable lesson history. | 🟡 User confirms lesson instructions work. A focused App test covers handing a chosen lesson to a stub host after dismissal; capacity, interruption and save/reload remain open. |
| Return across days | Send a resident home on a long route, including an older saved journey and a household move. Check physical arrival, carried goods and the deferred dinner before and after the next meal; repeat across save/reload (D-595/D-616). | 🟡 Implemented; interactive and save/reload verification open. |
| Seller instruction | Replace a seller's assignment before departure, while travelling, after sales and while returning. Check reservation release and delivery of goods and proceeds, including moves, death and save/reload; a rejected order leaves the world unchanged. | 🟡 Supported paths implemented; interactive and save/reload verification open. |
| Divine gathering contention | While a divine gatherer travels to an object, have another resident or the visitor collect it. Check the gatherer continues the started unit at another available object, including across the cutoff, or returns to sleep only when stock is exhausted. Check earned goods are delivered if the final object is at the resident's home, including after save/reload. | 🟡 Implemented; live and save/reload checks remain open. |
| Go-home availability | Open conversations with residents already home, on their way home, and in an unsupported activity; confirm the disabled go-home control explains the engine's reason in Dutch and English. Check a supported selection still applies only after the conversation closes. | 🟡 Implemented; visual and interaction checks remain open. |
| Interiors | Approach and enter each building type in first person; check walls, room openings, 145-degree interior-door clearance, visible exterior doors on approach, clickable exits and stairs from raised landings, continuous wall headers, and house garden, schoolyard and animal-farm barn transitions in both directions. Click and walk through each reachable door or staircase after approaching it, in both directions and while paused or running; distant and obstructed portals must not activate. Check camera placement and return to the same outdoor position, including after scene refresh; ordinary clock, pause and route-progress updates must not rebuild or flash the interior. Converse only with residents actually present; illustrative room placement must be clear. | 🔴 User reports doors and stairs still fail after relocation to the walls; threshold targets added and school exit, schoolyard and courtyard stair clicks exercised in SceneKit, but full running-window verification remains open |
| House occupant placement | In Walk mode, check idle residents and diners at different household sizes and after scene refresh: their figures must not intersect the walls between the kitchen, dining room and living room. | 🟡 Positions adjusted; running-window verification remains. |
| Interior windows and garden door | In houses, schools and workplaces, confirm window tops align with door tops and wall openings have no gaps. Look through windows from different positions, directions and floors; compare nearby roads and buildings with the village map, check snapshot changes, and confirm the village cannot appear inside the rooms, intercept interior clicks or obstruct movement. Check all visual styles, transitions to outdoors and view from third person. From inside a house look through the glass garden door at that house's garden, including diners and equipment, and check the door still opens and leads into the same garden. | 🟡 Map-backed window views remain; the separate garden backdrop is restricted to the garden. Running-window verification remains. |
| Castle kitchen, dining hall and throne room walls | In Walk mode inspect all walls and ceilings in the three rooms and use the doors to connected rooms. Check that the normal castle popup still has its overview cutaway. | 🟡 User reports a missing wall and ceiling in each room; Walk-only front walls and ceilings added, running-window verification remains. |
| Tower room enclosures | In Walk mode inspect the front wall and tower ceiling in the treasury and bedroom, and use their stairs to the throne room. Check that the popup remains open for its overview. | 🟡 User reports a missing wall and ceiling in both tower rooms; Walk-only walls and eight-sided ceilings added, running-window verification remains. |
| Staff quarters enclosure | Inspect the front wall and ceiling in Walk mode, use the courtyard door in both directions, and check that the normal popup remains open for its overview. | 🟡 Walk-only wall and ceiling added; running-window verification remains. |
| Dungeon enclosure | Inspect the front wall and ceiling in Walk, use the stairs to the courtyard, and check that the normal popup remains open. | 🟡 Walk-only wall and ceiling added; running-window verification remains. |
| Kitchen staff | Watch chefs at their pots in Walk and popup views, including pause, speed and scene refresh. Their stirring is illustrative and must not change stock. | 🟡 Animation added; running-window verification remains. |
| Walk movement speed (D-798) | Check outdoor walking and riding are half their former speeds, indoor translation remains unchanged, and the visitor's indoor gait is slower. Use buttons and held keys in both directions, paused and running; check collisions, doors and transitions, including yards, balcony and courtyard. | 🟡 Changes implemented; running-window verification remains. |
| Walk interior entry focus | Enter a house, workplace, castle and market, then use arrow keys without clicking or moving the camera. Check that overlays and text inputs keep focus until dismissed. | 🟡 Focus requested after attaching each interior view; temporary window and arrow-event checks pass, running-app verification remains. |
| Map rendering performance | Compare responsiveness and motion while paused and running outdoors and indoors; enter and leave buildings, change weather and game state while inside, and check the map refreshes correctly on return. | 🟡 Paused motion updates and hidden-map rendering/rebuilding reduced; running-app performance and transition checks remain. |
| Resume saved visitor craft | Reopen a game with an active craft and enter Walk. Verify the matching workshop opens at its workbench, the action resumes, and Stop settles saved work and frees gathering. Verify an unavailable workshop is settled automatically without an action-busy notice, reported failures, pause and game switching. | 🟡 Recovery path added; focused clock checks and a temporary stone-workshop scene probe pass; real-window and reported-save checks remain. |
| Courtyard exit clicking | Click both gate leaves and their seam within reach, from both perspectives and all styles. Check distant and obstructed clicks, the bridge-open restriction and return outdoors. | 🟡 Click target added; temporary hit-test probe passes, actual mouse and running-window checks remain. |
| Castle balcony Walk view | Inspect both side railings and look over the front railing at the village; check that the floor edge, scenery and return stairs are accessible and coherent from both perspectives. | 🟡 Side walls replaced with railings and existing snapshot-based scenery extended to the balcony edge; running-window verification remains. The scenery is simplified and does not show moving villagers. |
| Indoor third-person perspective | Toggle first/third person inside houses, schools, workplaces, markets and the castle; check the visitor's appearance, walking animation while paused and running, camera clearance, interactions, and transitions between rooms and outdoors. Check that the view stays stable while standing, walking and turning, including near obstacles and after scene refresh. | 🟡 User confirms stable view in all indoor buildings and house appearance and paused walking; remaining checks need running-app verification. |
| Castle Walk flicker | Stay inside the castle in first and third person as the game runs, including room changes, occupant changes and day/night transitions. The normal popup overview must not flash over the Walk view. | 🟡 Castle refresh now keeps the scene and camera; running-window verification remains. |
| Paused outdoor walking | In third person, walk and turn outside while paused; check the visitor's gait animates during movement and stops on release. Repeat while running and across entering or leaving a building. | 🟡 User confirms arm and leg movement while paused; stopping, running and transitions remain open. |
| Castle entrance | Cross the open drawbridge and click the castle door from the castle end at several view angles; confirm entry works, and that distant clicks or a bridge that is not fully open do not enter. Check that the moat water lies below the surrounding ground. Verify both levers remain reachable, and observe automatic closing after 60 in-game minutes, paused time and retriggering. | 🟡 The user reports the door still activates the lever and the bridge appears permanently open. The castle-side lever hit target was moved away from the door; the cause of the reported permanent opening is not established. Manual closing remains unimplemented; renewed interactive verification remains open. |
| House and school stairs | On every floor, check lowered arrows against the right wall, click stairs from up to four scene units away and walk both directions. Confirm the adjacent room door remains accessible, distant or obscured clicks cannot activate a staircase, and descending steps are visibly recessed in a floor opening. Check arrivals while paused and running. | 🟡 User confirms both stair flights, adjacent doors, recessed steps, arrow height, long-distance clicks and obstruction handling in both buildings. Scene rays, reach-boundary checks and dispatch tests cover upward stairs and blockers; OS mouse events, actual SwiftUI transitions and pause/running arrivals remain open. |
| Household storage | Click the refrigerator from nearby and farther away and the chest against the hallway's left wall; check the refrigerator door and chest lid open with their popups and close when dismissed, including while paused. Check actual food and other stock, quantities transferred both ways, backpack and household updates, pause restoration and save/reload. Check empty, insufficient, unidentified stock and save-error states. | 🟡 User accepts refrigerator and chest functionality. Focused App tests cover hinges while paused/running, release and persisted food/wood transfers; unidentified legacy stock and simulated save errors have not been independently checked. |
| Coop food and legacy backpack | Open an empty coop chest with legacy untyped food shown as bread in the backpack. Check it is not shown or deposited as chicken legs, the total still includes it, and real chicken legs transfer without changing type. | 🟡 Correction implemented; running-app verification remains |
| Market and backpack | Approach a market, enter, reach a stall and buy actual goods with visitor funds only through the resident-buyer cutoff (10 in-game minutes before closing); during the queen's final shopping window, visitor purchases are unavailable. Check seller and stock changes, closed or changed offers, and give a selected item to an actual resident, including closing by clicking outside. The backpack button stays bottom-right; when empty it is disabled and shows (0); save and reload without duplicating goods. Check game switches and save errors. | 🟡 Window interaction and save-error checks remain. |
| Animal and playground interactions | Each supported interaction pauses time; animals show a roughly two-second animation and playground equipment animates for at least three seconds. Check the clock and actual target before and after it. Repeat when already paused, with an occluding object, and while exiting, changing tabs or switching games. The previous game's pause state must not affect a different game. | 🟡 Playground timing and input-lock fixes need a window check. |
| Stable horses | In Walk mode inspect all four stable walls, the ceiling, the courtyard door and horse size. Check the normal popup stays open for its overview. Click a nearby horse from both perspectives, including while paused: check the hand/arm, head and ears, sound and return to normal movement. A distant or occluded horse must not react; muting sound must suppress the cue. | 🟡 Walk-only ceiling added; synthesized cue and all visual/interaction checks await running-app acceptance. |
| Farm surroundings | In Walk mode inspect the crop-field fence and gate, walk out through the gate and the existing shed exit, and inspect terrain beyond the field and pasture in different seasons and styles. Walk between barn and pasture in both directions and exit the barn; check that the barn wall still blocks away from the doorway and that there is no blue void below the horizon. | ✅ User confirms the farm changes, including surroundings and passage corrections. Movement checks cover pasture and barn exits, barn–pasture transitions in both directions, and the adjacent barn wall. A temporary field-gate movement probe passed; permanent coverage remains open. Scenery does not depict the village map. |
| Workplace navigation | Enter, navigate and exit each gathering office, hunting office and workshop. | ✅ User confirms wood, iron, stone and hunting offices and woodworker, forge and stone masonry. Scene rays now exercise each exit target; they do not simulate entry, mouse dispatch or traversal. |
| Livestock interactions | In the pasture by day and barn at night, click cows and goats to pet them, pigs to scratch them, sheep to pet them, and chickens to feed them. Check each animal's response, grunt/bleat sounds, both perspectives, pause, reach, occlusion, mute and cleanup, and that production and stock do not change. | ✅ User confirms the farm changes, including livestock interactions. Focused automated regression coverage remains open. |
| Sound effects | Click cats, chickens and mice on the map and in supported walk interactions; each gets one quiet, brief, type-appropriate cue without rapid repeats. Check the two soft hoofbeats occur once when the carriage arrives at the castle. The general sound toggle persists across relaunch/new game and silences animal, carriage and all school-bell cues, including automatic school start/end. | ⬜ Window/audio check |
| Local dialogue | Check a working local model and separately missing, incompatible and resource-constrained model cases. No runtime network is used; failures use example phrases. Assess responsiveness and Dutch quality on the 4 GB machine before claiming it fits. | ⬜ Not verified |

## Front-end regression checks

- Let a new game run on the map: check for flashing and confirm the pond stays
  in the same position relative to the castle and buildings. Repeat while
  paused, at different speeds, after weather changes, and while panning or
  following a worker; fish and bridge animation must still work.
- On a fresh game and a continued game, rotate both map views in each direction
  for a full turn using the 36-degree buttons; drag and use the rotate gesture
  in street view. The horizon must stay level, with follow, pan, zoom and reset
  still working (D-512).
- Inspect roads and adjacent buildings from several angles. Check raised road
  details, house shrubs, resource models, farm and coop footprints, and record
  any obstruction; the user's road report remains open.
- Inspect deer, rabbits, boars and birds outside the village and confirm wild
  gatherable models are hidden inside the village bounds without affecting
  gathering. Compare the wood saw, pickaxe and forge furnace (D-513).
- After the gathering-office additions are implemented, inspect all four
  offices inside and out. Check the distinct iron/stone exteriors, requested
  trade-specific props, hunting-office visibility, existing neon signs and
  daily collected amounts. Confirm decorative objects do not alter real
  gatherables; ask for visual acceptance rather than assuming it.
- Inspect the castle bedroom plants, kitchen pots and utensils, staff bedroom
  partitions, pillows and chests, and throne-room plants, banners, carpet and
  audience. Check the labels make illustrative rooms and audience clear.
- Check the castle popup shows an appropriate icon before the queen, jester,
  visiting workers and each staff group, without obscuring their labels.
- Compare several cats' non-grey coat colours and patterns and grey mice, then
  save and reload and confirm each cat keeps the same appearance (D-514).
- In the school popup, compare people cards to the mockup, check actual
  presence and activities, classroom navigation, and playground movement and
  pause. Confirm the extra classroom-title bar is gone.
- Inspect each animal-farm type by day and night, both map and popup. Check
  pasture fences, enclosed stalls, livestock positions and barn-door navigation.
- In market and castle views, drag in all four directions at different zoom
  levels and confirm the scene follows the pointer; reset restores the camera.
- Rotate around ordinary buildings and the castle, checking recessed windows on
  every side. Check the castle fits entirely on the hilltop and the path joins
  the lowered bridge to the door; check the moat, crocodiles and bridge animation.
- Check all four exterior sides and the interiors of wood offices and coops,
  stone offices and masonry, and iron offices and the forge. Their wood planks,
  brickwork or iron plates should remain recognizable with custom wall colours
  and in each visual style, without covering windows or entrances.
- Check that house gardens connect visibly to their houses and that fences have
  an opening at the path. Compare night lighting at several locations.
- At 18:00–18:30 inspect both indoor and garden dinner choices in suitable
  weather and check that rain, storms and freezing temperatures keep dinner
  indoors. Verify that only residents with food who are actually home appear
  at the table, and that saving and reloading preserves their choice (D-515).
- Inspect bedroom signs without an “Example” prefix and confirm the separate
  explanatory note. For houses with and without children, inspect map gardens,
  garden equipment and clearance from roads, playgrounds and resources.
- At night, check the ground and buildings around several streetlights for
  visible local illumination, including zoomed-out views.
- Inspect actual chicken groups during turns, group moves and when groups meet.
  Check separation and flicker; actual leader following and laying-hen priority
  remain incomplete (D-511).

| Scenario | Expected result | Status |
|----------|-----------------|--------|
| Speed and notifications | At 1× and 60×, check up to three notification stacks with long Dutch/English messages overlay content without resizing it. Expand and scroll a large stack, dismiss individual entries and the whole stack, and check normal and narrow windows. | 🟡 Stack layout needs window check. |
| Demo visual batch | Compare both dungeon cells, balcony vista and other castle rooms, school stairs and classrooms, house garden, gathering offices, coop nests and chicks, market stalls, pond fish and grouped birds with the mock. Confirm animations pause and visible animals and goods match the snapshot. | 🟡 Implemented and integrated; window inspection remains. |
| Popup close and notification severity | Check red X closes each dismissible popup and Escape still works; mandatory initial game selection cannot be dismissed. Check severity colours and text readability in Dutch and English, light and dark mode. Confirm the accepted notification positions and full-width content remain unchanged. | 🟡 Implemented; window inspection remains. |
| Coop and outdoor birds | Confirm the smaller coop clears neighbouring buildings and starter, partially filled, and full coops have distinguishable birds outdoors by day and indoors at night (D-501), subject to reachability; check chicks remain near their mothers. | 🟡 Focused engine checks pass; visual verification remains. |
| Top bar and speeds | Check equal-height, top-aligned weather, clock, speed and settings controls at normal and narrow sizes. Drag the speed slider to intermediate integers and use every preset including 20×; pause, save and reopen to verify the selected speed persists (D-503). | 🟡 Running-window inspection remains. |
| Village name and navigation | Confirm tabs fill the width and remain usable in a narrow window. Rename the village in the header, reject blank and over-20-character names, and confirm the new name appears after save/reload and in saved games. New games receive seeded funny names (D-504). | 🟡 Running-window and save/reload inspection remain. |
| Popup backdrop and clock | Opening and closing each popup must not resize or reposition the map; popup sizes remain unchanged. The clock and every top control remain visible and usable, including pause, every speed and settings. Check backdrop dismissal, Escape, close buttons, navigation, saved-game and chicken confirmations and scrolling at 700×480. Initial game selection remains mandatory. | 🟡 Reported top-bar mismatches are addressed; popup overlays, confirmations and their interactions still need window checks. |
| Settings and saves | Navigate settings sections, change settings, start or switch a game, and confirm the exact current state is saved. | ⬜ Window check |
| Map, streets and parks | Check the park count is `ceil(houses / 5)`; sidewalks are three times their former width; the central square has one streetlight at each of its four corners; one streetlight remains for every three street-side buildings, including when building space is scarce; and booths and lamps occupy sidewalks. Confirm pedestrians prefer sidewalks and go around those fixtures, while animals do not use pedestrian routing. | 🟡 Four square-corner lamps and the streetlight quota have focused scene/layout coverage; integrated-window and night-illumination checks remain |
| Walk controls | In walk mode, press Space while seated to leave the bench, and press Space while standing to jump. Confirm indoor jumping remains blocked and existing movement/bench controls still work. | 🟡 Focused jump-state tests pass; keyboard behavior needs a running-window check |
| Map and interiors | Pan, zoom, rotate and reset the map; navigate school and house floors and doors and reset interior views. Confirm selection and navigation do not change simulation state. | ⬜ Window check |
| Popup title editing | For each renameable entity popup, click its title to edit, save and cancel; check validation, save/reload and unavailable or dead entities. Building type stays immediately next to the non-editing name on the title row, including short names; long names do not push it onto another row. At wide and narrow widths, appearance controls share the title row only when they fit, otherwise move below; the close button remains accessible. Check both languages and long names. | ⬜ Window check |
| Detail tables | Named workplaces show their building type; coop animals show their type and name without expanding a row. Check Dutch and English. | ⬜ Window check |
| Tab table layout | Check all tab tables use available width, have aligned headers and readable rows; verify Dutch and English at normal and narrow sizes, including horizontal scrolling and controls. | ⬜ Window check |
| Worker identity | Check each worker has the same adult, child or baby icon as in Houses, followed by blue male or pink female text and the editable name; no separate sex label appears. Check the adult/child classification is labelled Age in both languages, renaming and navigation. | ⬜ Window check |
| Worker card alignment | Check identity, skills, and home/workplace begin at the top of each card, with readable long names and controls at narrow and wide window sizes. | ⬜ Window check |
| Building card identity | Check name, status and far-right navigation appear in that order on the top line, status aligns with today's production below and duration omits “+ today”. Chicken coops appear in their own tab, not Buildings. Check long names and editing at narrow and wide sizes in both languages. | ⬜ Window check |
| Building assigned workers | Check the assigned-workers heading appears on the card's top line and workers appear below it in the second column, including person icons and navigation; verify empty workplaces, missing worker data and long names without clipping in both languages. | ⬜ Window check |
| Farm cards and popup | Verify all eight type icons and names, the inline type label and visibly widened dropdown, care status directly above completed days without work, and the inline production label and amount with milk, chicken leg, meat, cheese, wool, bread, fries or popcorn icons for the corresponding type. Check the stock shed icon, true/false/unavailable care states and upgrade status at normal and narrow widths in both languages; product icons do not represent separate resources. Verify farms and horse meadows have separate headings and independent empty states; meadow cards show horse counts, not farm production. Change type, rename and navigate in an editable game; check changes survive reload. Check the field, pasture/barn selector and doors, feed and water troughs, barn props and worker list. Farmers appear outside only when stationary at that farm; travelling or at-home workers remain listed with their actual activity and location. Open livestock farms by day and night. | ⬜ Window check |
| Farm map and door signs | Verify each plant and animal farm has a visible shed alongside its crops or animals, fits its cell and opens the correct popup, including in snow and after appearance changes. Check exterior doors have exit signs and doors to gardens, playgrounds and pastures have distinguishable outdoor-area signs; signs and doors navigate correctly in both languages. | ⬜ Window check |
| Coop table layout | Check blue coop cards fit without horizontal scrolling at narrow and wide sizes in both languages, with no column-header row. Verify the top row has a bold name, Broody or Not broody aligned above the labelled egg counts, and far-right navigation; a broody coop has no separate broody label below the table. Check a coop without a broody hen and building/upgrade statuses, rooster and hen icons and their male/female markers in both count and name columns, visible chick mother names, individual trash buttons, long names, inline editing, visible add controls and removal confirmation without a warning. | ⬜ Window check |
| Empty coops and removal confirmation | Check localized no-rooster, no-hens and no-chicks messages; open and cancel or confirm removal from the tab without a blank popup behind the confirmation. Also verify confirmations opened over another popup retain that popup and backdrop. | ⬜ Window check |
| Rename coop animals | Rename rooster, hen and chick from the coop table; reject empty or over-20-character names, allow duplicates, preserve historical facts and update mother names. Save and reload (D-225). | 🟡 Focused engine test passes; window and SQLite checks remain. |
| Add chicken coop | Add a coop from the coop tab, confirm it appears on the map and in the table immediately with one rooster and three hens, without spending resources; save and reload and verify its animals and position (D-499). | 🟡 Focused engine tests pass; window and SQLite checks remain. |
| Edit household cats | Add up to five cats and verify the row height stays unchanged, with the count left of the add button and aligned with daily output. Rename by clicking a name, cancel by clicking outside or Escape without a cancel button, and remove using the trash button and confirmation. Check long names, scrolling, validation, reassignment, save/reload and historical names (D-494/D-500). | 🟡 Focused engine tests pass; window and SQLite checks remain. |
| Household stock and daily output | Verify the icon and daily collected/produced label are understandable in both languages and distinguish resident output from current stock. | ⬜ Window check |
| Generated personal names | New starter and child names match their recorded sex; existing saved and player-chosen names are unchanged (D-491). | ⬜ |
| Gatherables on map | Trees, iron, stone, plants and wild animals match the snapshot's object IDs and positions, disappear when gathered and reappear on replenishment; map visibility does not grant discovery (D-492). Check wild-animal legs connect to their bodies and stable object IDs give varied facing directions; idle chickens also face varied directions. Check save/reload and older snapshot decoding. | 🟡 Source changes vary animal heading by stable ID and adjust deer legs; visual and save/reload checks remain |
| Add household cat | Adding a cat is free, preserves globally unique generated names and cannot exceed five assigned cats; verify full houses, save/reload and automatic assignment (D-494). | ⬜ |
| Edit coop animals | Add/remove each kind for free; reject a second rooster and additions at 15 or more animals, choose the chick's mother from entries prefixed “Mother”/“Moeder” (including duplicate names), remove a broody mother and check her egg and orphan chicks, and save/reload a coop above 15 (D-495/D-496/D-521). | ⬜ |
| Coop foraging fallback | With no reachable house-side location, check a reachable coop-side location is used; with neither available, birds stay inside without a simulation error (D-498). | ⬜ |
| Farm construction and housing | In a fresh village with food shortage, check a farm can be built instead of repeatedly consuming materials on houses that cannot create a usable slot; check housing that can create a slot still takes its decided priority (D-425/D-487). | 🔴 Seed-42 farm construction regression currently fails; fresh running-game inspection remains. |
| Knetterveen work and market | From a safe copy of the day-50 save, follow adult choices, household material reserves, queen purchases, house and workplace upgrades and the first farm through construction, staffing and food delivery. When desired market goods are unavailable, check residents choose feasible work, gathering or study rather than wait; also check goods selling out during travel and save/reload (D-910/D-912). Once implemented, check that all workers, including teachers and restaurant workers, return within one hour including travel, that bus travel is considered, and that construction and production count a full workday on return (D-913/D-956). | 🟡 After the seller-reservation change, a copied day-50 state replayed to day 75 without a reported simulation failure or negative household food; a house upgraded and a farm was built and produced food. An adult was unassigned on days 56 and 64, workplaces stayed at level 1, and remaining market cases and running-app inspection remain open. |
| Mood and assigned work errands | Compare neutral, happy and angry production for assigned gathering and crafting; change mood partway through and save/reload. Check material and nail accounting when crafting ends or is interrupted. For assigned farm and craft workers, compare progress after a market errand with uninterrupted work, including existing carried output, mood changes and save/reload (D-823/D-956). | 🟡 Focused engine diagnostics cover these cases; running-game inspection remains open. |
| Interiors and school | Check the school bell and subject decorations, bedroom walls and transparent doors, and the child-only garden equipment. On every house and school floor, check rooms take approximately 70% of the depth and the hallway 30%, with clearance between stairs and room doors, 50%-opacity front walls and doors in those walls rather than the partitions; rooms and occupants remain visible, and floor, garden, playground and exit navigation still work. Check the sideways sofa faces a TV. For houses with two parents and several children, including children becoming adults while still at home, check parents share a bedroom and every child has a separate bedroom; visit the additional attic floor using both overview and Walk navigation, and verify house capacity is unchanged (D-872). Inspect children of both sexes at skill-based ages 4 and 5: under 5 gets a crib and baby toys; 5 and above gets a bed, desk and older-child toys. Check unknown age and sleeping poses; room assignments shown as examples must not be presented as engine facts. | 🟡 App stair and castle-door raycast regression tests pass; geometry, full navigation and visuals still need a window check. Older saves can have incomplete family data, so identification of adult children is not guaranteed in every household. |
| Walk visitor gathering (D-538/D-540/D-542/D-573/D-574) | For each supported map resource, check the compact centered progress bar visibly counts down all 15 real seconds, including while paused and at night; there is no stop button. Check the visitor's figure visibly works while gathering. Walk beyond reach and verify immediate cancellation with no reward, then stay nearby to completion and verify the selected object is removed and 10 matching units enter the backpack. Contest the object with a resident; verify no duplicate rewards or visitor chests. After reload, check the saved object resumes when selected, and selecting another object cancels the stale action without reward and starts the new one; the action-busy notice must never appear. Check game switching and save errors without risking existing saves. | 🔴 User reports progress closes almost immediately even while standing still, gives no items and leaves a blocking action; cause remains unverified. A recovery button was added for a suspended action. |
| Speurtocht (D-625–D-645/D-662–D-667/D-673/D-675) | Enable the setting, wait for 07:00, and check ten quests, normally at least three and at most 60% find quests. Across multiple days check that the 30-object pool supplies varying recognisable models matching their names and icons, and that older saved items still display and collect correctly. Check house floors, at most 50% outside the village even after boundary changes, and at most two objects visible from any Walk viewpoint without visibility filtering. In map mode outdoor objects must not be selectable or collectible; in Walk collect them and check the two-second reward and backpack. Exercise eligible collect and do actions, wrong targets and cancellations; verify rewards once, shortage fallback, random daily mix, night, 60×, save/reload, game switching and practical placement/reach. Check the panel and both buttons form one box. | 🟡 Previous isolated generation and action probes cover supported types. The new generation/placement rules, object models and running-window verification remain open. |
| Walk workbench (D-298/D-539–D-543/D-699–D-711) | At all three workbench types check product selection, skill thresholds, material guidance, fixed starting levels, one-item duration and reservation, interruption, pause, tab switching and save/reload. Check the nail requirement above woodworking skill 20 and old active actions without nail tracking. Check the visitor's animation and its cleanup. Check old continuous actions settle under their old rules, and ordinary/divine resident interruptions separately. Verify backpack and persistence errors. | 🟡 Established products are selectable; engine checks cover skill gating, crafting, nails, reload and house storage. New specific subcategories and running-window checks remain open. |
| Hotel and overnight stay (D-765–D-770) | Inspect the exterior and hotel entry in the buildings list; open it from the list and map, verify unbooked rooms are dark, click both overview stairs to change floors and check that no hole exposes empty space below. In Walk mode inspect reception, both lounge corners, front windows on the upper floor and actual village views, ceilings, side stairs, the lined downward opening and arrows. Check that the lounge, hall and booked room lamps illuminate their interiors at night and respond to daylight. Navigate the stairs by clicking and walking; change floors by stairs and menu and check the whole scene is visible immediately. Click the outside door and use the outside control from the lounge, hall and booked room, locally and remotely. Inspect the legibility and correct room target of all numbered doors on every floor, room furnishings and every chair. Book once, verify the assigned room and 10:00 next-day deadline, reject access to other rooms, then sleep from the booked bed while paused and at a non-1× speed; check the figure lies under the duvet, the scene does not flash during weather changes, normal simulation reaches 07:00 within five seconds and pause/speed are restored. Stay in the room through 10:00 and verify forced checkout to the hall, visible angry attendant, animation and locked room. Check booking/location after save and reload, room rotation, deterministic placement on an older save, and that impossible placement leaves its original save unchanged. | 🟡 User confirmed sleep timing and 10:00 hallway placement; revised presentation, lighting, sleeping figure and scene refresh require renewed interactive verification. Save/reload acceptance remains open. |
| Bycatch and specific items (D-687–D-712) | Verify seeded fruit-tree appearance and one fruit when felled by residents and visitor, winter visibility, reload in transit, household arrival/death and overflow, wool production and delivery, piece counts and whole-item consumption/transfers, legacy save migration, product-specific household storage and phone requests, and one-item workbench crafting including interruption, pause, tab switching and old active actions. Preserve existing item effects, other food totals and unrelated gameplay RNG. | 🟡 Focused fruit-tree, transport, visitor commerce and contract checks pass; additional guards and gift test await a rerun, as does interactive verification. Wool, single-item crafting and legacy aggregate egg-stock normalization are partially implemented; whole-item flows, visitor-item migration and other items remain open. |
| Walk school bell (D-537/D-540/D-544/D-575/D-581) | Approach and click each visible part of the map exterior bell and the schoolyard bell, then check the inside bell. Verify each completes an active bell quest once and the visitor rings with sound for two seconds; the school-start bell also sounds at 07:00 and school-end bell at 14:15, including outside walk mode. Check whether an actual teacher is inside after a click; if present, the teacher leaves, reacts for two seconds, returns and resumes the interrupted task. Check camera framing with a clear and obstructed school entrance, no teacher, pause, cancellation, disappearance and game switch. | 🟡 Focused App tests cover closest-hit/reach targeting, fresh-presence boundary, two-second interaction timing, cancellation, transform restoration, scene-refresh continuity, and scheduled start/end crossings including day boundaries. An isolated scene probe checks alternate camera clearance; running-window framing, audio, teacher movement, time continuity, yard-bell quest completion and acceptance remain open. |
| Walk market boundary | Reach and select the exit gate from inside, return to the same outdoor location and verify nearby hedges do not obstruct it. Check reachability and selection of stalls as well as gate clicks at different camera angles. | 🟡 Gap and eye-height gate target adjusted; window verification remains. |
| Coop and gathering offices | Check roosts, nests, broody hens, visible indoor birds, straw and office equipment; confirm exit doors close their sheets. Check day/night transitions without duplicating foraging birds. | ⬜ Window check |
| Coop popup details | In an editable game, inspect day and night, a broody hen, chicks and birds outside. Building and egg panels are stacked on the left; the complete animal list is on the right. Verify labelled egg counts and each bird's type, name, mother when known, broodiness and actual inside/outside location; unknown IDs show unavailable. No worker-capacity or idle-care state should be implied. Verify renaming and exit navigation. | ⬜ Window check |
| Coop run and contents | Inspect the road-facing run and set-back coop beside neighbouring buildings; select the coop from the map. Resume a daytime game and observe real outdoor chickens turning, pecking and moving; verify pause and speed. Confirm that each chicken's color is consistent through the exterior window and from inside the coop. Check feed and water are below their trough rims and actual uncollected eggs appear inside nests without counting incubating eggs twice. Check the isolated egg fixture before collection changes the live stock. | 🟡 Interior bird palette is aligned in source; focused and running-window checks remain |
| School occupants and worker navigation | In school, select a present student, teacher and playground child and check the illustrative floor and marker; check the empty state. From the workers tab go to a person at home, at school, in another workplace and on a journey; verify the destination and map centre match the current snapshot, including the first time the map opens. | ⬜ Window check |
| Broody coop family | During every day and night of incubation, confirm the broody hen sits on a nest and her chicks stay close inside, including after loading a save made with her outside; once the egg hatches they can forage together again. Check feeding for half an in-game hour in the morning and evening once its timing is decided and implemented. | 🟡 Engine regression added; window check and feeding remain. |
| Map size and rotation | Compare model heights without accessories: cat 50%, adult chicken 40%, chick 20% and child 70% of an adult puppet, including at a market. Rotate repeatedly through full turns in street view using every supported gesture; the camera stays upright. Verify overview, reset, follow and pan. | ⬜ Window check |
| Castle rooms | In Walk mode, check that each door leaf fills its wall opening, the perimeter walls are opaque, and the rear double gate has no large gaps. Click each reachable door both ways: throne room left to dining hall right; dining hall left to kitchen right; throne room right to courtyard left front; kitchen left to courtyard right front; courtyard left rear to stable and right rear to staff quarters. Check the courtyard stairs visibly meet the floor and navigate to the dungeon, and that the smaller carriage leaves a clear route around it. Enter via the open bridge and courtyard rear gate, and exit through that gate; a closed bridge blocks exit. Verify the throne room has no exterior door and Walk mode has no upper-right room-name/instruction card. | 🔴 Focused tests miss castle portal doors and find a camera-position mismatch; user previously reported the bridge remains broken. Scene geometry changes are present, but no running-window acceptance is established. |
| Castle popup stairs | Inspect all ascending and descending stair openings in the castle popup, including the throne room and courtyard. Check the background does not show through, the cutaway remains unobstructed, and each stair still navigates to its destination. | 🟡 Back walls added; running-window verification remains. |
| Castle balcony view | Check the miniature village in popup and Walk views shows outdoor residents, removes them when they go indoors or die, and refreshes when visible residents, roads or building appearances change. | 🟡 Snapshot-driven presentation added; running-window verification remains. |
| Royal carriage and stable (D-550–D-552/D-556/D-560) | Check two horses, the seated guard and gold carriage while travelling and parked at the castle or visited building; check road reachability, original trip duration, bridge and save/reload. Check both new outbound and return legs cross the bridge straight before turning, and a missing or blocked approach prevents a new leg. Check a return with the bridge closed and a long crossing at timer expiry. Verify diagonal road connections elsewhere and ensure the route avoids blocked building/water corners. Load a pre-carriage trip and confirm its destination, position, progress and remaining time persist; confirm a new leg uses the carriage and keeps its route. Check the three equipped stalls, longer stall walls, floor hay, lamps, decorations, third horse during trips, keeper hours and bedroom. | 🔴 Return now requests the bridge before its approach; safe bridge occupancy and expiry remain unresolved. |
| Coop management (D-554) | Confirm the first coop cannot be removed, no more than five additional coops can be added, and removing an additional coop removes its chickens and eggs without affecting other coops. | 🟡 Focused engine/UI tests pass; window check remains |

## Core test scenarios

Statuses: ⬜ not run · ✅ pass · ❌ fail · ⚠️ blocked by a design decision (none at the moment; all specs are decided).

| ID | Scenario | Expected result | Status |
|----|----------|-----------------|--------|
| T-01 | Fresh start | Day 1; 4 adults (2 male, 2 female); 2 houses, each with one male and one female starter (D-141); distribute the starters and professions randomly subject to that constraint (D-145), reproducibly for the same seed. Main building, school, market and 4 gatherer/hunting offices are level 1; no farm (D-502). | 🟡 Verify market operation and appearance in the running app. |
| T-02 | Starting skills and money | Wood, iron, stone gathering and hunting starters have their respective skill at level 10; all four have building 5. Each receives 100 coins, pooled into 200 coins per starting house before initial tax; apply exemptions and tax normally (D-146/D-238/D-246/D-319) | ⬜ |
| T-03 | Daily activities | A chosen work/study task lasts a day; market buying costs no time (D-33), and eligible children may play after school (D-87). | ⬜ |
| T-04 | Learning | Student earns nothing; full-day learning follows D-258/D-259. A child becomes an adult at level 10 in any skill; adults can work at level 1 (D-77). | ⬜ |
| T-05 | Skill display | Every worker's skills are visible and match the save | ⬜ |
| T-06 | Birth | Normal birth prerequisites include a male and female, a spare resident slot and one day's food for all current residents and the prospective child, with no separate money minimum (D-327); sex is random and fixed, and the mother cannot work on the birth day. Extreme strictness permits the queen to force a child even when the woman is the only adult. | ⬜ |
| T-07 | Child becomes adult | A child becomes an adult upon reaching level 10 in any skill, including building efficiency; level 9 does not suffice. An adult can work at level 1 (D-77) | ⬜ |
| T-08 | Starvation | A villager dies immediately on their fourth consecutive missed meal, regardless of household money; a complete meal resets the count and the queen cannot die (D-165). | ⬜ |
| T-09 | Homelessness | Worker without a house for 2 days dies | ⬜ |
| T-10 | Upgrade progress | A builder may work on the same construction or upgrade on consecutive days but need not do so (D-85); two idle days lose progress and paid materials (D-322). Check D-268 contributions and D-311 base duration, including multiple builders and idle days. | ⬜ |
| T-11 | Worker slots | Gathering/crafting buildings and farms: 1–5 → 1, 6–10 → 2, 11–15 → 3, 16–19 → 4, level 20 → 5; test every boundary and never exceed capacity (D-78) | ⬜ |
| T-12 | Collapse | Unused building collapses after 2 days (market yes; school never; main never; house only when no workers live in it for 2 days, D-31/D-36); workers/inventory handled sanely | ⬜ |
| T-13 | Queen | Never dies, never works, eats 20 food/day, starts with 100 food and no other goods, has unlimited money and no spending limit, and injects currency alongside chest finds (D-43/D-44/D-84/D-91/D-320) | ⬜ |
| T-14 | First market | Market appears once resources allow; trading happens only after it exists | ⬜ |
| T-15 | Money | No negative budgets or wallets; queen spending and worker income balance as designed; no runaway inflation over 30 days | ⬜ |
| T-16 | Persistence | Normal quit/relaunch restores the exact saved clock and state without duplicate events; no game time passes while closed (D-82/D-211). Game-over restoration is covered by T-22 | ⬜ |
| T-17 | Mid-day crash | Kill the app during a normal day; restore the latest successful completed-day, exact or game-over save without corruption (D-211) | ⬜ |
| T-18 | Time | One day = 15 real minutes at 1×; pause stops progress; speed changes do not change outcomes (D-774) | ⬜ |
| T-19 | UI columns | Workers, houses, buildings and main building show every column required by lines 125–150 | ⬜ |
| T-20 | Readability | A new viewer can answer "who is doing what?" and "is anyone starving?" without help | ⬜ |
| T-21 | Soak 30 days | No crash, no negative resources, population/economy plausible, UI responsive at 1× and 60× | ⬜ |
| T-22 | Last villager dies | Show game over immediately when no adults or children remain alive, while the queen remains alive (D-148/D-151). Offer a new game or viewing the village (D-149); starting over requires confirmation and retains the old selectable game and backup (D-150/D-210). Reopening restores game over and the post-death village (D-152). | ⬜ |
| T-23 | Development Mac | The app builds and starts on the development Mac; no save or build output is in git. The second Mac is not involved (D-469). | ⬜ |
| T-24 | Coop capacity and animals | At 15 or more animals reject manual additions, allow removals, and permit additions again below 15; hatching can exceed 15. At most one rooster; map distinguishes hen, chick and rooster, with each chick near its own mother even after renaming (D-55/D-521) | ⬜ |
| T-25 | Egg production | Test seeded 33% per hen/day; no eggs from rooster; show laid-today count and uncollected stock per coop (D-55) | ⬜ |
| T-26 | Egg collection | Workers collect autonomously at the end of their working day; no manual pickup, payment, queen pickup or overdraw; each egg adds 5 food to collector's house (D-55/D-83). | ⬜ |
| T-27 | Broodiness and hatching | Eligible hens have a 10% daily chance to brood an egg laid by another hen for three days; the egg hatches into one chick, including at or above 15 animals and after restoring a saved waiting egg. Chickens cannot die and eggs do not expire (D-351/D-352/D-395/D-521). | ⬜ |
| T-28 | Animal UI and night | House cats header matches its cells; new cat has a random editable name; coop table has no detail block; at night the coop interior shows its own birds even though they are absent from the map; night light is visible in actual house windows (D-48/D-55/D-56/D-428) | ⬜ |
| T-29 | Chicken persistence | Save/reload preserves coop and animal identities, mother relation, egg stock and counters, and seeded continuation (D-55) | ⬜ |
| T-30 | Generated names | Every generated name is random; creation never requires a rename. Optional renames appear consistently across views and survive reload; identical seeds reproduce generated names (D-58) | ⬜ |
| T-31 | House and coop tables | House columns match the requested order; residents/cats are vertical; sort level descending. Coop columns match `specs/chickens.md`, names/counts are vertical, and remaining capacity includes rooster, hens and chicks. Incubating count stays unknown until D-57 is resolved | ⬜ |
| T-32 | Foraging and map people | Coop animals may forage near houses even below 15 animals (D-501); groups normally contain at most three, but a hen and all her chicks always remain in one group even when it exceeds three. Each group has an equal seeded chance of selection for movement, regardless of size; blocked directions are retried until an accessible one is found, or the group stays put if none is available. Check movement, blocked directions and save/reload for a hen with three or more chicks; animals are inside at night. No anonymous people appear on the map (D-55/D-501/D-470/D-477/D-479). | ⬜ |
| T-32a | Egg collection visits | Each adult independently has a seeded 50% chance per day per coop of selection and may visit that coop at most once, at a random time from 07:00 inclusive to 18:00 exclusive; collectors receive available non-brooded eggs in actual arrival order, with saved seeded random order for simultaneous arrivals, at most four per visit. A busy adult waits for the activity to finish and skips the visit if they cannot return by dinner. Verify selection, ties, household credit, deadline boundaries and save/reload (D-395/D-471–D-478). | ⬜ |
| T-32b | Egg laying time | A hen that lays may do so at a seeded random time anywhere in the 24-hour day, including at night. Verify boundaries and deterministic save/reload; the daily laying chance is unchanged (D-475). | ⬜ |
| T-33 | Mice and cats | Seeded 2% daily draw at 19:00 selects an existing house entrance; no house means no spawn. Uncaught mice can accumulate but die after two missed nights; test cat catches, pause, speed and save/reload (D-60/D-178/D-202) | ⬜ |
| T-34 | Mockup animal controls | Add and remove cats, hens, chicks and the optional rooster; no rooster can be added when one exists or the coop is full. Removing a mother leaves her chicks without a mother and never reassigns them; adding a chick requires a hen. Verify capacity and map update without recreating removed animals | ⬜ |
| T-35 | Mockup buttons and tab links | Clickable tab-panel fields appear and work as keyboard-accessible buttons; selected tab is reflected in the URL and restored by reload, direct link and back/forward. Reload does not persist mock data edits | ⬜ |
| T-36 | Gatherable map objects | Start with four per kind; show two collected per working gatherer and one replenished next day, while unused kinds gain seeded random 0–4. At 0 or 1 available, select another activity instead of partial gathering. Test multiple days, pause/speed, competing workers, household/strictness effects and zoom. 20 units per two objects applies to D-40 gatherers. | ⬜ |
| T-37 | Mockup coop removal | Cancel leaves the coop, animals and eggs intact; confirm removes them from the table and map without changing other coops. Removing the last coop hides it on the map; adding one restores it | ⬜ |
| T-38 | Name length | Generated and edited names across all entity types contain at most 20 grapheme clusters (D-64). Accept 20, reject 21 with feedback and preserve the original; count composed characters as one | ⬜ |
| T-39 | Map extent and discovery | Zoom out to reveal surrounding terrain and generated resources beyond the village; pan and zoom without changing resource state. Resources outside sight remain present and cannot be gathered until discovered by walking (D-65). | ⬜ |
| T-40 | Gathering skill and sight | Radius is `1 + (effectiveSkill − 1) / 13` standard house-widths: verify levels 1, 14, 27 and 40 yield radii 1, 2, 3 and 4, including relevant tool boosts and cap (D-67/D-273). | ⬜ |
| T-41 | Gathering skill growth | At day end, perform one seeded 1% roll for the corresponding skill per gatherer who actually collected a resource; success adds one level, failure adds none, and no collection means no roll (D-68/D-71). At level 40 a success has no effect. Verify deterministic save/reload (D-70/D-73) | ⬜ |
| T-42 | Resource object cap | Each kind is capped at 50 world objects, including undiscovered objects. Verify replenishment at 49 and 50, truncated random growth, independent caps per kind, space freed by collection, unchanged rates for different populations, and unlimited stored resource units (D-47/D-69/D-323) | ⬜ |
| T-43 | Crafting skill and building growth | Each crafting worker gets one seeded 1% skill roll after a worked day; failed rolls and capped skills do not count. Process rolls in stable worker-ID order. Count every actual gain, including several in one day; every five upgrade that building once without extra time/resources and reset the counter. Verify independent buildings, rollover, maximum and counter/RNG save/reload. At maximum discard the counter and stop counting while workers can still gain skills (D-72/D-250). An automatic upgrade completes an ongoing builder upgrade and clears its progress; simultaneous completion gives one level (D-251). Paid materials remain consumed (D-322). Without necessary input choose another activity and do not roll for work not done (D-260). Builders' gains count for their target building (D-261) | ⬜ |
| T-44 | Skill maximum | For all 11 skills and each learning route, allow level 39 to reach 40 but never exceed 40. A successful roll at 40 changes nothing and does not count towards a crafting building upgrade. Tool effects expressed as effective skill levels and pencil gains cannot exceed 40 (D-70/D-72/D-73/D-252). | ⬜ |
| T-45 | Hunting yield | Each collected wild animal gives exactly 20 food to the hunter's household; two animals give 40, independently of farm production (D-74) | ⬜ |
| T-46 | Farm yield and broodiness | At main-building level 1, per farmer: skill 1/workplace 1 → 70 food; skill 40/workplace 20 → 840. Verify D-76/D-342/D-776 and per-worker rounding at all 40×20 combinations, sum different workers and check all farm types yield equally at matching skill and level (D-303). Check shovel effective-skill boost and cap (D-304). Chicken farms produce no separate collectible eggs and do not become broody under the standalone coop rule (D-75/D-337). | ⬜ |
| T-47 | Crafting yield | At main-building level 1, per worker, 10 input produces 10 at skill/workplace 1 and 50 at skill 40/workplace 20. Check all 40×20 combinations against D-76/D-342, round each worker before summing and produce nothing without enough input. | ⬜ |
| T-48 | Crafted goods | Check skill thresholds, prices and effects; each D-76 output unit produces one item, with 10 relevant raw units per worker/day. At wood-working skill 20 no nails are needed; at 21 consume one per item, and with insufficient nails produce nothing and choose another activity. Level-1 decorations cost 100 base coins and have no gameplay effect (D-297–D-299). | ⬜ |
| T-49 | Furniture and family | Five added furniture items per house resident trigger a house level and reset the counter, subject to the level-10 maximum. At level 10 discard the upgrade counter and stop counting while retaining the furniture and other D-80 effects (D-292). Verify increased child desire/risk and D-81 family-transfer intentions. | ⬜ |
| T-50 | Communication and queen | Check desire for household support, earnings, craft and workplace growth; demand/input communication varies with strictness. Very strict queen never forces a woman with two children to have another (D-81). | ⬜ |
| T-51 | Gathering chest | Roll a seeded 0.5% chance for each object actually gathered, not for uncollected objects; each success credits 1,000 coins to the finder's current household at collection, repaying its housing-tax debt first. Check multiple objects and workers, no find, repeated success and deterministic save/reload (D-84/D-296). | ⬜ Automated: `HousingFinanceTests.gatheringChestReceiptRepaysDebtBeforeBudgetCredit`; broader chest scenarios remain manual |
| T-52 | Queen market priority | With scarce stock, interested workers buy before the queen; no market means no queen purchases, and empty or fully sold stock cannot be bought. Roll an independent seeded 75% chance per remaining offered unit, charge its actual price and confirm no spending cap (D-86/D-91/D-318). Verify deterministic save/reload. | ⬜ |
| T-53 | School and playground | School runs from 07:00 until 14:15 (D-87/D-184). Check learning only in that window, no learning through play, attending children playing after school and leaving in time for dinner, no adults on the playground, and no market purchases by children (D-481). Students learn one skill per day; children do not work (D-257/D-792). | ⬜ |
| T-54 | Building empty status | A house is empty only with zero assigned residents, including when residents are away; an assigned child makes a child-only house nonempty and prevents collapse from vacancy (D-144). Workplaces are unused on days when nobody works there; assignment without work does not count. Re-evaluate at the D-88 events and check timing, resets and collapse exceptions in D-281–D-289, including coops. | ⬜ |
| T-55 | Craft inputs and capped pencil gain | Wood, iron and stone crafts use 10 units of their respective raw materials; woodworkers above skill 20 also need one nail per output item, with no other ingredients (D-298). Children cannot buy pencils at markets; a pencil skill gain cannot exceed level 40 (D-73/D-87). | ⬜ |
| T-56 | Wildlife and hunting | Wild animals yield 20 food regardless of type; workers cannot hunt chickens, cats, mice or farm animals. Fish have no gameplay effects. Farm production and collected coop eggs remain available; chickens cannot die (D-74/D-89/D-351). Crocodiles are dangerous only when a character swims in the moat (D-343). | ⬜ |
| T-57 | Mice and household food | Each night seek the nearest village house with at least 5 food, choosing randomly among equal distances; eat 5 or miss the night. Two consecutive missed nights kill the mouse; eating resets the count. Verify travel, ordering and seeded continuation (D-178–D-194/D-203); absolute speed and routes depend on shared travel rules | ⬜ |
| T-58 | Queen strictness scale | A new game defaults to friendly autonomous decisions; verify the relative intervention types at each specified level (D-90). proposed additions are not expected behavior. | ⬜ |
| T-59 | Queen two-child policy | At more strict, prevent adding a child to a house already containing two. At very and extremely strict, intervene only when there are more than two children; evaluate daily, on strictness changes and when a child joins (D-100–D-102). Test D-92 charges at 0, 999, 1,000 and above 1,000 coins: payment goes to queen, with no shortfall debt (D-237). Choose by D-94–D-99 with D-103 destination rules. Verify seeded reproducibility. | ⬜ |
| T-60 | School and adulthood priorities | A child may have multiple skills at level 9 without adulthood; reaching 10 in one skill makes them adult (D-77). Friendly learning may favor breadth; extreme strictness most likely favors one skill to 10 for earlier departure and production (D-93). Verify school window and retain open learning-rate and assignment details | ⬜ |
| T-61 | Child-only transfer destination | After a queen-directed transfer to a house without an adult, the separate one-day parentless and two-day no-adult timers can apply. An unrelated adult assigned there prevents parentless death without adoption, payment or adoption food check. Process a completed adult move at either deadline first (D-103–D-105/D-111/D-112/D-114/D-334). | ⬜ |
| T-62 | Adoption fee availability | Official adoption requires the full 100-coin fee and the food condition. An adult resident prevents parentless death even when the household cannot afford or complete adoption (D-109/D-116/D-334) | ⬜ |
| T-63 | Moving household stock | A newly adult child takes 100 food from their old household when first moving; below 100 they wait. Other movers take no food; no mover takes money or materials (D-781/D-427 Q12). | ⬜ |
| T-64 | Adoption after move | For an optional official adoption, check the receiving household's fee and food after the adult's move; a newly adult mover brings food only under D-781. An assigned adult prevents parentless death even without completed adoption (D-334). | ⬜ |
| T-65 | Unreserved adoption fee | The receiving household may spend money needed for the fee; if its balance then falls below 100 coins, adoption cannot complete until the full fee is available again (D-116/D-130) | ⬜ |
| T-66 | Move allowance | Superseded by D-781/D-427 Q12; see T-63. | — |
| T-67 | Homeless adult move | The former allowance condition is superseded by D-427 Q12; other applicable move and child-safety rules still apply. | — |
| T-68 | Food left behind after move | Superseded by D-781/D-427 Q12; see T-63. | — |
| T-69 | Housing tax and debt | Assess at 00:00 including day 1 after setup: 1 coin per assigned adult to queen, children exempt. Apply independently resolved residence changes and receipts first, repay existing debt on receipts, then assess once per surviving house. Test insufficient funds, no interest or eviction, debt remaining on move and forgiveness on collapse (D-226–D-238). | ⬜ Automated: `HousingFinanceTests` covers initial assessment, debt, receipts, move ownership and collapse; full midnight scenario remains manual |
| T-70 | Teacher and builder food payment | Each teacher and builder receives a fixed 15 food per day; no other profession receives a fixed payment. Through very strict the queen provides it; at extremely strict she demands it from other households, prioritizing the most food even if their own needs are not met (D-139/D-140/D-309). For shortages, D-239 specifies a market attempt and whole portions at other levels; determine exemptions before 00:00 and collect tax if full wages are later paid (D-241). At extremely strict apply the prohibition selection and timing in D-308. | ⬜ Automated: `HousingFinanceTests.wagePaymentAtDinnerIsFullAndPrecedesHouseholdDinner`; strictness and prohibition scenarios remain manual |
| T-71 | Mockup building popups | Rename each house, the main building, a farm and a coop using the labelled top-left field; verify the map and tables update, and reject blank or over-20-grapheme names. Map name clicks are not required. Open the school playground directly from the map, including by keyboard. Check compact, scrollable popups on a short screen | ⬜ |
| T-72 | Mockup queen controls and location | Change strictness from each slider and verify the other slider and demo logbook match. Across the demo day and the market's "Koningin nu" button, check that the map, location list, market and throne-room figure agree; a hidden or closed market cannot contain her. No explanatory text covers the center of the throne room | ⬜ |
| T-73 | House capacity by level | Verify resident capacity for every house level: 1–2 → 2, 3–4 → 3, 5–6 → 4, 7–9 → 5, and 10 → 6. At each increase, one extra slot becomes available; level 10 is the maximum (D-142) | ⬜ |
| T-74 | First teacher | An appointed teacher with no teaching skill can teach at a base rate; higher teaching skill increases that rate (D-143/D-258/D-259). | ⬜ |
| T-75 | House vacancy | A house with an assigned child and no adult is not vacant (D-144); apply separate child-safety deadlines. A vacant house collapses after 48 continuous in-game hours, measured from vacancy. Assignment at or before the deadline ends that period; at the deadline process assignment before collapse. Test a later vacancy, pause and save/reload (D-281/D-282) | ⬜ |
| T-76 | Market fees | Neither buyer nor seller pays a separate market fee in v1; the sale price goes to the seller (D-147/D-235) | ⬜ |
| T-77 | Collected plant yield | Each collected edible plant yields 10 food for the gatherer's household; collecting two yields 20 (D-153/D-154). Food enters inventory only when brought home (D-171). | ⬜ |
| T-78 | New-house food | Each starter house has four days' food for its residents (80 for two adults, D-429); a newly built house starts with zero food (D-155). A newly adult child takes 100 food on the first move when available (D-781). | ⬜ |
| T-79 | Stored food longevity | Ordinary food does not spoil (D-156/D-157); chickens cannot die and eggs do not expire (D-351/D-352). | ⬜ |
| T-80 | Two daily meals | Adults eat 5 at each meal, children 2 in the morning and 3 in the evening, and the queen 10 at each (D-39/D-43/D-158/D-159). Residents' breakfast starts at 06:00, the queen's at 07:00, and dinner at 18:00 (D-164/D-293/D-439). Verify the queen's food is unchanged at 06:00 and allocated at 07:00, including across save/reload; she cannot leave for market before 07:30 (D-443). | ⬜ |
| T-81 | Household meal shortage | Prioritize the resident with the longest consecutive run of meals with no food; break ties randomly and reproducibly. Serve only whole portions; skip a person whose portion cannot be supplied so the next may eat, reset the eater's missed-meal run, and leave remaining food in the household (D-160–D-162). A fourth consecutive missed meal causes death (D-165). | ⬜ |
| T-82 | Meals and travel | In v1 meals are at home 06:00–06:30 and 18:00–18:30; residents depart after breakfast, can travel before 07:00 and take no meals for the road (D-166/D-293). Gathered food is brought home first; distant tasks are chosen only when a safe return by 18:00 is guaranteed, with no overrun (D-167). | ⬜ |
| T-83 | Homeless meals | A homeless villager cannot eat until housed again; missed meals count toward the four-meal starvation limit independently of the two-day homelessness rule (D-165/D-168). | ⬜ |
| T-84 | Normal moves and homelessness | Residents cannot be evicted; a normal move is only to an available house and does not leave a resident homeless (D-169). | ⬜ |
| T-85 | Homeless food gathering | An exceptionally homeless villager cannot gather food until housed again (D-170). | ⬜ |
| T-86 | Evening arrival | Gathered food brought home exactly at 18:00 is added before the evening meal is allocated and is available for that meal (D-171/D-172) | ⬜ |
| T-87 | Queen food shortage | Queen eats from actual main-building stock, initially 100; test stocks 0, 9 and 10 at a meal. If less than 10 is available she consumes it all without consequences; there is no unlimited food source (D-173) | ⬜ |
| T-88 | Farm food destination | Each farmer's food output becomes available to that farmer at workday end and belongs to that farmer's household; it enters household stock only after physically bringing it home (D-174/D-339). Arrival exactly at 18:00 is processed before the meal (D-175). | ⬜ |
| T-89 | Purchased food delivery | Food bought at a market is unavailable to the buyer's household until the buyer physically brings it home (D-176). Arrival at 18:00 is processed before the evening meal (D-177). | ⬜ |
| T-90 | Cat catches travelling mouse | If a cat catches a mouse before or exactly when it arrives to eat, the mouse disappears and consumes no food (D-181/D-188/D-201). Test detection boundary, eligibility and competing catches | ⬜ |
| T-91 | Mouse target depletion | Mouse food search runs from 19:00 to 07:00 (D-184/D-186). If a mouse reaches a house whose food has dropped below 5, it seeks the nearest currently eligible house again (D-182). At 07:00 it stops searching; a night without food counts as missed (D-183), and an arrival at exactly 07:00 is too late (D-185). | ⬜ |
| T-92 | Mouse at breakfast | At an exact 06:00 mouse arrival, allocate residents' breakfast first; the mouse eats only if at least 5 food remains, otherwise it searches another eligible house. A 06:30 arrival uses the stock after breakfast; sunrise remains 07:00 (D-187/D-293) | ⬜ |
| T-93 | Simultaneous mice | When mice reach the same house simultaneously, choose a random order and process one at a time; each eats 5 if available, otherwise searches elsewhere (D-189/D-190). Test two mice with 5 food, larger groups and multiple portions; verify seeded repeatability | ⬜ |
| T-94 | Mouse speed | A mouse moves at half an adult's speed (D-191). | ⬜ |
| T-95 | No eligible mouse target | If a mouse finds no eligible house, it stops searching and misses that night; later food availability does not restart its search (D-192). Count the miss at 07:00; the second consecutive miss causes death then (D-193) | ⬜ |
| T-96 | Mouse catch at sunrise | A cat catching a mouse exactly when it would die at 07:00 is processed first; the mouse disappears once without eating (D-194) | ⬜ |
| T-97 | Queen food acquisition | In v1 the queen has no staff and buys and fetches her own food at markets, after workers (D-86/D-195). Her purchase enters stock only when she brings it home; arrival at 18:00 is added before the meal (D-196). | ⬜ |
| T-98 | Cat home and lifecycle | One cat per starting house, max five per house; occupied catless houses get one at 07:00 after stray assignment. Cats consume no food, do not breed, age or die; rename, free addition and individual removal work (D-198/D-199/D-494/D-500) | ⬜ |
| T-99 | Cat roaming and detection | Test the three-house-width home boundary and one-width catch boundary, day and night, adult speed, ten-minute pause, water and unreachable destinations; zoom and house upgrades do not alter the standard width (D-200/D-201). | ⬜ |
| T-100 | Cat competition | Test nearest eligible cat-mouse pair, tied pairs, several mice and cats, detection exactly on the boundary and outside home area; each mouse is removed once and equal-distance results repeat with the same seed (D-201) | ⬜ |
| T-101 | Cat rehoming | Collapse a house with multiple cats; assign nearest stray-house pairs with free slots and seeded ties. Test no room, later vacancy, no reachable path, arriving at a new home, and assignment before new cat creation; strays and travelling cats cannot catch (D-199) | ⬜ |
| T-102 | Mouse and stock event ordering | Check food changes and breakfast before mouse food checks, cat catches before arrivals and 07:00 mouse death, sunrise before 07:00 arrival, and mouse death before cat creation; check stable ID order across houses and seeded random candidates, and no extra infestation effects (D-203) | ⬜ |
| T-103 | Mouse between searches | After eating, no target, or sunrise, the mouse stays at its current position until 19:00, remains catchable, and cannot eat twice that night (D-192/D-202) | ⬜ |
| T-104 | Event coverage and severity | For every type in the catalog, trigger an actual occurrence and check one structured record with correct facts, time and default severity. Queen intervention and its consequence are distinct; queen-caused death is critical and ordinary queen shopping is low trade (D-204/D-207) | ⬜ |
| T-105 | Starvation event transitions | Miss meals 1–3: one warning per meal with the correct count; the fourth gives death, not another warning. Eating a complete meal after a miss gives one recovery; no queen starvation warning (D-208) | ⬜ |
| T-106 | Language and historical names | Switch Dutch/English while history and notifications are visible; all UI labels and event text change immediately, names stay unchanged. Rename or remove an entity and verify old records retain its event-time name and correct facts (D-204/D-205) | ⬜ |
| T-107 | Event filters and severity | Independently combine type and severity filters, including empty results. Change and reset a type's severity and check old/new entries and visible notifications; hiding or unsubscribing never deletes records or changes simulation outcomes (D-204/D-207/D-209) | ⬜ |
| T-108 | Notification timing and queue | Trigger repeated events of one type and at least four distinct types. Verify counts, all individual messages and dismissal of one or the whole stack without deleting history. At most three types appear; the rest wait in arrival order. A collapsed stack lasts two real seconds from appearance, collapse or addition; an expanded stack remains open, including during pause and at 1×/60×. Check new events while expanded, scrolling, keyboard controls, unsubscribe/re-enable, switching games and filters (D-206/D-518). | ⬜ |
| Early house costs (D-520) | Upgrade homes to levels 2 and 3 with wood and coins but no iron or bricks; verify planning, purchases, reservation and payment. Level 4 and other buildings keep normal costs; older committed projects retain their saved costs after reload and restart. Compare population and food balance across seeds. | ⬜ |
| T-109 | History and preferences persistence | Page through over 200 events in order, including equal-time IDs. Relaunch preserves saved history and settings without replaying notifications; exact quit/switch retains mid-day events and crash discards only events after the last save. A new game resets settings except language, retains the old game and required game-over backup; copied saves do not carry Mac preferences (D-152/D-205/D-209/D-211/D-213) | ⬜ |
| T-110 | Multiple saved games | Create two games and switch between them mid-day; compare clock, actions, positions, RNG, events and pause/speed before and after, without advancing inactive time. Show creation/last-played times and saved summary: day 1 as day 1, game-over status and living adults plus children excluding queen. Verify a final game-over save shows zero villagers; browsing does not change timestamps (D-210–D-214/D-217) | ⬜ |
| T-111 | New-game reset | Customize language, queen strictness, speed, filters, subscriptions and severity. Start a confirmed game: only language survives; other settings and world match defaults. Resume old game and verify its world and saved in-game settings were not overwritten. Cancel or fail creation: no reset or loss (D-213) | ⬜ |
| T-112 | Delete and recovery | Cancel and confirm deletion of an inactive and active game; verify only the selected game and its backups are deleted. Test up to five daily backups, retained game-over backup, confirmed restore as a separate game, failures and absence of cross-game overwrites (D-212/D-216) | ⬜ |
| T-113 | Exact save failure | Inject failure during switch, quit, new-game creation and load; show an error, retain current game and all existing saves, restore prior pause/running state, and do not reset settings or claim success (D-211/D-214) | ⬜ |
| T-114 | Clock mapping | Day 1 starts at 00:00; 24 in-game hours take 900 real seconds at 1× and the day rolls over at 00:00. Check 2×/5×/60×, pause, clock freezing in menus and equivalent gameplay outcomes (D-215/D-774) | ⬜ |
| T-115 | Generated name uniqueness | Generate names for village, queen, villagers, buildings, pets and chickens; check no digits, no case-insensitive collision with any name in use across categories, 20-grapheme limit and seeded continuation. Include collision with a player-chosen name, exhausted name list, creative combinations and explicit failure if no valid unique name can be generated (D-218–D-223/D-225) | ⬜ |
| T-116 | Player-chosen names | Rename each named category, including hens, roosters and chicks, to an existing name and to a name with spaces, digits and special characters. Reject empty, whitespace-only and over-20-grapheme input with feedback and retain the prior name; verify persistence and consistency across views (D-64/D-219/D-224/D-225) | ⬜ |
| T-117 | Household monetary transfers | Verify household payments have an actual recipient rather than destroying coins; taxes, adoption fees and D-92 charges reach the queen and sales reach the seller. Include zero/partial funds and confirm D-236 does not constrain queen's unlimited funds or other money sources | ⬜ Automated tax/debt receipts: `HousingFinanceTests`; remaining transfer scenarios are manual |
| T-118 | Food-wage delivery | At 18:00 a teacher's or builder's food wage enters their household stock directly without a trip by the worker or queen, before dinner (D-242/D-306). A teacher's school day still ends at 14:15. Purchased, gathered and farm-produced food require physical delivery; later wage payment remains possible (D-241) | ⬜ |
| T-119 | Food-wage shortage priority | When there is insufficient food for every wage, prioritize teachers and builders by their consecutive missed-meal count and resolve ties using the saved game RNG (D-244); only complete 15-food portions are paid (D-239) | ⬜ |
| T-120 | Wage decision and tax | Decide exemptions before 00:00 using available food and a provisional work estimate, without assuming later purchases or committing morning work; on day 1 decide after setup and before the first tax (D-480). A non-exempt person later left unpaid receives no refund or debt cancellation, and work or food changes do not themselves change exemptions (D-249). If an exempt person later receives the full 15-food wage, collect 1 coin from the 00:00 house, including after a move; use partial payment and house debt, with no charge if the house has collapsed or none was assigned. Save/reload must preserve the decision and not duplicate collection (D-241/D-245/D-246/D-248). | ✅ Automated: `HousingFinanceTests` cover day-one and midnight forecasts, saved RNG, fixed exemptions, later shortages and payment, moves, debt, absent or collapsed original houses, and reload without duplicate collection. |
| T-121 | Pencil rolls and distribution | A teacher or student holding a pencil gets one 1% extra-skill roll after school at 14:15 per day they teach or attend a lesson, not one per lesson; no such roll on days without that activity or general tool-efficiency boost (D-264). Pencils last ten in-game days (D-278). On success, increase the teacher's teaching skill or the student's one skill taught that day. A teacher takes a pencil first and distributes others to chosen students, but prioritizes students when already at maximum; apply the same distribution principle to other workplace tools. Verify the level-40 cap (D-252–D-257). | ⬜ |
| T-122 | Student daily activity | A student learns one skill per day. After school, an adult may gather needed resources or buy them at a market, returning by dinner; food preparation uses the D-789 risk buffer. Check low/high risk, insufficient time, needed materials, save/reload and the existing restaurant exception. Children cannot work or buy at markets (D-87/D-257/D-724/D-792). | 🟡 Isolated checks pass; running-app verification remains open. |
| T-123 | School learning | Students and teachers stay 07:00–14:15 (D-269/D-275). At 14:15 award `40 + teachingSkill + 2 × (schoolLevel − 1)` progress units for a full day, using the assigned teacher rather than the best teacher (D-276), then one level per 40 units, before the pencil roll; retain remainder per student and skill across days, switches and save/reload. Check teacher 0/school 1 gives one level, teacher 40/school 1 gives two, teacher 1/school 1 gains 41 units, school 2/teacher 0 gains 42, and all gains stop at level 40 with no remainder there (D-258/D-259). | ⬜ |
| T-124 | Builder skill attribution | A builder works on one building per day; their successful D-72 building-efficiency gain contributes to its counter, for construction as well as upgrades, while capped skills do not count (D-261/D-263). The fifth gain during initial construction completes the building at level 1 and resets its counter without extra time or resources (D-262). Simultaneous normal completion gives level 1 once and clears progress; automatic completion opens the next calendar day (D-291). Paid materials remain consumed (D-322). | ⬜ |
| T-125 | Ordinary tool skill boost | A relevant ordinary tool adds one temporary effective skill level for work efficiency without changing actual skill; check levels 39 and 40, and verify effective level never exceeds 40. A pencil provides no such boost (D-252/D-264/D-265). Same-kind stacking and duration are decided (D-279/D-301). | ⬜ |
| T-126 | Version-one skills | The game has exactly the eleven D-35 skills across crafting, gathering, food and support, with no additional v1 skills (D-266) | ⬜ |
| T-127 | Trading skill and price | For base price 300, levels 0/1/2/40 give per-unit prices 300/300/303/417; verify half-coin rounding upward, per-unit quantity handling, buyer payment to seller and no fees (D-235/D-267). | ⬜ |
| T-128 | Builder skill modifiers | Each base workday is 100 units; full-day builders at effective levels 1 and 40 contribute 100 and 139 units, summed. A base requirement of 100 materials becomes 100 at level 1 or 61 at level 40; round each material upward and preserve positive minimum 1 and zero as zero. Use the best assigned builder at project start and preserve fixed requirements across later assignment/skill changes and save/reload (D-268). Base costs are D-310/D-311; fixed farm items are not discounted (D-313). The initiating household funds projects (D-321); automatic completions add no costs. | ⬜ |
| T-129 | Farmer, seller and teacher growth | On a day actually worked in the corresponding role, roll once at day's end with a seeded 1% chance for farming, trading or teaching; do not roll without qualifying work. A seller who works at the market with goods offered gets a roll even if nothing sells; merely buying does not qualify (D-280). A teacher's 14:15 pencil roll is separate; no same-skill duplicate work rolls for farm work and plant gathering. Gains cannot exceed 40 and do not increment the crafting building counter (D-270). | ⬜ |
| T-130 | Gathering skill and yield | Higher gathering or hunting skill and relevant tools improve discovery sight, not yield per object. Compare workplace levels 1 and 20 at equal worker counts: wood/iron/stone remain 20 units per two objects, wild animals 20 food each and plants 10 food each. Additional occupied slots can increase total output (D-271/D-273/D-302/D-304). | ⬜ |
| T-131 | Skill and wages | Different skill levels do not create a separate wage bonus: the teacher/builder food wage remains 15, subject to shortage rules; trading skill still changes sale prices. Verify no hidden skill-to-profession match bonus beyond specified effects (D-139/D-267/D-272/D-274) | ⬜ |
| T-132 | Teacher without students | With no students to teach that day, a teacher selects another activity and receives neither the teaching-work skill roll nor the teacher's 15-food wage. The chosen activity follows its own rules (D-277). | ⬜ |
| T-133 | Tool lifetime | Purchase or transfer does not start the timer. First use counts as day one; the effect lasts through day ten and the worn-out tool disappears at 00:00 on day eleven, including unused days. Check pencils and ordinary tools, transfers, pause/speed and save/reload (D-278/D-279/D-301). | ⬜ |
| T-134 | Workplace vacancy days | A workplace or market with no work on two consecutive in-game calendar days collapses at the 00:00 following the second; actual work on a day resets the count. If work starts exactly at that deadline it is processed first and prevents collapse; assignment alone does not (D-285). School and main-building exceptions apply (D-283); chicken coops are exempt and have no worker care (D-286). A new building is completed at workday end and opens the next day; the opening day is its first possible unused day (D-284). Test a worked day between unused days and save/reload. | ⬜ |
| T-135 | Market use without sale | A seller working at a market with goods offered makes that day a used day even if no sale occurs. Assignment alone does not count (D-287) | ⬜ |
| T-136 | Buildings table exceptions | Show vacancy/use duration as “not applicable” for the main building and chicken coops (D-288), translated according to the selected language | ⬜ |
| T-137 | Building in-use duration | Track continuous house occupancy from the first assigned resident until the last leaves; changing residents without vacancy does not reset it. Count consecutive workplace calendar days with actual work and reset after an unused day; show complete elapsed days and preserve partial-day state across save/reload (D-289) | ⬜ |
| T-138 | School learning and pencil cap | Apply normal school progress before the pencil roll. At actual skill 39, a successful pencil gain after normal learning can reach 40 but never 41; discard the saved skill-progress remainder whenever either route reaches 40. Check capped success and save/reload (D-259/D-290) | ⬜ |
| T-139 | Unreachable workplace | When travel prevents a worker reaching a chosen workplace on time, they seek a closer workplace in the same field, other work or a move. Check available alternatives, capacity, queen strictness, household protection and meal deadlines; do not assume a move succeeds or occurs immediately (D-294). Moving food follows D-781/D-427 Q12. | ⬜ |
| T-139a | Early travel and breakfast | Check each affected household plans earlier and eats together early enough for school or work, never before 05:30, while other households retain their normal planning and breakfast times. Check food allocation and save/reload. When a needed destination is still unreachable, residents seek an appropriate additional building after any active construction project finishes and locate it as close as possible to the first household concerned (D-719–D-723). | 🟡 Additional-building selection implemented; early planning and breakfast not implemented. Running-app verification remains open. |
| T-139b | House upgrade instruction | Start an affordable house upgrade using a resident instruction; check payment, construction and completion. An existing construction project prevents selecting another until complete (D-716). | 🟡 Implemented; running-app verification and regression tests remain |
| T-139c | Luxury upgrade | Add seven luxury items to a house; check one upgrade without consuming them. Nine additions leave two toward the next upgrade. Check mixed luxury categories, removing items before they count, the maximum level and an active builder upgrade (D-314/D-717). | ⬜ Not implemented |
| T-140 | Worker coin income | A worker selling goods receives the buyer's payment in the seller's household, after any housing-tax debt repayment; a household buyer transfers existing coins and the queen injects coins. Check no separate coin wages and no market sales before a market exists, while teacher/builder food payments remain separate (D-295). | ⬜ Automated receipt timing: `HousingFinanceTests.marketSaleKeepsDebtUntilSellerReturnsHome`; buyer and queen funding cases remain manual |
| T-141 | Farm upgrade thresholds | Check target levels 12/13 and 14/15: fences are required from 13 and grinding stones additionally from 15, but grinding stones are not required for daily farm operation (D-300). Verify builder-led costs and consumption, and funding by the initiating household (D-310/D-313/D-321) | ⬜ |
| T-142 | Tool expiry and stacking | At 00:00 beginning day 11 after first use, the worn-out tool disappears and can be replaced. Check unused intervening days, save/reload and that multiple tools of the same kind do not give one person multiple simultaneous bonuses, without changing the pencil's separate roll (D-279/D-301). | ⬜ |
| T-143 | Queen and wage food priority | At 18:00 with less food than needed for a queen meal plus wages, check worker priority through strict inclusive and queen priority at very strict. Breakfast has no wage reservation; extremely strict uses other households for wages and does not redirect their food to the queen (D-305/D-306). Check whole wages and meals, 0/partial stock and D-244 ties | ⬜ |
| T-144 | Daily work and prohibition | Choose work once per day; known ineligibility is resolved before the choice. A later shortage does not switch or interrupt work. At extremely strict, unpaid workers are selected by D-244 priority; a prohibition caused after the choice starts next day and is lifted when sufficient food is available, without changing a choice already made. Test later wage payment and tax (D-241/D-248/D-307/D-308). | ⬜ Automated: `FoodWageProhibitionTests` cover known morning shortages, priority, later shortage, bans, lifting, mood and reload; `HousingFinanceTests` cover later payment and tax. Full scenario review remains open. |
| T-145 | Extreme-strictness wage funding | Fund a whole 15-food wage from several other households if needed, starting with the largest stock and resolving equal stocks with saved RNG. Do not take food when a full wage cannot be funded, take from the recipient's own house for that wage, or recycle food paid as another wage; check multiple workers, shortages, nonnegative stocks and save/reload (D-244/D-309). | ⬜ |
| T-146 | Builder project costs | At target levels 1, 2, 13, 15, 20 and above 20, verify `10N` wood, `5N` iron and `5N` stone for construction or bricks for upgrades, and `min(N,15)` base workdays. Apply D-268 discount and rounding per material and sum worker contributions; a 15-day base is not an elapsed-time cap. Check starter buildings and D-72 automatic completion incur no retroactive or extra cost (D-310/D-311) | ⬜ |
| T-147 | School and market capacity | Check levels 1, 5, 6, 10, 11, 15, 16, 19, 20 and above 20 for 1/2/3/4/5 teacher or seller slots; at most ten students per working teacher, including zero teachers and multiple teachers (D-312). | ⬜ |
| T-148 | Farm and furniture upgrades | For builder-led farm upgrades targeting 12/13/14/15/20, verify fence requirement from 13 and an additional grinding stone from 15, consuming one each without skill discount. A furniture-driven house upgrade takes no builder work or extra materials; while a builder upgrade is underway, it completes once and clears progress (D-313/D-314). The queen funds workplace upgrades; the household funds house upgrades. Paid materials remain consumed on automatic completion or two idle days (D-322/D-385/D-386). | ⬜ |
| T-149 | Market funding, offers and base prices | The first market exists at game start (D-502); additional markets use normal construction funding. A seller chooses available household goods (D-316). Food, raw wood, iron and stone each use base 10 coins per unit before trading-skill adjustment (D-267/D-317). | ⬜ |
| T-150 | Builder materials on completion or idle reset | The queen funds new buildings and workplace upgrades; the household funds house upgrades (D-385/D-386). On skill-gain or furniture automatic completion retain consumed materials and charge no extras; after two idle days lose progress without refund and require materials again on restart (D-322). | ⬜ |
| T-151 | Market priority places | Verify each market has at most 10 places: priority for food, wood, stone and iron plus 6 free. A matching-kind seller has precedence for its place while present; when absent, an unclaimed priority place can go to the first other seller without a place. Check first-come allocation and that the engine does not use a guessed distance/ID tie-break (D-432/D-433). | ⬜ |
| T-151a | Market reservations and interruption | Check an unreachable seller, an overdue outbound seller, normal closing with multiple sellers, death before and after release, and save/reload. Follow a late return after dinner, across midnight and morning assignment; test death and a midnight move while carrying the original household's goods. Unsold goods stay at home or travel with the seller; proceeds settle once at home or on death, after tax debt. Check that the original household retains ownership after a move and that its property transfers to the queen on collapse (D-331/D-724). Recalculate closing without switching the daily job (D-307/D-354/D-363/D-364/D-427). | 🟡 Automated `MarketTests` cover departure, interruption, closing, death, midnight, move, debt, collapse and reload; running-app checks remain open. |
| T-151b | Bus station and service | Check one connected bus terminal, a separate stop for every house, school, market, plant or animal farm, and the permanent train station (D-821), including existing saves. Verify the train-station bus stop can be selected by the Walk visitor and is visited by residents' bus route. Migration may add only free road tiles that overlap neither buildings nor current journeys; it must not move buildings or existing trips. If safe connected stops cannot be made, migration aborts and preserves the original save (D-745). Check both buses, their 30-minute target, road-only rounds, twice walking speed, eight game minutes at each stop, pause and speed, a round exceeding one hour, and save/reload, including a feast-interrupted bus with zero wait. Verify a removed stop remains in the current round and resident bus use compares the complete trip with walking, including a one-stop trip (D-721/D-725–D-729/D-745/D-783/D-786/D-787/D-821). | 🟡 Temporary checks cover two departures, short-round stop intervals and old-save migration; farm and train-station stops, full travel, long rounds and running-app checks remain open. |
| T-151c | Walk bus passenger | Click a nearby stop, inspect the road route, choose a destination, and check the countdown, pause, a step cancelling the wait, boarding, visible passenger and automatic disembark. Save and reload during waiting and riding. Remove the origin or destination while waiting, or remove a destination after boarding on either side of its current-round visit (D-727/D-729–D-732). Exercise unavailable stops, game switching and save errors. | 🟡 Visitor action and UI connected; temporary probes cover timing, reload and removed destination. Running-app checks remain open. |
| T-151d | Cooking in school | In a new and an existing save, check automatic school selection can introduce Cooking for a child who does not yet know it, and that a directed school lesson uses the same skill and XP rules as other subjects. Check the classroom, skill table, all supported languages and reload (D-733/D-735). | 🟡 Skill and school presentation in progress; interactive verification remains open. Restaurants and home-cooking experience are separate work. |
| T-151e | Resident bus journeys and instructions | Exercise work, school, restaurant, shopping, gathering, egg collection and return-home trips against walking and arrival deadlines, including adjacent stops. Check waiting, boarding, stop removal and telephone instructions; target IDs must survive travel and save/reload. If a trip cannot continue, first try a normal walking route; otherwise leave the resident safe at the next safe stop, clear trip/job and emit an event rather than retrying. At feast transition, disembark at the next safe stop and try the original destination on foot, cancelling and notifying if unreachable. Save/reload each phase (D-728–D-732/D-734/D-737/D-738/D-746/D-747/D-783). | 🟡 Planning and removal probes exist; newly supported purposes, unreachable-trip cleanup, feast boundary behavior and running-app checks remain open. |
| T-151f | Restaurant service | Check construction, upgrades and workers; shifts from school or other jobs and closure on feast days. Verify a teacher who then works in a restaurant retains the earned food wage. With a school-day worker as the only food carrier, follow their return home, pickup, restaurant service and income, including save/reload during the return. Follow food from employees' homes to service and back, including insufficient stock, carrier death/failure and cross-midnight/feast interruption. Verify dining out remains an option when a household has home food; under scarce places/food prioritize least food per resident, travel time, then house ID. Check donor/carrier tie-breaks, arrival-order and FIFO consumption, reservation invalidation, 200 food per household, one household per table, 1/5/10/15/20 capacity, level-10 terrace table and level-20 extra floor. Check one-hour meals and 50 coins per person. Inspect kitchen, cooks, save/reload and supported languages (D-749–D-752). | 🟡 Focused checks cover the school-day carrier, scarcity with multiple employees, carrier recovery, midnight return/reload and terrace/floor layout; full service and running-app checks remain open. |
| T-151g | Seasonal feast | On the final day of a season check ordinary businesses close and no bus runs. Verify ordinary work/orders/reservations are cancelled, reserved resources return, and closure does not increment disuse timers; separately track divine market-order behavior. For aboard residents, verify next-safe-stop disembarkation and on-foot continuation/cancellation. Exercise deterministic square-first then safe-street stall placement, market-compatible goods offers, underfunded sellers with household food reserves preserved, one food stall per restaurant employee, whole-food portions (adult 10/child 5/queen 20), 50 coins per individual, sellers eating from household stock, and individual meal-obligation fulfillment without double counting. Check home fallback, end-of-day settlement, save/reload, localized events/presentation, queen, jester and music 07:00–22:00 (D-747–D-748/D-753–D-756). | 🟡 Focused tests pass for shortage/unaffordable meals, duplicate-charge prevention, saved settlement across day boundaries, stall/queen/jester presentation and all bundled event translations. Goods sales, audio and running-app checks remain open. |
| T-151h | Restaurant demand | Check household affordability just below and at 50 coins per person, including before a restaurant exists. Check demand against available tables and preserve the qualified-cook requirement. For additional capacity, verify the existing two-day, actual occupancy and blocked-worker requirements. Check affordable households can choose Cooking without a village-wide subject limit, with existing food and school constraints. With multiple restaurants check travel-based choice, unclear ties, stock ownership and simultaneous meals including save/reload (D-724/D-449–D-452/D-794–D-797). | 🟡 Isolated affordability, multiple-household study, demand, occupancy and simultaneous-meal/reload checks pass; running-app verification remains open. |
| T-151i | Multiplayer rails | Connect two LAN villages and verify the host is right, the joining village is left, stations align, and two parallel tracks with station crossovers appear. With 3+ villages, check connection order, intermediate-station pass-through, disconnect/reconnect into the reserved position, and continuous rails across an offline village; check the disconnected leftmost position and the host alone retain their rails while hosting, and ending the host session releases reservations (D-830/D-831/D-833). Verify rails disappear when the session ends, layout changes update and incompatible protocol versions fail visibly. | 🟡 Three service instances verified over local TCP for ordering, reconnect, offline reservations and session shutdown. Discovery, train pass-through, multi-Mac and visual verification remain open. |
| T-151i.1 | Multiplayer village snapshots | With three or more players, confirm the host and each client receive live snapshots from every other connected village, including client-to-client via the host. Join late, rename a village, disconnect and reconnect; verify stale snapshots disappear and the reconnected village resumes updating without changing another village's local save. | 🟡 Three-service loopback check covers late join, updates, disconnect and reconnect. Rename, multi-Mac and interactive verification remain open. |
| T-151i.6 | Multiplayer layout recovery | Connect a village without a usable layout and confirm the railway error clears after its layout becomes valid. Disconnect a participant before it has ever supplied a layout and confirm the remaining valid villages can still use their railway; reconnect it and retain its roster order. Disconnect previously placed villages, change the layout of a village to their right and verify their station positions and continuous rails remain fixed from the host's perspective, including after reconnect. Test multiple reservations, a new leftmost village, and a temporary missing layout before disconnect. If an enlarged layout overlaps a reservation, verify the railway error appears and clears when layouts fit again. | 🟡 Missing-layout recovery verified between local service instances; an isolated placement check covers order, local-coordinate translation, multiple reservations, reconnect, conflicting bounds and recovery. The remaining LAN scenarios and visual verification remain open. |
| T-151i.3 | Multiplayer traveller relay | With three or more players, confirm traveller updates are delivered with the correct source identity to every other participant, including late joiners. Check outdoor Walk position, orientation, name and appearance in each connected village, including a change of appearance, sitting, riding a horse and riding the player's own bus. Ride a horse in another village and verify observers see one horse at the destination, while matching horse IDs in other villages remain visible. Enter buildings, markets, castle rooms and hotel rooms with another player; verify position and appearance are shared only in the same village and interior, floor or room, including a sleeping hotel visitor beneath the duvet. Confirm the raised duvet disappears when no visitor in that room is sleeping. Remove or replace an interior scene and check its published presence clears without removing a newer interior's presence. Check visible trains on the correct directional tracks from a village and another moving train, including an intermediate station, recovery, arrival, disconnect and reconnect. Confirm stale figures and trains disappear. | 🟡 Three-service loopback check covers relay, late join, updates and cleanup. Isolated checks cover interior isolation, pose encoding and publication, seated and mounted figures, bus passenger substitution, coordinate translation, opposite lanes and recovery. Carriage presentation, multi-Mac and visual verification remain open. |
| T-151i.5 | Multiplayer village scenery | With connected villages, check that each available snapshot replaces its placeholder and updates as that village changes. Disconnect a participant and check its scenery disappears. Click a remote building, resident and resource with overlapping local IDs and confirm none triggers a local action. | 🟡 Display implemented; LAN and visual verification remain open. |
| T-151i.4 | Multiplayer hotel routing | With three players, route hotel actions in both directions between the two non-host villages. Confirm the destination saves the booking under the visiting player's identity, unrelated villages do not apply the action, and a disconnect, timeout or save failure reports the appropriate failure without automatically repeating the action. Repeat a move after a lost reply and verify it succeeds without changing location or clearing a forced checkout. With four connected players, book three guests first and verify the owner can book a room on the additional floor. Change games or the visited village while a reply is pending, and verify an old sleep reply cannot start sleep in the new context. Keep the hotel owner's visitor gathering while another player books and enters a room; check their actions remain independent. Check the leave-building control completes each remote transition only after the previous one is confirmed. Disconnect a guest in a room and reload the owner after a crash: its hotel location resets without losing its booking or changing other guests. | 🟡 Remote hotel actions and guest presentation are connected; isolated engine checks cover expanded capacity and repeated moves, and earlier three-service loopback checks passed. Interactive train-visit and hotel checks remain open. |
| T-151i.2 | Multiplayer session controls | Connect while paused and at different speeds, from the map, a table and an interior. Check Walk and 1×, unavailable pause/speed controls, preserved position when switching tabs, and restoration of local controls after disconnect. Change games and ensure the previous game's clock settings are not applied to the new game. Check game-over and unsafe Walk placement handling. Exercise connections during an ongoing Walk interaction; disconnect during clock alignment and check the simulated progress remains saved (D-835/D-837/D-839). Join simultaneously and later, including just before and after midnight and an immediate reconnect; check normal events, day numbers and the moving host clock. | 🟡 Session controls and LAN clock alignment are implemented; interactive LAN checks remain open. |
| T-151i.7 | Multiplayer conversations | Speak with a resident in the player's own village and confirm time keeps running. Give an item and issue an instruction while the resident remains in context; reject the action if the resident leaves or the scene changes. Disconnect during a conversation and check previously saved local pause settings are not inadvertently changed. Check ordinary single-player conversations still pause and resume (D-531/D-532/D-835). | 🟡 Implemented; LAN and interactive checks remain open. |
| T-151i.8 | Multiplayer storage | Open a house fridge, household chest and coop chest in the player's own village while connected. Confirm time continues, stock changes are reflected, and transfers use the current stock and backpack. Disconnect with storage open and confirm it closes without changing the restored local pause setting. Check single-player storage still restores its previous pause state (D-621/D-835). | 🟡 Implemented; LAN and interactive checks remain open. |
| T-151i.9 | Multiplayer animal and playground interactions | Interact with an animal or playground in the player's own village and use house/school yard equipment while connected. Confirm the clock continues, moving or removed targets cancel safely, and disconnect does not alter restored pause settings. Check the same interactions still pause and restore the clock in single-player. | 🟡 Implemented; LAN and interactive checks remain open. |
| T-151j | Train visits | Click the station board in Walk mode, select the connected player and verify immediate departure. At another connected village's rendered station, check that its own station is disabled while home and other connected villages can be selected; offline destinations remain disabled and distant clicks are rejected. With three connected villages, travel directly from a visited village to another connected village as well as home (D-836). Exercise opposite-direction journeys simultaneously and confirm the two tracks prevent collisions. In the train, look around and verify there is no way to exit before arrival; verify travel duration follows bus timing for rail distance. On arrival, check live remote village updates, normal Walk interactions including resident instructions, transient visitor/train visibility to the village owner, and outside-map UI remaining on the player's own running village (D-837). Buy or take items and confirm they stay with the visitor across later journeys and the return home (D-838). Disconnect the peer mid-trip and verify safe return to the last available station; disconnect the traveller's own connection and verify return to their own station, including with another tab open or an existing non-1× speed. Also disconnect the visited village while another peer stays connected, and withhold or invalidate a destination snapshot. | 🟡 Departure, ride, arrival, recovery, transient train display and visited-village actions are connected incrementally; service checks cover clock recovery, routes and presentation data. Running-app, interruption and multi-Mac verification remain open. |
| T-151j.12 | Visited castle bridge | Operate the lever at another village's closed bridge, enter its castle after it opens, and verify only that village's bridge changes. Disconnect before each save or reply and reconnect; verify replay does not reopen the bridge or affect a local castle with the same ID. Check rejection, save failure, remote castle contents and disconnect while inside. | 🟡 Request, replay and castle presentation connected; interactive and multi-Mac verification remain open. |
| T-151j.13 | Visited coop and house storage | Enter a visited coop and take or deposit chicken legs; also deposit food and other goods in a visited house. Check destination stock and visitor inventory, overlapping IDs, invalid or depleted stock, rejection, save failures and disconnect/reconnect before and after each receipt. Verify successful and rejected requests replay once, without loss, duplication or changes to local buildings. | 🟡 Remote coop storage and house deposits connected; interactive and multi-Mac verification remain open. |
| T-151j.14 | Visited school and animal actions | Ring the visited school's bell and interact with outdoor chickens and farm animals, both with and without matching active quests. Verify animations use the visited snapshot, rewards appear for the visitor and quests settle at the destination only after the popup. Check repeated interactions, competing visitors, stale targets, overlapping IDs, save failure, reconnect and village changes during animation and settlement. | 🟡 Requests and popup settlement connected; interactive and multi-Mac verification remain open. |
| T-151j.15 | Visited telephone and meadow horses | Call an adult from a visited village, including a matching call quest, then rename and ride a visited meadow horse from outside and inside. Verify the destination owns the mood and name changes, the visitor gets the popup reward, local entities with matching IDs are untouched, and pending actions survive reconnect and save failures without replaying. Check invalid names, stale residents, simultaneous renames and changing villages during a call. | 🟡 Telephone, greeting and horse rename connected; interactive and multi-Mac verification remain open. |
| T-151j.1 | Competing multiplayer purchases | Have two players attempt to buy the same last market item; confirm the first purchase processed by the market's village succeeds and the other player is informed that it is unavailable (D-840). Check overlapping local/remote market and seller IDs, changed prices or subtypes, day changes, preview timeout and switching villages or games with a reply pending. | 🟡 Remote market and purchase routing connected; an isolated engine check covers the last-item conflict and day validation. UI, network routing and multi-Mac verification remain open. |
| T-151j.2 | Visiting player instructions | Issue an instruction to a resident in a visited village, then leave that village; confirm the instruction continues like an ordinary resident instruction (D-841). If it completes a quest in that village's hunt, check that village's quest advances and the completing visitor receives the reward, not the owner or another visitor (D-855), exactly once after replay/reconnect. Check duplicate messages, interruption, reconnect and overlapping IDs. | 🟡 App and GameCore paths connected; LAN replay, disconnect/save-failure and multi-Mac checks remain open. |
| T-151j.3 | Competing multiplayer chest interactions | Have two players attempt to take the same last item from a household chest; confirm the first action processed by that village succeeds and the other player is informed that it is unavailable (D-842). Check overlapping local/remote house IDs, a fridge item worth five food points, and that the owner's backpack is unchanged. | 🟡 Remote house take is connected; an isolated engine check covers the last-item conflict and food units. Interactive multi-player verification remains open. |
| T-151j.4 | Interrupted multiplayer purchase | Disconnect the buyer after the visited village saves the purchase but before delivery; reconnect and confirm the buyer receives the item without being charged again (D-843). Check save errors, duplicate delivery, game switching and closing/reopening the market while pending. | 🟡 An isolated engine check covers saved delivery replay and duplicate receipt. Network interruption, save failures, UI and multi-Mac verification remain open. |
| T-151j.5 | Interrupted multiplayer chest interaction | Disconnect the visitor after the visited village saves an item being taken from a household chest but before delivery; reconnect and confirm the visitor receives the item once (D-844). Test save failures, repeated delivery, game switching and closing/reopening the chest while the request is pending. | 🟡 Isolated engine checks cover saved request/delivery replay, duplicate receipt and acknowledgement. Network interruption, UI and multi-Mac checks remain open. |
| T-151j.6 | Multiplayer visitor gathering | Gather a resource in another village and verify that the visiting player receives the items and corresponding visitor XP, not the village owner (D-856). Have two players gather the same object and verify the first to finish receives its yield and the other is informed it is unavailable (D-857). With a matching quest, check that the bonus appears only after the visitor's popup and the destination quest settles once after reconnect. | 🟡 Timed gathering and popup settlement are connected; interactive competition, replay, save-failure and multi-Mac verification remain open. |
| T-151j.7 | Multiplayer visitor crafting | Enter each crafting workplace in another village and craft at its workbench; verify that the inputs come from the visitor's backpack (D-858) and the item and visitor XP go to that visitor (D-859). Have two players use the same workbench simultaneously with their own materials (D-860). Leave during crafting and at completion; verify partial work stops and completed work is delivered rather than discarded. | 🟡 Remote workplace entry, timed crafting, destination validation and saved delivery are connected; simultaneous workbench, rejection/reconnect, interactive and multi-Mac verification remain open. |
| T-151j.8 | Multiplayer household deposit | Deposit an item in a household chest or fridge in another village and verify it becomes that household's property (D-861), leaves the visitor's inventory only after the destination saves, and is not duplicated on reconnect. | 🟡 Source reservation, destination save/receipt and acknowledgement are connected; LAN replay, save-failure and multi-Mac checks remain open. |
| T-151j.9 | Multiplayer resident gifts | Give one or more item kinds to a resident in a visited village. Verify the destination household receives them if the resident is home, or the resident carries them until ordinary delivery when away; the visitor no longer owns them (D-862). For multiple matching quests, check each visitor popup and destination settlement separately, including reconnect before and after each acknowledgement. | 🟡 Gift delivery and per-quest popup settlement are connected; LAN replay, save-failure and multi-Mac checks remain open. |
| T-151j.10 | Competing multiplayer resident instructions | Have two players instruct the same resident in a visited village. Verify the resident's village processes both under ordinary divine-order interruption/replacement semantics, with no separate queue or priority; the later processed instruction governs (D-586/D-841/D-863). Leave the village and confirm the resident's order continues. For matching home and work quests, verify the visitor's popup and destination settlement survive reconnect without duplicate rewards. Queue each instruction while the resident is riding a bus, then replace it with a local or another visitor's instruction; only the instruction actually carried out may earn its issuer the reward. Check death, failed instructions, disconnect before and after each save and acknowledgement, and old saves. | 🟡 Immediate and queued-bus rewards use visitor popup settlement. Isolated engine probes cover remote home and work requests through a bus stop, queued attribution replacement and reload, and reward replay and settlement. LAN, save-failure and multi-Mac checks remain open. |
| T-151j.11 | Multiplayer scavenger search | Click an outdoor and a house-interior search item in a visited village. Verify the destination saves collection, while the visitor receives the popup reward calculated from their own skill levels rather than the destination visitor's skills (D-626/D-629/D-855). The destination quest crosses only after the visitor's two-second popup settles and the acknowledgement is saved. Disconnect before and after each save and replay on reconnect; the quest and visitor reward must each settle once. Also click an item already collected by another visitor and verify no reward is granted. | 🟡 Remote search request, destination receipt and visitor reward replay are connected; LAN interruption, save-failure, overlapping IDs, UI and multi-Mac verification remain open. |
| T-151j.12 | Workplace scavenger search | Across the crafting workshops and gathering offices, check both possible hiding positions are visible and reachable in Walk, can be collected once, award the matching reward, and survive save/reload. Repeat in a visited village and check the two-visible-object limit with the outdoor view (D-664/D-672/D-871). | 🟡 Implemented; interactive and multiplayer validation remain open. |
| T-151k | Multiplayer hotel visits and shared sleep | In a two-player session, reserve, enter, move through and leave a room in the other player's hotel; verify the hotel owner saves the remote booking and the visitor returns home on disconnect without clearing that booking. Confirm simultaneous guests receive distinct rooms. With 4 connected players, verify a second guest floor and its stairs appear; retain a floor containing a valid booking after disconnect until checkout. Verify initial alignment to 07:00 and later join/reconnect alignment only to the host's current time, processing ordinary tasks and day rollover without reversing time (D-835); pause remains unavailable. If any player is not asleep in a booked bed, all villages continue at 1×; once all are asleep, each local simulation advances to 07:00. Repeat on a later night. Let a local booking pass 07:00 while waiting, including while a start message is in flight: verify readiness is withdrawn, no player sleeps until the following day and connections remain intact. Disconnect a waiting participant, including the last client, and verify only remaining players must be ready. Force a save failure while waiting, starting and advancing on both host and client; verify an error, a stop in all reachable villages and preservation of existing saves (D-834). Check save/reload and hotel checkout around the transition. | ⬜ |
| T-151 | Competing gatherers | The first to arrive collects a contested object; resolve simultaneous arrivals with saved seeded randomness and collect each object at most once (D-324). Test deterministic save/reload. | ⬜ |
| T-152 | Household storage | Resources and crafted goods are stored in households, without a separate shared warehouse. Preserve queen stock, coop food, market offers and items in transit under their existing rules (D-325). | ⬜ |
| T-153 | Birth chance | An eligible couple has a seeded 20% base chance each in-game day, subject to existing household and queen rules and risk modifiers. Require one day's food including the prospective child, no separate money minimum, and no extra food or coin cost for birth. No cooldown: retry from the next day if eligible (D-326–D-329/D-777). Check reproducibility across save/reload. | ⬜ |
| T-154 | Resident death and household property | On a resident's death, keep household money and goods in the household and do not distribute a personal inheritance (D-330). On vacant-house collapse transfer remaining money and goods to the main building, forgive its tax debt and rehome cats (D-199/D-234/D-331). | ⬜ |
| T-155 | No win condition | No achievement or population/building threshold ends the game as a win; simulation continues until no villagers remain or the player stops it (D-148/D-332) | ⬜ |
| T-156 | First teacher | When the community needs its first teacher, choose a suitable volunteer if available; otherwise the queen appoints someone. No starter is predesignated and teaching skill zero is eligible (D-38/D-143/D-333). | ⬜ |
| T-157 | Population cap | Population growth is not blocked by a fixed village-wide maximum; show a warning if performance deteriorates (D-335). | ⬜ |
| T-158 | Autonomous priorities | Apply survival first, then household support, then village needs including education; queen decisions follow the relevant strictness rules and work is chosen once per day (D-90/D-307/D-336). | ⬜ |
| T-159 | Farm choice and construction | Build farms using ordinary construction rules without extra animals, seeds or land prerequisites. Check seeded initial selection across all eight types, deterministic category-preserving migration of old saves, and free player type changes across categories, retained after reload (D-340/D-506). With no farm built, verify edible-plant gathering is shown as plant gathering, not as farm work or a farm assignment. | ⬜ |
| T-159a | Farm stock and interrupted work | Check gradual whole-unit accumulation only while actually working, normal full-day output, stock retained after interruption or type changes, separate ownership for farmers from different households, credit only upon arrival, legacy unclaimed stock, concurrent farmers in ID order, collapse loss, and exact save/load during work (D-507/D-779). | ⬜ |
| T-160 | Farm care and failure | Actual farming resets the unused-day count; assignment, presence or type change alone does not. No work means no farm food that day. After two consecutive unused calendar days, animals/crops fail and the farm collapses at the next 00:00; apply D-285's exact-deadline work priority. Test a worked day between unused days and save/reload (D-341). | ⬜ |
| T-161 | Chicken farm and coop separation | A chicken farm produces ordinary farm food only, with no separately collectible eggs or coop broodiness. A standalone coop retains its own egg and broodiness rules, and is exempt from worker-care collapse (D-75/D-83/D-286/D-337) | ⬜ |
| T-162 | Main-building production bonus | At main-building levels 1, 11 and 101, check multipliers 1, 1.1 and 2. At skill 40/workplace 20, farm output is 120/132/240 and craft output 50/55/100 per worker; test mixed workers and rounding once per worker before summing. Craft raw input remains 10 and nail requirements use final output. Gathering, hunting, school and construction remain unchanged; skill levels do not change (D-342). | ⬜ |
| T-163 | Travel and time controls | For the same initial world and RNG state, compare simulated movement and resulting events at 1× and 60×, including a pause during travel. Pause freezes game time and movement; speed must not change outcomes (D-82/D-215). Use `specs/travel-distances.md`. | ⬜ |
| T-164 | Exact save during travel | Save and reload a separate test game during travel; verify the clock, relevant position, movement state and RNG are restored without advancing or replaying events. Compare subsequent outcomes to an uninterrupted run (D-211). | ⬜ |
| T-165 | Headless 30/100-day soaks | On seeds 1, 12, 42 and 1337, check daily invariants and same-seed determinism through day 30 and 100, or until game over (D-430); encode/decode the world at day 30 and compare snapshots and continued state/RNG. This does not cover UI responsiveness or SQLite/app relaunch. | ⬜ Re-run after farm functionality is implemented. Historical results cannot establish food balance or survival with incomplete farms. |
| T-165a | Village balance (D-773/D-775) | Simulate five fresh villages independently per low, medium and high risk, with friendly queen, immigration off and all household risks matching; check every village against its birth, survival, construction, independent-home and day-20 requirement for three actual work days at one newly built farm, in `specs/risk-level.md`. Separately reproduce immigrant work, schooling and travel in a copy of Knetterveen. | 🟡 Latest 15-run template measurement: 0/15 met all applicable template conditions. Newly built houses used the scenario risk in an isolated copy. Calibration and interactive verification remain open. |
| T-165b | Birth and construction priorities (D-782/D-784) | At matching risk settings and friendly strictness, verify eligible birth probabilities for all seven levels from 20% to 100%, including 60% at level 3. Check that full homes with an eligible adult couple can prioritize expansion; when food is immediately short, check a viable farm is prioritized ahead of housing. Preserve existing eligibility, resources, special orders and save/reload behavior. Compare outcomes across seeds before deciding the experimental child-desire trigger. | 🟡 Temporary check passed for all seven birth probabilities. In the D-785/D-786 rerun no village met all benchmarks or the self-built-home requirement; one met its farm requirement. Direct priority and running-app checks remain open. |
| T-165c | Forecast farm demand (D-785) | Check farm planning before an immediate shortage against household consumption, material acquisition and building time. Check actual-yesterday versus maximum-worker-output estimates at all seven risk levels, including the 50/50 midpoint; verify unknown history, unavailable workers, food access, deterministic replay and old saves. Include full and fractional feast days, when consumption continues but ordinary production stops. Check a farming-skill-0 adult can work a farm without an immediate shortage (D-785b). | 🟡 Temporary feast-boundary and forecast checks passed. Only one of 15 villages in the earlier run met its farm deadline; food access and running-app verification remain open. |
| T-165d | Market sellers waiting for a bus | Check that a seller and reserved offer remain active while waiting for a planned bus, including after save/reload; verify failed or stale departures and market closing still release the offer. Confirm buyers can actually purchase food after sellers arrive. | 🟡 Temporary departure/reload/closing checks and a low-risk seed 101 reproduction passed; broader balance and running-app verification remain open. |
| T-166 | Risk setting persistence | General and per-house risk levels round-trip through `World` JSON and preserve snapshot schema v9; level 0 remains unchanged for all houses. This is engine serialization, not SQLite/app persistence. | ✅ — `QaTestsRound3.riskLevelsIncludingZeroSurviveWorldSaveAndSnapshotV9`; seed 425, values 6/5/2 and 0/0/0, identical zero-risk continuation for 10 days |
| T-167 | Winter temperature and slip chance | For 32 seeds, normal winter daytime temperature is -5…2 °C, snow is -10…-5 °C, night is 10 °C colder; slip chance is linear from 75% at -10 °C to 0% at 0 °C. | ✅ — `QaTestsRound3.winterTemperatureAndSlipMatchD390`; seeds 1–32, all tested temperatures -20…10 °C |
| T-168 | Generated building names | Across Dutch and English generated villages, building names are locale-valid, unique across generated named entities, at most 20 grapheme clusters, and contain no digits. | ✅ — `QaTestsRound3.generatedBuildingNamesStayUniqueShortAndDigitFreeInBothLanguages`; seeds 1–32 per language |
| T-169 | Birth, death and construction events | Trigger an actual birth, villager death and building completion; verify structured event kinds and key severity/facts. This is a sample, not the full T-104 catalog. | ✅ — `QaTestsRound3.birthDeathAndConstructionEmitStructuredEvents`; birth, parentless death and construction completion events |
| T-170 | Queen's daily schedule and market itinerary | Check sleep 22:00–07:00, breakfast in the dining hall 07:00–07:30, dinner in the dining hall 18:00–18:30 and daytime/evening room changes. Verify the initial random market, subsequent closest reachable markets, late arrival within the last 10 minutes, at most one visit per market per day, and the return deadline. Compare save/reload and uninterrupted runs (D-435–D-445/D-464). | ⬜ |
| T-171 | Jester attendance and mood | Check that only a full 15-minute performance attended by the queen gives the mood effect, and that it ends when the next performance starts even if she is absent. Check the existing 5% effect, sleep, and save/reload across performance boundaries (D-371/D-446–D-448). | ✅ Automated: `QueenCourtTests` cover attendance, interruption, sleep, next-performance expiry, seeded mood decisions and reload; `QueenMoodWorkTests` cover work-decision effects. Visual inspection remains separate. |
| T-172 | Workplace capacity demand | Require two consecutive days of product shortage plus people unable to obtain a place, and actual work in all existing places; assignment alone is not enough. Compare time to extra places from upgrading and building, with construction constraints and save/reload (D-449–D-452). | ⬜ |
| T-173 | Food versus housing materials | At zero risk, prioritize food up to the two-day reserve; at higher risk apply the risk-scaled food-money reserve, reaching no reserve at maximum risk. Confirm food-shortage response and deterministic save/reload (D-422/D-431/D-453). | ⬜ Automated: `MarketTests` cover zero, intermediate and maximum risk ordering; dedicated two-day reserve and replay coverage remains to be verified. |
| T-174 | Queen's non-market visits | At 09:00 on suitable days check the 50% chance, random eligible destination, at most one visit, 30–60-minute duration, market priority and meal/return deadlines. If nobody is inside on arrival she returns home and the attempt counts. Visits have no additional gameplay effect; compare save/reload (D-454–D-461/D-463). | ⬜ `QueenVisitTests` cover seeded 09:00 rolls, varying destinations, bounded duration, one attempt, empty arrival, priority and reload; end-to-end UI check remains. |
| T-175 | Sold-out market sellers | A sold-out seller immediately travels home, vacates their stall and does not sell again that day; closing is recalculated from remaining sellers. A waiting queen follows the new closing time; the last sold-out seller closes the market immediately. Check seller proceeds, travel, save/reload and multiple markets (D-465–D-467). | ⬜ `MarketTests` cover departure, revised closure, queen waiting, proceeds and reload; combined multiple-market interruption and reload remains to be verified. |
| T-176 | Pregnancy and birth lifecycle | Check that the seeded daily eligibility roll starts a one-day pregnancy, reserves a house slot, and shows the mother and normal-severity event; verify the baby sex survives save/reload and birth occurs at the next midnight even if food later runs out or strictness changes. Check movement only when mother and baby fit, and release the reservation if she dies. Verify projections, legacy decoding, event history/notification and the Houses-tab badge (D-522/D-646–D-650/D-657/D-677). | ⬜ Implementation and running-app acceptance pending; focused tests may be added during implementation. |
| T-177 | Pregnancy work and study restrictions | On pregnancy start, check no new work or study is assigned, an active divine work order is cancelled with existing settlement rules, carried goods are preserved/settled, and permitted household errands remain possible (D-648/D-678/D-679). | ⬜ Implementation and running-app acceptance pending; focused tests may be added during implementation. |
| T-178 | Immigration | With the setting off, advance beyond day 45 and confirm no arrivals; enable and save/reload, confirm a seeded 30–45-day interval, and disable/re-enable for a fresh interval. At the due day, check arrival at 00:00 after deaths/moves/adoptions and before births/work, family members, starting stocks, instantly funded missing workplaces, safe road extension, blocked-site retry, sibling movement restrictions and one next interval. Compare same-seed replay, save/reload, game switching and Dutch/English settings/events; verify queen-stock purchases, market purchases and forgiven material shortage. | 🟡 Focused schedule, family, funding, contract and blocked-site retry tests pass and the release build succeeds; successful side-road routing, full-suite, save-switch UI and running-window acceptance remain. |
| T-179 | Map building and pond visuals | Check neon sign supports meet the roofline from all road-facing directions; confirm the coop has a continuous wall-to-roof gable; inspect the park pond for a recessed, filled-water appearance and fish that stay near its surface. | ⬜ Running-window visual acceptance pending. |
| T-180 | Worker skill presentation | In the Workers tab, confirm each skill has a recognizable icon instead of a bullet, the skill name and level remain legible, and expanding/collapsing long skill lists still works. | ⬜ Running-window visual acceptance pending. |
| T-182 | Horse riding | Compare the meadow with a cow farm in both map and Walk views, including pasture/stable navigation and day/night placement. Verify the farms list shows both meadows without production or removal and opens their overview; map horse clicks do not start a ride. Check the meadow overview closes with the standard red X and Escape. In Walk, check the horse's appearance and forward-facing orientation in third person. Check that the horse interaction popup remains compact and its name, close button and actions remain usable. Pet and brush in both perspectives, inside and outside, including while paused: in third person the visitor's arm moves without an extra arm and the brush is visible. Mount outside the meadow; look back and verify the ridden horse is absent from the three-horse meadow. Confirm waiting and returning horses are absent from the meadow, the waiting horse can be remounted, and returning horses cannot be selected. Refresh the scene while mounted, waiting and returning; verify collisions, obstacle avoidance, jumping, winter slipping and the 15-second return through the pasture opening, including while paused. Check entrances near gardens, lamps and telephone booths remain clear, and that real obstacles are still respected. | 🟡 D-771/D-772 map, farms list and Walk interior are implemented. A scene probe covered entrances in 16 generated villages and a blocking obstacle; the compact popup, revised horse presentation and return, full flow and winter slipping await running-app acceptance. |
| T-181 | Chicken laying visits and group leadership | Check the seeded 33% laying roll, 24-hour laying time and 30-minute nest visit, including manual additions, first-load timing, occupied nests, brooding overlap and save/reload. Verify daytime group leadership and that collection occurs only after the laying hen leaves (D-509/D-511/D-651–D-661/D-676). In both coop popup and Walk, observe the actual collector and collected eggs; check multiple collectors/eggs, scene refresh, reopening, switching games, pause and 1×/60×. The visual replay follows the already completed transfer and must not change stock again. | 🟡 Focused engine regressions, including overfull-coop save/reload, pass. Collector presentation is implemented but requires running-app acceptance and subsequent presentation tests. |
| T-183 | Person mood indicators | With snapshot values available, verify angry/red, neutral/yellow and happy/green icons immediately follow each resident's name; the queen has a separate Workers-tab row. Check localized accessible labels in all supported languages and confirm nil/legacy values show no guessed state. | ⬜ Presentation mapping and v76 contract are implemented; resident mood rules, populated engine values and running-app acceptance remain open. |

## Balance probes (design feedback, not pass/fail)

Watch and report, with day numbers:

- Does anyone ever reach level 10 in a skill before dying of hunger?
- Is the first market built before or after the first death?
- Does the queen's spending visibly move the economy?
- Does population grow, stall, or collapse by day 30/90?
- Are houses filling up or standing empty?
- Is the 5-minute day too slow to watch? (Report; the designer decides.)

## Bug report template

```
Title:        Short, specific ("Birth occurs in a full house")
Day:          12
Fresh/continued save, speed:
Steps:        1. … 2. … 3. …
Expected:     What the draft/decision log says, with section or decision ID
Actual:       What happened
Evidence:     Screenshot, event log lines, sqlite3 query output
Save:         Copy of the sqlite file, if reproducible
Severity:     blocker / major / minor / cosmetic
Owner guess:  sim / persistence / front-end / design
```

## Definition of done (v1)

- Every `v1` rule in brief 01 maps to at least one test.
- Fresh and continued runs pass all non-blocked tests.
- The 30-day soak passes at least twice, including one run where the app is
  quit/relaunched at least three times.
- Open bugs are triaged by severity, with a copy of the save attached.
- The designer has accepted the run and the UI checklist.
- T-23 passes on the development Mac; no second-Mac check is required (D-469).
