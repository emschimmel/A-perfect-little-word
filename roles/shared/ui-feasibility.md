# UI Feasibility Check

**Date:** 1 January 2027
**Scope:** `04-front-end-developer.md` and `shared/data-contract.md` against
SwiftUI on the two target Macs (macOS 14+).
**Method:** typecheck and link a prototype view using the same types, tables,
clock, popovers and inspector; inspect the installed SDK and toolchain.

The API check ran on the planning Mac. The front-end Mac is macOS 14+; Xcode is not used (D-400),
so its visual checks are done by running the built `.app`.

## Contract v99 (worker task details)

The worker table can show the assigned construction target and craft product
using optional snapshot fields and existing localized product names. Older
snapshots may lack these details. LAN protocol 51 requires v99; interactive
and compatibility validation remain open.

## Contract v98 (household influence distribution)

The engine projects D-944 fractions per house. App and web display the same
rounded percentages and a bar, including D-946's temporary mood transfer;
plan decisions do not yet use this distribution. Older snapshots retain their
existing distributions or the global formula. LAN protocol 50 requires v98.
Interactive validation remains open.

## Contract v96 (fair admission and park visitors)

GameCore projects the saved admission price, edit bounds, optional per-edition and all-time park visitor counts, and the optional custom souvenir-stall name (D-940). Nil means unknown. App/web controls, LAN protocol adoption, and interactive validation remain open.

## Contract v95 (fair eligibility, stalls, queen focus, and risk formula)

The snapshot reports whether the annual fair is held, population and threshold, a countdown that skips a declined edition, current park occupancy, east-stall opening threshold/state, and saved product choice per stall. It also exposes queen focus (`none` by default, display-only until its effect is decided), living neutral mood, and the D-417 risk weights selected by strictness. LAN protocol 47 requires v95. App and web interactive validation remain open.

## Contract v94 (fair souvenir edition counts)

The fair tab shows separate sales columns for the current or most recent fair
and all editions, without presenting unavailable old counts as complete.
Park-visitor rows use the same periods, but their counting definition remains
open. LAN peers require v94. Interactive validation remains open.

## Contract v93 (fair stall names and souvenir sales)

The fair tab can edit saved stall names, including for planned stalls before
the first edition. It displays recorded souvenir counts with an explicit
partial-history label for older saves. LAN peers require v93. Interactive
validation remains open.

## Contract v92 (fair resident movement boundary, partial)

The existing worker delay flag also stops map extrapolation when any fair group
member slips or an opt-in boundary may block movement. No new UI calculation is needed.
This alone does not establish a safe railway crossing; LAN requires v92.

## Contract v91 (resident fair stall staff, partial)

The food-stall snapshot identifies an active resident attendant, if present;
otherwise the replacement attendant is shown. Resident wages and eligibility
remain in GameCore. Older snapshots may omit the wrapper; LAN requires v91.

## Contract v90 (resident fair rides, partial)

The map uses the engine's active ride, rider IDs and game-clock interval to
place resident figures on the attraction and animate it. The saved engine state
owns the ride and its occupancy; older snapshots may omit the wrapper. LAN peers
require v90; multiplayer fair access remains closed pending railway safety.

## Contract v89 (fair food service, partial)

The map projects a replacement attendant at each staffed food stall during
opening hours. The fair tab can show separate zero or positive portion counts;
older snapshots may omit the stall identities. The engine handles free food,
staff wages and the queen's shortfall, not the presentation. An admitted solo
Walk visitor can request a portion by clicking a staffed counter. Restaurant-worker
assignment and interactive visual acceptance remain open.
LAN peers require v89.

## Contract v88 (resident fair souvenirs, partial)

The map uses the resident's projected souvenir kind to draw the latest eligible
balloon, cuddly toy or party hat. Expiry is calculated by GameCore; older
snapshots may omit the field. LAN peers require v89; visual acceptance remains open.

## Contract v87 (fair attraction names, partial)

The year-round fair tab presents the saved wallet in a styled treasury card,
allows inline editing of souvenir prices and the persisted custom names of the
roller coaster and carousel, and uses localized defaults when names are unset.
Custom names also label the ride-statistics rows. Older snapshots have no names
field; old saves load with default names. The LAN version guard requires v87.
Interactive visual acceptance remains open.

## Contract v86 (fair statistics, partial)

The year-round fair tab displays actual ride starts for each recorded edition
and across editions. Unknown historical attraction attribution remains
unavailable. Food-stall portions appear only when actual sale records exist; no
records means unavailable, not zero in v86; v89 distinguishes supported stalls
with zero sales. Older snapshots have no statistics projection. Interactive
validation remains open.

## Contract v85 (fair site projection, partial)

The snapshot supplies the actual site status and, only for a currently reserved
site, its cell origin, dimensions and attraction centers. Missing status in an
older snapshot means unknown; unavailable or obstructed does not provide a
location. This is not a safe entrance, crossing, or playable fair. App rendering
and LAN version handling are not updated or validated; peers need matching
contract versions. Running-app validation remains open.

## Contract v84 (fair newspaper advertisement)

The weekly newspaper displays the informational fair advertisement when its
publication day falls in fair week; older snapshots may not contain the
status. The fair is not yet playable. Running-app validation remains open.
LAN peers require v84.

## Contract v83 (fair souvenir prices, partial)

The year-round fair tab displays the wallet and edits the three independently
adjustable souvenir prices. The v86 statistics projection now displays actual
ride counts; food-stall sales remain unavailable until their sale recorder is
connected. Interactive validation and LAN command integration remain open.
Older snapshots may have no prices. The LAN guard now requires v84.

## Contract v82 (fair calendar and wallet, partial)

The UI can display the fair's current calendar/opening state, recorded edition
start days and persistent wallet year-round. No attendance, transactions,
attractions, or statistics are projected yet. Older snapshots have no fair
projection. At v82 LAN peers required the same version; the version guard required that
version. Running-app validation remains open.

## Contract v81–v82 (family data, partial)

The house interior can use known parent IDs, recorded immigrant sibling IDs,
the birth or immigrant family home and the adoptive home to give known adult
children their own bedroom.
Birth blockers can identify known biological siblings. Missing relationships
remain unknown; adoptive parents are not identified. Running-app validation
remains open; LAN peers must use the same contract version.

## Contract v78 (remote hotel bookings, partial)

The hotel projection includes sorted remote-player booking and location state,
with older snapshots decoding to no remote guests. The App must render this
state read-only and route hotel actions to the owning village. Multiplayer
sleep readiness is transient. Interactive acceptance remains open.

## Contract v77 (train station, partial)

The optional station projection carries a stable ID, map position and
house-style appearance. The App draws it with the existing residential
building model and exposes its bus stop in Walk route selection. Interactive
visual verification remains open.

## Contract v76 (person mood indicator, partial)

The Workers tab can render the optional `MoodView` from a resident or queen
snapshot as a localized red angry, yellow neutral, or green happy icon after the
name. The queen has her own row; her existing temporary good-mood state maps
only to happy. Missing mood remains undisplayed rather than being inferred.
Resident mood rules are undecided, so their current snapshots provide no mood.
App build and running-app visual acceptance remain open.

## Contract v75 (newspaper advertisements, partial)

The newspaper displays all tradeable product categories and crafted subtype
labels in each supported language, including queen offers. The generic
advertisement list preserves the prior food-only projection for older
consumers. The UI presents saved publication data only; physical gifts are
handled by GameCore. Running-app layout acceptance remains open.

## Contract v74 (newspaper story, partial)

The newspaper presents up to three recorded events with localized commentary
and a locally drawn illustration keyed to the latest event. Older snapshots
fall back to the single story event. Running-app and story-quality acceptance
remain open.

## Contract v73 (restaurant advertisements, partial)

The newspaper displays saved restaurant advertisements in all supported
languages. The dining decision stays in the simulation. Running-app
verification and balance calibration remain open.

## Contract v72 (feast promotion, partial)

The newspaper can show the projected next feast day in the supported languages.
Running-app verification remains open.

## Contract v71 (weekly newspaper advertisements, partial)

The newspaper shows saved food offers and breakfast requests in the supported
languages, or distinguishes an empty list from an older issue with no saved
advertisements. Non-food advertisements and gifts are not implemented.
Running-app verification remains open.

## Contract v70 (weekly newspaper, partial)

The optional newspaper projection provides its publication day and a suitable
event for a locally presented story. Advertisement and gift integration and
running-app verification remain open.

## Contract v69 (farm bus stops)

Farm stops use the existing stop projection and map presentation. Interactive
verification remains open.

## Contract v68 (two buses)

The map uses the snapshot's two vehicle positions and passenger lists. Walk
camera follows the visitor's assigned bus. Interactive verification is open.

## Contract v67 (market bus stops)

The existing stop projection can include a market. The existing map and Walk
views render stops from the snapshot; running-app verification is pending.

## Contract v66 (skill progress)

Visitor current XP may be fractional after migration. The App displays the
fraction and uses the snapshot threshold for progress; old integer snapshots
remain decodable. Running-app verification remains open.

The original prototype did not cover D-210–D-216's settings, multiple saved
games, exact mid-day save and restoration, or save management. These now belong
to the app/controller and persistence interfaces; see the build plan for
current verification status.

## Contract v63 (feast)

The optional `WorldSnapshot.feast` now projects active-feast closure, attendance,
celebration, decorations/music timing, stall positions and stock/proceeds, and
individual meal purchases from persisted `World` state. Older snapshots decode with no
feast projection. The UI presents these values and localized market-trade
events; it does not infer simulation rules. App integration, localization and
running-app verification remain outstanding and are outside this GameCore task.

## Contract v62 (square and access paths; prior version)

New villages expose the square and pedestrian paths separately from vehicle
roads, and identify the castle-clearance cells reserved from decorations.
SceneKit renders the square and narrow paths without turning them into asphalt.
Older snapshots decode with no paths or clearance; square growth is unfinished.
The existing restaurant-dinner projection is also consumed by terrace
presentation. Restaurant service and actual attendance are not yet verified.

## Contract v60 (resident bus passengers)

The bus snapshot lists resident passenger IDs, and onboard residents are not
drawn outdoors or inside a building. SceneKit shows a limited number of seated
figures through the windows. Older snapshots have no passenger list.

## Contract v59 (cooking school skill)

The App must handle `Skill.cooking` in exhaustive skill-symbol and school
classroom presentation switches, and localize `cooking` for every supported
language. Existing skill and school displays can then show its level and XP.
App integration and running-app verification remain open.

## Contract v65 (hotel)

The snapshot projects hotel booking and visitor location. Deterministic hotel
migration and the Walk interior are integrated; a failed safe-site migration
preserves the original save. Running-app verification remains open.

## Contract v58 (visitor bus action)

The saved visitor action supports waiting, riding and arrival. Walk Around
exposes stop selection, the route, waiting and restored travel; running-app
verification remains open. Resident travel is partially connected separately
and still needs end-to-end verification.

## Contract v57 (bus presentation)

The snapshot provides a saved station, stops and bus route/timing for the map.
Passenger use and Walk Around interaction were added in later contract
versions; running-app visual verification remains open.

## Contract v56 (crafted subcategories)

The workbench, house chest, backpack, market and gift controls can display
specific crafted items while retaining their existing economy categories.
Running-app verification remains open.

## Contract v55 (meadows)

The snapshot exposes decorative meadows and horses. Running-app verification
remains open.

## Contract v54 (fruit trees)

Gatherable trees expose their persistent kind and bearing state; the map can
render fruit independently of season. Apple and pear food items are identified
in the snapshot. Running-app verification remains open.

## Contract v53 (woodworking nails)

The workbench quote and material guidance include the nail required above
woodworking level 20; a saved older action keeps its original reservation.
Running-app verification remains open.

## Contract v52 (established workbench products)

The workbench offers the existing products appropriate to its building, with
their required skill levels. It shows the chosen item while crafting. Specific
new subcategories and interactive acceptance remain open.

## Contract v51 (wool inventory)

Sheep-farm wool is carried to the household and appears in the house chest
and visitor backpack. Wool remains separate from the ordinary resource tabs.
Running-app verification remains open.

## Contract v50 (single-item workbench actions)

The existing visitor decoration products show a fixed one-item duration and
material quote; completing an item stops the action. Additional product
subcategories and interactive acceptance remain open.

## Contract v49 (coop nest and egg presentation)

The coop snapshot now exposes assigned nest boxes, laying-visit timing and
per-hen incubation counts. Coop interiors use those assignments; the detail
views show the real collector from the current update's lifecycle events.
These changes use existing simulation state and do not add gameplay rules.
The running app still needs interactive verification.

## Contract v48 (food subcategories)

Food remains the aggregate resource in gameplay and ordinary tabs. The
snapshot carries typed stock for fridge, farm, market and coop presentations;
older snapshots may omit it. The SwiftPM App build passes, while running-app
verification of each presentation remains open.

## Contract v47 (chicken nest visits)

The coop interior can use `CoopAnimalView.isLaying`, independently of
`isBroody`. Older snapshots leave laying status unknown. Engine and snapshot
integration are in progress; interactive verification and presentation of
group movement remain required.

## Contract v46 (partial pregnancy)

The existing pregnancy and reservation fields now carry values, and
`pregnancyStarted` is a distinct event. Older snapshots can leave these
fields unknown. Active order cancellation uses existing settlement behavior;
edge cases and running-app verification remain open.

## Contract v45 (coop food and immigration schedule)

The coop food chest and immigration countdown use engine-projected values.
Older snapshots may omit them; no arrival time is invented for older data.
Running-app verification remains open.

## Contract v44 (worker death time)

The workers tab can display the recorded death day and time from the snapshot,
or unknown when no event is available, and locally hide deceased workers without
changing the World. The control and seven-language labels still require
running-window acceptance; no App feature tests have been added.

## Contract v43 (partial house search items)

The house ID, floor and local position can be shown and clicked in an interior
scene, and provisional daily generation includes house floors. The new placement
limits, running app and complete older-save handling still require verification.

## Contract v42 (pending Speurtocht rewards)

The snapshot includes an ordered pending-reward queue even outside daylight or
when the hunt is disabled. The App presents one popup at a time, then asks
GameCore to atomically settle that reward. Reload restarts the pending popup;
interactive verification is still open.

## Contract v41 (partial Speurtocht state)

The snapshot carries a daylight-only projection of saved daily hunt state.
The setting is available; before sunrise the App installs a practical
closed-bridge Walk projection and GameCore targets ten quests with at most six
find quests and a seeded mix of find, collect and available do quests. D-641
removes the formal completeness-proof prerequisite. If projection fails, the
day reports a blocker and the App retries if its geometry or other projection
inputs change, including after reload. Six localized shapes, Walk-only clicks and feedback are
wired; visibility and reach still require running-app checks. Collect, bell,
telephone call, gift, go-home, specific work instruction, outdoor chicken and
numbered farm animal rewards follow matching actions. Farm animal slots are
presentation identities, not individual simulated livestock.

## Contract v80 (workplace search items)

The existing search-item building ID, floor and local position may identify a
crafting workshop or gathering office. Rendering and collection use the Walk
interior; running-app visibility and reachability still require validation.
Multiplayer peers need the same snapshot version.

## Contract v40 (worker skill XP)

`WorkerView.skillProgress` supplies each known skill's level, fractional
`Double` current XP and optional integer next-level threshold in stable skill
order. Compact Workers-tab bars can divide current XP by the threshold; a nil
threshold denotes the cap. Earlier snapshots synthesize zero XP, not recovered
progress. The UI and save/reload behavior still need running-window validation.

## Contract v39 (hunt setting foundation)

The per-game setting can be enabled; the v41 snapshot adds saved daily state.
A read-only
`scavengerHuntEligibleFindRewards()` API previews skill-eligible catalog IDs.
A separate pure helper calculates gathered-resource reward quantities; neither
API draws, settles rewards or makes quests. The read-only crafted-quantity
preview uses the current skill and fixed reference level-1 workbench/castle,
with 240 minutes prorated against the 660-minute batch and rounded down.
Search placement uses the shared outdoor model and a practical scene
projection (D-641), not a claim of complete scene coverage.

## Contract v38 (visitor skill XP)

The snapshot exposes six visitor skill levels and current/next-level XP for
read-only Player settings. A nil next-level value means level 40. The hunt
setting is exposed in v39. Running-window verification remains open.

## Contract v36 (household storage)

The house snapshot supplies named household-item quantities and unidentified
goods. Walk mode displays them in the refrigerator and chest; the engine owns
transfers. Running-window verification remains open.

## Contract v35 (household requests)

The engine identifies known-absent visitor item kinds per household. The
conversation intersects those with the backpack and can display a request in
the resident's language. Unknown legacy product identities are not guessed.
Running-window verification remains open.

## Contract v34 (building and school instructions)

Construction options include a project ID, name, building type and grid
position even when the new project is absent from the building snapshot.
Teaching and study options identify the school; a study option also supplies
the chosen skill and resident's level. The conversation presents these engine
options and reports typed failures. Execution, save/restore and visual behavior
still need verification.

## Contract v33 (immigrant language)

The house and resident snapshots expose an immigrant language only during the
first 180 days after arrival. This lets the map render a temporary language flag
and lets both phone and in-person conversations select the resident's reply
language without moving game rules into the UI.

## Contract v32 (partial craft interruption)

The go-home preview reports returned craft input and nails; execution refunds
unfinished reservations before the trip home. The UI can display the typed
reservation error when the engine cannot safely settle the interruption.
This does not complete resident work orders or their alternative/deferred paths.

## Contract v31 (partial gathering interruptions)

The existing gathering-order API can also redirect gathering before any output
is earned, including mid-journey. The ordinary snapshot route reflects the
redirect; no additional visual fields are needed. Other interruptions and
autonomous alternatives remain incomplete.

## Contract v30 (partial resident instructions)

The engine provides typed gathering-order preview and execution for a limited
set of interruption states. Impossible-order alternatives and late-order
deferral remain unimplemented; these methods are not yet sufficient to enable
the Walk conversation's complete work control. Partial conversation
integration supports go-home and currently eligible gathering instructions;
visual acceptance is not claimed.

## Contract v29 (visitor actions)

The optional `WorldSnapshot.visitorAction` exposes a saved in-progress visitor
gathering or crafting action. Older snapshots decode with no active action.
Action timing, persistence and workbench controls remain subject to the
walk-around checklist and running-window acceptance.

## Contract v28 (immigration)

The game-settings panel reads the per-game `immigrationEnabled` snapshot field
and sends edits through the controller, which saves the updated `World`.
Existing pre-v28 snapshots decode as disabled. Arrival events use the existing
structured event list and localized event preferences; no additional screen or
map interaction is needed.

## Contract v27 (royal carriage)

The castle snapshot supplies the stable ID/name, three horses with stable or
carriage locations, and the horse groom identity, role, current location and
staff-bedroom room, plus the carriage's position, route and edge timing. Old
snapshots may omit carriage fields; new v27 snapshots require a carriage
position. App consumers and focused scene tests are in place; running-window
visual acceptance remains open.

## Contract v26 (castle stable)

The castle snapshot supplies stable, horse and keeper identities and locations.
Horse locations no longer need to be inferred from queen location fields. The
keeper works 07:00–19:00, end exclusive (D-552).

## Contract v24 (birth considerations)

The house view can display the engine's current-state birth considerations;
these are not a prediction or a pregnancy implementation. The incomplete v25
pregnancy draft is not emitted by the engine or mock. See the contract for its
compatibility warning and the build plan for remaining verification.

## Contract v23 (building events)

The event log can translate the recorded building type and open an existing
completed building by its stable ID. A removed building cannot be opened.
Legacy events without a recorded type show the current type if available,
labelled as current; otherwise the type remains unknown.

## Contract v22 (household dinner)

The house interior can place a resident with a non-nil
`WorkerView.dinnerLocation` at the dining-room or garden table. The engine
already filters for allocated portions, actual presence and the 18:00–18:30
window. A travelling resident remains on their real map route. Missing legacy
data remains unknown and is not synthesized. App integration and visual
verification are not included in this change.

## Contract v19 (queen mood)

The main-building tab can show the queen's temporary good mood from the
snapshot; legacy snapshots leave it unknown. The indicator does not infer a
mood from the jester animation.

## Contract v18 (village name)

The header displays the snapshot's village name and can submit a validated
rename through the engine. Saves and game selection use the same name; no saved
world migration is needed. Window and save/reload inspection remain open.

## Contract v17 (gatherable map objects)

The map can render each actual gatherable from `WorldSnapshot.gatherables`,
using its stable ID, kind and exact simulation grid position. This includes
trees, iron, stone, wild animals and plants, independently of worker
discovery. Gatherable wild animals are separate from the existing animal
markers. Pre-v17 snapshot JSON without the field decodes to an empty array;
v17 and later require a non-null array;
saved worlds are unchanged. App rendering and real-window visual checks are
not part of this contract change and remain unverified.

## Contract v16 (house skins)

The house popup uses a separate skin picker alongside the existing layout and
colour controls. Both choices are saved independently; old saved appearances
retain their previously displayed skin. Real-window visual verification remains
open.

## Contract v15 (queen market journey)

The queen uses the existing route interpolation model for her map marker;
outdoor activity navigation follows that marker. A market interior uses the
engine-supplied target. The real-window appearance and navigation have not yet
been visually checked. Castle-room scheduling is implemented; see the build
plan for the remaining real-window checks.

## Contract v7 (castle and worker routes)

Castle position and remaining worker route are supplied as grid coordinates.
At v7, the route did not expose sub-cell travel progress; v9 added it. See the
build plan for current rendering and visual verification status.

## Contract v6 (D-406)

The snapshot adds `roads` and `squareCells` as ordered grid-point arrays;
square cells are also roads. GameCore and its mock compile and are exercised
by the Swift package tests on this Mac. Rendering these fields and visual
checks on either Mac have not been verified by this change. Existing v5
snapshot JSON is not automatically migrated.

## Contract v5 (D-399)

The v5 prototype typechecked with `swiftc -typecheck -parse-as-library` against
the macOS 14 target; its original check did not run an app window. Settings,
multiple saved games and exact mid-day saves (D-210–D-216) belong to the
app/persistence layer. See the build plan for current verification status.

## Verdict

**Yes, the UI as briefed is possible.** Every column the original draft requires
(lines 125–150) has a field in the data contract, and a prototype using those
types compiles cleanly against the macOS 14 API level.

Two practical points:

1. **No Xcode (D-400).** The app is a SwiftPM executable wrapped into a `.app`
   by a script and ad-hoc signed; a spike showed a SwiftUI window opens this
   way. SwiftUI Previews and asset catalogs are unavailable; icons go through
   the build script.
2. A handful of behaviours need a specific shape (popover anchor, separate clock,
   skills sort key). All are small design decisions, not blockers; they are now
   reflected in brief 04 and the contract.

## Evidence

| Check | Result |
|-------|--------|
| Planning Mac | MacBook Pro, arm64, macOS **26.6.2** |
| Front-end Mac | macOS **14 or newer**, Command Line Tools only |
| Swift | **6.3.3**, target `arm64-apple-macosx26.0` |
| macOS SDK | **26.5**, via Command Line Tools |
| Xcode | not used (D-400) (`/Library/Developer/CommandLineTools` is active here) |
| Prototype typecheck, deployment target **macOS 14** | ✅ no errors or availability warnings |
| Prototype link | ✅ arm64 Mach-O executable (542 KB) |

The prototype covered: four tables with selection and sortable columns, custom
cells, `.help` tooltips, a skills popover, an `.inspector` side panel, a
`TimelineView` progress clock, pause/speed controls, a `TabView`, a menu command,
number formatting and `@Observable`.

Commands used (the prototype was a temporary file, not part of the project):

```sh
SDK=$(xcrun --sdk macosx --show-sdk-path)

swiftc -typecheck -parse-as-library \
  -sdk "$SDK" -target arm64-apple-macosx14.0 Prototype.swift

swiftc -parse-as-library \
  -sdk "$SDK" -target arm64-apple-macosx14.0 Prototype.swift -o Prototype
```

What this proves: the SwiftUI APIs, the data shape, and the deployment target are
valid. What it does **not** prove: visual behaviour (tooltip timing, column drag
resizing, redraw smoothness) — those are milestone M1/M2 checks with a running
app window.

## Requirement matrix

Legend: ✅ verified possible · ⚠️ possible with the noted adjustment · ❌ needs a
decision or prerequisite.

### Data for the four required tables

| Draft requirement | Contract field(s) | Verdict |
|-------------------|-------------------|---------|
| Worker name, activity, sex, child/adult, skills, home, workplace | `WorkerView` | ✅ all present |
| House name, level, capacity, budget, resources, residents | `HouseView` | ✅ all present |
| Current birth considerations | `HouseView.birthConsideration` (v24) | ⚠️ Engine projection supplies localized-neutral blockers and conditional queen/chance scenarios; UI presentation and visual verification remain open. It is not the previous decision or a next-day forecast. |
| Building type, level, worker count | `BuildingView` | ✅ present; `buildings` excludes houses and main |
| Main building level, money spent, money earned | `QueenView` | ✅ present |
| Suggested age | `WorkerView.age` (child = highest skill level, D-343; adult age TBD) | ✅ present (v3) |
| Suggested "studying X" / "earned yesterday" | added `studyingSkill`, `earnedYesterday` | ⚠️ contract extended |
| Suggested "days until starvation" | not present | ⚠️ optional; needs an engine field |
| Footer "population stable" | worker count only | ⚠️ optional; drop the word "stable" or add history |

### Framework behaviour

| Requirement | Verdict | Notes |
|-------------|---------|-------|
| One window, five tabs | ✅ | `TabView` / `WindowGroup` |
| Four tables with scrolling | ✅ | SwiftUI `Table` |
| Live update after a day | ✅ | publish one immutable snapshot per day |
| Smooth day-progress bar | ✅ | `TimelineView`; do not regenerate the snapshot every second |
| Pause / resume / speed | ✅ | controller protocol already in the contract |
| Sortable columns | ✅ | `Table(sortOrder:)`; sort the array before passing it |
| Sort by skills | ⚠️ | needs a presentation key (highest level, then sum) or left unsorted |
| Full skill list | ✅ | `…` button popover, hover, or row inspector |
| Hover tooltips | ✅ | `.help` |
| Child/adult, homeless, starving badges | ✅ | `kind`, `homeID == nil`, `isStarving` |
| Money formatting, thousands separators, aligned digits | ✅ | `formatted()`, `monospacedDigit()` |
| Empty states | ✅ | normal SwiftUI conditionals |
| Event log | ⚠️ | The prototype checked only a newest-first list capped at 200. D-204–D-209 now require complete paged history, live events, localization, filters, settings and side notifications; contract revision and new UI/visual checks are needed |
| Menu commands | ✅ | `.commands` |
| Dark mode | ✅ | automatic |
| Accessibility | ✅ | needs labels on custom cells (work item, not a blocker) |
| User-resizable columns | ⚠️ | widths can be set; native drag-resize must be confirmed visually in M1 |
| 200 workers scrolling | ⚠️ | expected fine; measure in M2 with the soft cap |
| App icon / default size | ✅ | icon file added by the build script |
| Relaunch shows the same view | ✅ | snapshot from persistence; no extra UI state |
| UI never reads SQLite or rules | ✅ | contract supports it |
| Target OS | ✅ | macOS 14+; building and verification are on the development Mac only (D-469) |

## Adjustments applied to the project

- Contract: `buildings` explicitly excludes houses and the main building.
- Contract: added optional `studyingSkill` and `earnedYesterday`.
- Contract: added an "allowed UI computations" section (formatting/sorting yes,
  rules no).
- Brief 04: no-Xcode build, verified constraints, split clock, skills sort
  key, popover/inspector guidance, column-resize check.

## Risks and mitigations

| Risk | Mitigation |
|------|------------|
| No SwiftUI Previews | Run the `.app` through `scripts/build-app.sh`; compare with the mockup |
| Visual behaviours unverified by compile | Confirm in M1 on the front-end Mac: tooltips, column drag, popover anchoring |
| Supported Macs might behave differently | Minimum target macOS 14; building and verification use the development Mac (D-469) |
| Table redraw cost at high population | No fixed population cap (D-335); use compact skill cells and measure performance |
| Skills column is wide and ambiguous | 3 chips + `…`; explicit sort key or no sort |
| macOS 14+ requirement excludes older Macs | This Mac is 26; if the app must run elsewhere, fall back to `ObservableObject` + List |
| `isStarving` could be recomputed in the UI | Contract states it is engine-computed; QA test T-08 guards it |

## Re-running the check

Recreate a small prototype (or use the real app) and run the two commands above
with a deployment target of macOS 14. For a full visual check, run the built `.app`
on the front-end Mac and compare against milestone M1. The pass condition is:
all four required tables render, a day advances with one snapshot, and no table
redraws every second. Building and verification use the development Mac (D-469).

**Contract v8 (D-417):** general and household risk steps and each household's
effective weighted risk are exposed by the engine. The original feasibility
check did not visually verify the controls; Xcode is not used (D-400).

## Contract v14 (daily table and detail data)

The v14 snapshot adds house cat names/counts, house occupied/empty durations,
daily resident yields, per-worker sales earnings and production, workplace
use-duration counters, coop egg counts, and each cat's assigned house. The App
formats these values in Dutch and English and distinguishes known zero from
unavailable history. These are snapshot projections; the UI still reads no
engine rules or persistence.

World-save additions are optional for backwards decoding. A legacy save does
not recover past seller earnings or non-market workplace-use history; those
values remain unavailable until tracking has a complete day. Existing persisted
house vacancy timestamps remain usable, while an occupied legacy house without
an assignment-start timestamp remains unavailable until its next known
vacancy-to-occupied transition. No first-run Xcode window or visual check was
performed as part of this contract revision.

| Detail requirement | v14 field(s) | Result |
|--------------------|--------------|--------|
| Cats assigned to each house | `AnimalView.homeID`, `HouseView.catNames` / `catCount` | ✅ exact world state |
| Yesterday/today worker sale earnings | `WorkerView.earnedYesterday` / `earnedToday` | ⚠️ exact only for tracked days; legacy sales are not reconstructible |
| House daily resource yield | `HouseView.collectedToday` | ⚠️ exact only for tracked days; not equivalent to current inventory |
| Workplace production and use duration | `BuildingView.producedToday`, active/idle day counters, `hasWorkedToday` | ⚠️ exact after a complete tracked day; legacy counters start unknown |
| Farm selection and stock | `BuildingView.farmType`, `farmStock`; `setFarmType(buildingID:type:)` | v20; presentation and editing require App integration |
| Outdoor chicken groups | `AnimalView.chickenGroupLeaderID` | v21; real group identity, laying-hen priority remains unavailable |
| House occupied/empty duration | `HouseView.occupiedDays` / `emptyDays` | ⚠️ uses persisted vacancy or tracked occupancy timestamps |
| Coop egg laying/incubation | `CoopView.eggsLaidToday` / `eggsIncubating` | ✅ current-day event history and broody-egg state |

GameCore/App SwiftPM verification and the App visual check remain separate; this
contract update does not claim that a running window was verified.
