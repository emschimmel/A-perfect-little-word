# Engine ↔ UI Data Contract

**Version 99 — in progress.** Owner: simulation developer. Consumers: front-end
and persistence. Changes are announced, never made silently; update this file
and bump the version first.

**v99 change (user request):** `WorkerView.constructionTargetName` identifies
the assigned construction project, including new buildings and house upgrades.
`WorkerView.craftingProduct` identifies the product assigned to a craft job.
Either is nil when unavailable or inapplicable; older snapshots may omit them.
LAN protocol 51 requires v99. Interactive and compatibility validation remain open.

**v98 change (D-944/D-946):** `HouseView.riskInfluence` includes the bounded
transfer from village to household while a resident has an active outgrown-work
mood reaction. Queen influence is unchanged. LAN protocol 50 requires v98.
Plan-interest selection remains unimplemented.

**v97 change (D-944):** Every `HouseView.riskInfluence` contains the exact
village, household and queen influence fractions, which sum to one. The
distribution reflects the house and village settings and queen strictness; it
does not yet drive gameplay decisions. Older snapshots may omit the field and
retain the v95 global `riskFormula`. LAN protocol 49 requires v97.

**v96 change (D-938–D-940):** `fair.admissionPrice`, `admissionPriceMinimum` and `admissionPriceMaximum` project the saved admission price and editable range. `parkVisitorsThisEdition` and `parkVisitorsTotal` count first admissions per person and fair day, including free admission but excluding staff on duty; nil means unknown history. A new complete edition starts at zero; legacy totals remain unknown. `fair.souvenirStallName` is the separately saved custom name, or nil for the localized default; naming does not change souvenir behavior. Earlier snapshots may omit these fields. LAN protocol and App/web adoption remain pending; protocol 47 has not been bumped.

**v95 change (D-931–D-937):** `fair.residentCount`, `fair.minimumResidents`, and `fair.daysUntilNextEdition` report eligibility and a countdown that skips declined years. `fair.parkVisitorsNow` and `fair.secondStallVisitorThreshold` describe current site occupancy; each `fair.foodStalls[]` has `isOpen`, and `fair.stallProducts[]` records the selected presentational product per side. A skipped year is not a fair week and has no edition start. Living residents and the queen project a non-nil mood. `queen.focus` saves `none`, `moreResidents`, `buildFarms`, or `learnMore`, but has no simulation effect yet. Top-level `riskFormula` exposes `generalWeight`, `householdWeight`, `queenWeight`, and `scale` from D-417. v95 requires these new snapshot fields; older snapshots remain readable with defaults/unknown values. LAN protocol 47 requires v95; v94 snapshots remain readable.

**v94 change (D-930):** `fair.souvenirSales.edition` optionally contains the
most recent edition's start day and sales by kind. It is absent before the first
edition or when an older save cannot reconstruct that edition. New editions
start at zero. Incomplete all-time sales remain unknown to consumers. LAN
The historical v94 contract was required by LAN protocol 46.

**v93 change (D-928/D-929):** `fair.stallNames` stores optional player names
for the west and east food stalls, including before the first edition.
`fair.souvenirSales` contains non-negative counts by souvenir kind and an
`allTimeKnown` flag. If false, counts cover only purchases recorded after
tracking began; earlier sales are unknown. Both objects are required in v93
and absent in older snapshots. Old world saves start incomplete tracking,
while new games start with complete zero counts. LAN protocol 45 requires v93.

**v92 change (D-893):** `WorkerView.isRouteDelayed` also suppresses
extrapolation when any member of a travelling fair group is delayed by a slip,
or an opt-in fair resident movement boundary could stop the journey within the
next minute. It may suppress interpolation conservatively before the resident
reaches the boundary. The field keeps its existing shape
and decoding; older snapshots remain readable. LAN protocol 44 requires v92
and rejects older peers during handshake. This constraint alone is not a
railway crossing grant.

**v91 change (D-921):** Every known fair food stall has a `staffing` wrapper.
Its `residentID` identifies the resident currently working there, or is nil
when the replacement is serving. `staffID` and `staffWages` remain the stable
replacement's identity and accumulated wages; resident wages go to their
household. Earlier snapshots may omit the wrapper. LAN peers require v91.

**v90 change (D-920):** `fair.residentRides` is required and contains `active`,
which is nil or the active solo resident ride's attraction, ordered rider IDs,
start minute and end minute. Earlier snapshots may omit the wrapper. The engine
owns admission, occupancy, timing and ride counts; the map presents the
projected riders and motion. LAN peers require v90; this is not railway
crossing permission.

**v89 change (D-896/D-918):** `fair.foodStalls` contains the two current
stalls' stable IDs, sides, replacement-attendant IDs, accumulated wages and
whether each attendant is present. It is empty before the first supported
edition and may be absent from older snapshots. A known stall's statistics
include zero sales in supported editions; older unknown counts are not
fabricated. Sales count portions actually served, including free food.
LAN peers require v89. Restaurant-worker assignment remains unimplemented.

**v88 change (D-888/D-916):** `WorkerView.fairSouvenir` is the kind of the
most recently purchased eligible souvenir carried by that living resident, or
nil when none is eligible. Eligibility lasts seven complete in-game days from
purchase and is calculated by GameCore. A child may carry an item bought by an
adult escort. Earlier snapshots may omit the field. LAN peers require v89.

**v87 change (D-914):** `fair.attractionNames` carries optional saved custom
names for the roller coaster and carousel. An unset name means the UI displays
its localized default; custom names are player-entered text and may duplicate
other names. Old world saves decode with both custom names unset, and snapshots
before v87 may omit the field. Version 87 requires the names object and valid
non-empty names within the existing name limit. LAN peers require v87.

**v86 change (D-868/D-876/D-877/D-879/D-896):** `fair.statistics` projects
actual ride starts by attraction for each recorded edition and cumulatively.
Counts include repeat starts and rides that are not completed. Historical ride
counts that cannot be assigned to a current attraction are `nil`, not
reassigned. Recorded food-stall portions are projected per stall and edition
and cumulatively. `foodSalesAvailable == false` means no food-sale data is
available, not zero sales. Older snapshots decode with `fair.statistics ==
nil`; v86 requires statistics aligned with the recorded edition start days.
The initial v86 projection did not add activities or stall definitions; v89
connects solo resident portions and adds known stalls with zero counts.

**v85 change (D-865/D-893/D-905, partial):** `fair.siteAvailability`
projects the current actual reservation check as `outsideFairWeek`,
`unavailable`, `obstructed`, or `reserved`. Only `reserved` contains `site`:
its grid `origin`, cell `width` and `depth`, and `coasterCenter` and
`carouselCenter`. The origin is the minimum x/y cell, with both dimensions
counted in grid cells. Obstructed and unavailable sites expose no geometry;
older snapshots decode the missing field as nil (unknown). Version 85 requires
the field and rejects inconsistent status, week, or geometry. Site reservation
does not imply an entrance, safe railway crossing, visitor access, playable
rides, or rendering. Site planning is saved per edition; older world saves are
reconciled by the engine. LAN peers need the same version; the existing App
guard has not been updated and LAN integration remains open.

**v84 change (D-866/D-898):** An active newspaper projects
`hasFairAdvertisement`, true when its publication day is in fair week and
false otherwise. It is required for v84 issues and absent in older snapshots.
The advertisement is informational and does not affect attendance. The
publication-day projection also keeps the issue consistent after midnight and
on legacy-save reconstruction. LAN peers require v84.

**v83 change (D-885–D-891, partial):** `fair.souvenirPrices` carries
`balloon`, `cuddlyToy` and `partyHat` prices in coins. Each is in 0–1,000;
v83 requires the price object, and older snapshots decode it as nil when
absent. GameCore changes one price immediately via
`setFairSouvenirPrice(_:for:)`; the year-round tab can edit prices, while
purchases and interactive validation are not yet implemented.
Older saved worlds retain their wallet and receive the configured initial
prices when these are absent. LAN peers must use the same snapshot version;
the App LAN version guard now requires v84.

**v82 change (D-865/D-873–D-875, D-872/D-899, partial; statistics superseded by v86):**
`WorkerView.knownFamilyHomeID` identifies the recorded birth or original
immigrant family home, or nil if unknown. This lets the house presentation
recognize a grown child there even without a parent present. `fair` projects the persistent
non-negative wallet, recorded edition start days in ascending order, whether
the current day is in fair week and whether the fair is open at the current
minute. It is present in v82 snapshots and nil in older snapshots. Older world
saves start with an empty wallet and no invented past editions; when loaded
during fair week the current edition is recorded. At v82, attendance, money
transfers, attractions, staffing and statistics were not implemented. LAN peers must use
the same snapshot version; the App LAN guard now requires v84.

**v81 change (D-899–D-902):** `WorkerView.knownParentIDs` contains known
parent IDs in ascending order, or nil if none are known. `knownSiblingID`
contains the existing recorded immigrant sibling, or nil. These fields do not
assert that other relationships are absent. `knownAdoptiveHomeID` is the most
recent recorded adoptive home, or nil if unknown; it identifies neither the
adoptive parents nor a biological relationship. `BirthBlocker.relatedPartner`
identifies an otherwise present male partner who is a known biological sibling. Older
snapshots decode without the new fields; LAN peers must use the same version.
Birth-event mother IDs and adoption-event homes are recovered when unambiguous.
Adoptive parents are not yet modeled, and old saves can lack family information.

**v80 change (D-672/D-871):** `ScavengerSearchItemState.buildingID` may identify
an accessible crafting workshop or gathering office as well as a house. These
workplace items use floor 0 and local interior x/z coordinates. The existing
optional fields and old saved positions remain compatible. Multiplayer peers
must use the same snapshot version. Interactive acceptance remains open.

**v78 change (D-829, partial):** The optional `hotel.remoteGuests` projection
contains stable visitor IDs, names, current hotel locations, bookings and
checkout state for visitors whose bookings are authoritative in this village.
Older snapshots and saves decode with an empty remote-guest list. Remote guest
state is ordered by stable visitor ID; multiplayer sleep readiness remains
transient and is not part of the save or snapshot contract.

**v77 change (D-820/D-821, partial):** `WorldSnapshot.trainStation` optionally
projects the permanent station's ID, position and house-style appearance.
`busService.stops` includes its regular route stop using the same stable ID.
Older snapshots decode without a station; old saved worlds receive one through
the GameCore migration. The App renders the station and names it in the visitor
bus route list; migration and route behavior are not fully test-verified, and
running-app verification remains open.

**v76 change (person mood indicator, proposed):** `WorkerView.mood` and
`QueenView.mood` optionally carry `MoodView` (`angry`, `neutral`, `happy`) for
display beside the person's name. Nil means unknown/not yet supplied; it is not
an inferred neutral state. Existing `queenGoodMood` remains compatible and only
projects the queen's known temporary good mood as `happy`. Resident mood rules
are undecided, so GameCore does not assign resident moods or change behavior.
Older snapshots decode with nil moods.

**v75 change (D-803/D-813, partial):** An active newspaper optionally projects
`advertisements`, ordered by source ID and product catalog order. Entries
contain the saved-at-publication source name, offer/request kind, tradeable
product, optional crafted subtype, amount and optional `isQueen` marker.
`foodAdvertisements` remains as a compatibility projection. The new list is
informational, not a reservation; physical collection/delivery now supports
household and queen goods. Older snapshots decode without the generic list.

**v74 change (D-800, partial):** A newspaper projects up to three suitable
saved `storyEvents` in chronological order. The existing `storyEvent` remains
the latest suitable event for older consumers. `storyEvents` is optional so
older snapshots decode unchanged; an empty array means no suitable events.

**v73 change (D-814/D-815, partial):** A newspaper optionally projects
`restaurantAdvertisements` in restaurant-ID order, containing IDs and names
saved at publication. Null denotes an older issue without recorded ads;
an empty array means no restaurants advertised. Dining decisions remain in
GameCore. Older snapshots decode without this field.

**v72 change (D-814, partial):** An active newspaper projects the next
seasonal feast day after publication as `upcomingFeastDay`. It is optional
for older snapshots and arithmetic overflow; it is derived from the issue's
publication day, so save/reload does not change it.

**v71 change (D-800–D-803, partial):** An active `newspaper` optionally
contains `foodAdvertisements`, ordered by household ID. Each entry records
the household ID and name at publication, offer/request kind and food amount.
An empty array means no food advertisements; null means that an older issue
did not record them. The information is frozen at publication and is not a
reservation or a completed gift. Gifts and non-food advertisements are not
implemented.

**v70 change (D-800–D-805, partial):** `newspaper` is null outside the
publication window; otherwise it contains `publicationDay` and an optional
structured `storyEvent` selected from suitable events in the preceding week.
Older snapshots decode without a newspaper. The advertisement and gift
projection is not implemented.

**v69 change (D-787):** `busService.stops` may also contain stops at plant
and animal farms. Existing stop fields and older snapshot decoding are unchanged.

**v68 change (D-786):** `busService.secondBus` optionally projects the second
vehicle's position, route, progress, step timings, wait and resident passenger
IDs. `VisitorBusAction.busIndex` identifies its vehicle; nil denotes the first
bus in older data. Older snapshots decode without a second bus.

**v67 change (D-783):** `busService.stops` may also contain market stops.
The existing stop fields and earlier snapshot decoding remain unchanged.

**v66 change (D-778):** `VisitorSkillView.currentXP` is a `Double` so saved
visitor progress can retain its exact fraction of the next level when the XP
curve changes. Earlier integer snapshot values remain decodable.

**v65 change (D-765–D-770):** `hotel` projects the saved hotel
site, entrance road, room rotation, optional booking with price and checkout,
visitor location and pending forced checkout. Older snapshots decode it as
absent. Deterministic migration is wired; if no safe site exists, loading is
refused without rewriting the original save. Walk presentation is integrated;
running-app verification remains open.

**v64 change:** `WorkerActivity.gatheringPlants` identifies workers gathering
wild edible plants, distinct from `.farming` at a farm. This remains farming
skill work and does not require a farm building; older `.farming` values decode
unchanged.

**v63 change (D-747–D-762):** `WorldSnapshot.feast` is optional and
present only during an active feast. It projects the feast day, ordinary
business/bus closure, queen/jester attendance, resident celebration and
jester cheer, the 07:00–22:00 decorations/music window, temporary stall IDs,
seller IDs, square/street positions, stock/price/proceeds, and individual
breakfast/dinner purchases with buyer, minute and food inventory. The saved
`World` owns this transaction state; older snapshots without `feast` decode
with `nil`. `FeastStallView.isFoodStall` distinguishes restaurant-employee food
stalls from goods stalls; `restaurantID` is present only for food stalls.
`FeastMealPurchaseView.buyerID` is a resident ID or the main-building ID for
the queen. `queenPosition` and `jesterPosition` identify their deterministic
feast-square positions. The queen buys remaining goods-stall offers at 22:00
using her ordinary market purchase behavior; individual food-stall meals are
settled at the existing breakfast/dinner points. This projection does not add
ordinary market or restaurant service on feast day.

**v62 change (D-740/D-742/D-743):** `squareFootpaths` lists reserved
pedestrian access cells, and `castleClearance` lists cells reserved around the
castle excluding its approach road, both in y/x order. New village squares and paths are
separate from vehicle roads; older snapshots may still contain square cells
in `roads` and decode with no footpaths or clearance cells. This describes the starter layout
only; square growth and relocation remain unfinished.

The current snapshot also exposes the existing partial restaurant projection:
`BuildingType.restaurant`, `WorkerActivity.restaurant`, and
`restaurantDinners` with `restaurantID`, `houseID`, `personIDs` and `terrace`.
An absent `restaurantDinners` decodes as an empty list. These fields do not
establish that restaurant travel, attendance, food transport or service is
complete. Restaurant stock, reservations, carriers, service and settlement
follow D-749–D-752; the current contract does not yet project the complete
service state.

**v60 change (D-728/D-738, in progress):** `BusServiceView.passengerIDs`
lists living resident IDs currently aboard, sorted by ID. An aboard worker has
no map position or `insideBuildingID`; the bus carries their visible figure.
Older snapshots may omit passenger IDs. Resident bus interruption and complete
travel integration are still in progress.

**v59 change (D-733/D-735):**
`Skill.cooking` adds Cooking to the v1 resident skills, overriding D-266's
eleven-skill limit. It uses existing school assignment, lesson XP, pencil and
level-cap rules. Older saved worlds and snapshots need no added skill entry:
the existing missing-skill handling applies. The visitor's six skills and the
immigrant starting-skill draw are unchanged. A school instruction can introduce
Cooking; automatic child assignment also considers unknown Cooking at level zero
under the existing D-427 study ordering and strictness rules. This contract
change did not decide restaurant behavior or home-cooking XP; the latter was
subsequently decided in D-736.

**v58 change (D-727/D-730–D-732, partial):** `VisitorAction.bus` records a
visitor's origin, destination, outdoor position and waiting, riding, arrival
or removed-stop phase. It is persisted with the world. Walk Around exposes
the route and visitor action; autonomous resident bus journeys remain open.

**v57 change (D-721, bus proposal; D-725/D-726, bus; D-729, partial):**
`WorldSnapshot.busService` projects the saved station, individual house and
school stops and the bus's current route, progress and stop wait. The field is
explicitly present but may be null if the service is unavailable; snapshots
before v57 decode a missing field as nil. Passenger journeys and Walk Around
boarding were outside this initial slice; see v58/v60 and the build plan for
later work. Existing saves receive a station and stops in
GameCore; App makes a backup before persisting the migrated world.
Migration must follow D-745: add only safe connected road tiles, never move
buildings or current journeys, and abort while preserving the original save if
safe connected stops cannot be created. Current implementation remains open.

**v56 change (D-687/D-699–D-706/D-708–D-711):** `CraftedProductSubtype`
identifies chairs, tables, cupboards, beds, planks, fireplaces, countertops,
fountains, buckets and bathtubs. `VisitorItem.craftedSubtype` and
`VisitorHouseStock.craftedAmounts` expose their identities and counts; absent
fields decode as unknown in older snapshots. The engine migrates saved,
category-identified stock deterministically without changing categories or
consuming gameplay randomness. Unidentified legacy goods remain unidentified.
The visitor workbench, chest, market and phone gift requests use these identities;
ordinary economy categories and their effects remain unchanged.

**v55 change (D-719/D-720, meadows):** `WorldSnapshot.meadows` exposes cosmetic meadows
and their horses; pre-v55 snapshots decode the absent field as an empty list.

**v54 change (D-687–D-692/D-707/D-712, partial):** `GatherableView.treeKind`
and `bearsFruit` expose the saved fruit-tree attributes; both are optional for
older snapshots and non-trees. `FoodKind.apple` and `.pear` represent whole
five-point fruit. `VisitorItem.foodPoints` records the point value of newly
created food items; an absent value preserves one point for old saved items.
Fruit-tree RNG and carried fruit are saved independently of gameplay RNG.
On loading food inventories, incomplete egg, apple and pear points become
bread without changing the total (D-697/D-713). Legacy one-point visitor items
are grouped in fives by kind, retaining the first ID, and remaining points
become bread; carried gifts and pending rewards follow the same rule.
Meals, market sales, gifts and food wages now preserve whole items. This
changes no snapshot fields or contract version; interactive acceptance of the
food presentation remains open.

**v53 change (D-298/D-705):** New visitor wood crafts above woodworking level
20 reserve one nail as well as wood. `VisitorCraftingQuote.requiredNails` exposes
that requirement; `VisitorCraftingAction.requiresNail` records whether a
new action reserved it. Nil on an already saved single-item action preserves
its original reservation and completion rules. Interrupting a new action
consumes both reserved inputs.

**v52 change (D-699/D-700/D-711, partial):** The saved
`VisitorCraftingProduct` additionally identifies furniture, fence, nails,
shovel, pencil, pickaxe, gun, bricks and grinding stone. The workbench offers
the established products for its building type and enforces their existing
skill thresholds. New actions still produce a single existing-category item;
the new specific subcategories and their migration are not implemented.

**v51 change (D-693–D-695):** `VisitorItemKind.wool` identifies wool in a
visitor backpack and in `VisitorHouseStock`. It is inventory-only, not a
tradeable luxury resource or a phone-request category. Sheep-farm output and
its remainder, stock, transit and household storage are saved in the World;
older saves decode the absent fields as zero. Other bycatch and whole-food
changes are not included in v51.

**v50 change (D-699/D-704/D-705/D-711, partial):** A new
`VisitorCraftingAction.durationMinutes` holds the fixed duration of a
single-item action. Visitor crafting quotes expose duration and reserved raw
material. Old continuous actions are settled under the old rules on load.
The existing three decoration products use single-item completion; the new
product subcategories are not implemented yet.

**v49 change (D-509/D-511/D-651–D-661/D-676/D-681–D-684):** Each
`CoopAnimalView` exposes its zero-based `nestBox` when assigned,
`layingDueMinute` and `layingVisitStartMinute` as absolute in-game minutes,
and `broodyEggCount` for eggs incubating under that hen. The last field is
provided for every animal in v49; older snapshots decode it as nil. These
fields project existing saved nest plans and egg assignments; they do not
change simulation rules. The coop interior uses the assigned nest and egg
counts, and recent collection events identify the actual villager and number
of eggs collected in the current snapshot update. The UI displays this event
as text; a 3D villager collection animation is not part of v49.

**v48 change (D-685):** `FoodKind` is a string enum with cases `milk`, `eggs`,
`chickenLegs`, `meat`, `cheese`, `lamb`, `bread`, `potato`, `corn` and
`vegetables`. `FoodAmount` contains one kind and a nonnegative quantity;
`FoodInventory.amounts` contains unique kinds in `FoodKind.allCases` order.
These types represent the presentation/storage subtypes of the one gameplay
resource `food`.
`VisitorHouseStock.foodInventory`, `BuildingView.farmFoodInventory`,
`MarketStallView.foodInventory` and `CoopView.foodInventory` expose the
subtype amounts; market stalls also provide `foodKind` when an offer has one
kind and `foodKind` is nil for a mixed offer. Each inventory total matches its
existing aggregate food quantity.
Older snapshots may omit these optional fields. Saved Worlds retain subtype
inventories and a separate composition RNG; older Worlds migrate
deterministically without consuming gameplay randomness. Food consumption and
all other rules still use the unchanged aggregate food totals.

**v47 change (D-509/D-511/D-651–D-661/D-676/D-681–D-684):**
`CoopAnimalView.isLaying` is true during a hen's 30-minute nest visit,
including when she is broody. It is supplied for every animal in v47
snapshots; older snapshots may omit it and decode it as nil. The exact-saved
World stores laying plans, visit starts, nest boxes, broody box assignments,
travelling and indoor groups, and group leaders. Older World JSON without
these optional fields remains decodable. Nest sharing and waiting use the
decided stable priorities; a new coop can receive future collection visits
on its creation day. Feeding and drinking are presentation-only.

**v46 change (D-522/D-646–D-650/D-657; partial):** Current snapshots
provide `WorkerView.isPregnant`, `BirthConsideration.reservedSlots`, and
`BirthConsideration.eligibleWomen`. Earlier snapshots may omit them and
decode them as nil. The first is false for living non-pregnant and deceased
residents; the others count living pregnant residents and all living,
non-pregnant adult women before household eligibility checks, respectively.
`freeSlots` excludes reserved places. The structured
`EventKind.pregnancyStarted` has normal default severity and records the
mother and house through the usual event facts. `World.Person.pregnancyBabySex`
is optional saved state selected at pregnancy start; old worlds without it
decode as nil. No valid legacy pregnancies exist. Pregnancy interaction
with work orders already active at midnight uses existing go-home settlement
where supported. If an order is already returning home, its remaining work is
cancelled and its existing return trip delivers carried goods on arrival
(D-679/D-684).

**v45 change (D-670/D-674):** `CoopView.foodStock` is the integer food
available in the coop chest; current snapshots provide it, while snapshots
before v45 may have nil. `WorldSnapshot.immigrationNextArrivalDay` is the
scheduled attempt's in-game day when immigration is enabled and nil when it is
disabled. Older snapshots leave the day unknown. A blocked site can postpone an
attempt, so the setting displays a planned time, not a guaranteed arrival.
The save remains the existing World, including its immigration schedule and
coop stock.

**v44 change (worker death display, user request 2026-12-19):**
`WorkerView.deathTime` is an optional `ResidentDeathTime` containing the
recorded event's `day` and `minuteOfDay` (0..<1440). It is nil for living
residents and when a deceased resident has no identifiable recorded death
event. The engine projects the existing `villagerDeath` event by subject ID
from the saved World history; it does not guess missing times or add a new
source of truth. This also recovers known event times from older saves.
Earlier snapshot JSON without the field decodes as nil. The workers tab shows
the recorded day and time, or unknown, and offers an initially-off session
toggle to hide deceased residents; sorting and simulation are unaffected.

**v43 change (D-662; partial):** `ScavengerSearchItemState.floor` is optional.
An item inside a house has its house ID in `buildingID`, a nonnegative `floor`,
and its local interior x/z coordinates in `position`. Outdoor items have a
nil building ID and floor and use world coordinates. Older saved items without
`floor` decode as nil. Interior presentation, collection and provisional
generation are connected. The complete placement, visibility and changing
village-boundary rules remain open.

**v42 change (user clarification 2026-12-19):** `scavengerHuntPendingRewards`
is an ordered, non-optional queue of earned rewards, independent of the daylight
quest projection and the setting. Each record contains the quest ID, kind,
quantity and reserved inventory items. Older snapshots decode it as empty;
older saved worlds without the field also have an empty queue. A successful
action records its reward and consumes its search object or ordinary action
once, but leaves the quest uncompleted and the reward out of the backpack.
After the two-second popup, the App acknowledges only the queue head; GameCore
then atomically crosses out that quest (if the original daily list still exists),
adds the reserved items to the backpack and removes the queue entry. The queue
survives save/reload, quit, daily reset and disabling the feature; after reload
the current popup restarts. A repeated or stale acknowledgement has no effect.
The inventory and queue are saved together in the existing exact World save.

**v41 change (D-627–D-641; partial):**
`WorldSnapshot.scavengerHunt` is null when the hunt is disabled, at night,
before that day's sunrise boundary, or for snapshots before v41. Otherwise it
contains the persisted day's `day`, quest records, search-item records, and
`generationBlockers`. Without a usable placement projection the sunrise path
can use non-search actions, or record a blocked empty day if those actions are
insufficient. Quest records
contain identity, kind, display/target references, completion and reward-granted
state. Search-item records contain identity, localization key, optional outdoor
position/interior building and collection state.

The saved `World` carries this daily state for exact saves. Earlier snapshots
decode with `scavengerHunt == nil`; older worlds have no hunt state and their
setting defaults off. v41 snapshots must contain the `scavengerHunt` key,
including explicit null when there is no daylight projection. At night the
snapshot omits the daily list while the exact-saved world retains it. The engine
targets ten quests with at most six find quests at 07:00, normally at least
three when placements permit. When generation is blocked and a usable projection
is installed later during daylight, it is retried. D-641 does not require formal
proof of scene completeness.
Click completion is typed; v42 changes when its selected reward is granted.
The App has provisional rendering, Walk hit testing, save and feedback wiring,
and six localized shape presentations; their placement visibility and
interactive verification remain open.
Collect quests identify a resource using `itemKind`; `targetID` can optionally
specify a source for older states. A successful matching gather records its
extra reward for v42 settlement. School-bell quests identify the school with
`targetID` and use `targetKey = "schoolBell"`; the App reports the completed
ring and the engine records 100 food once. Telephone calls, gifts, go-home
orders and outdoor chicken interactions use `targetID` and respectively
`targetKey` values `call`, `gift`, `goHome` and `animal`; gifts also specify
`itemKind`. A craft-first gift uses the same target key and item kind, with
`displayKey` set to `hunt.quest.makeAndGive` (D-642); the gift itself settles
the quest. The App reports completed calls and chicken interactions; gift
and go-home reward recording are part of the corresponding engine transaction.
Work instructions use `work:<task>:<workplaceID-or->:<studySkill-or->` as
`targetKey`, and identify the resident with `targetID`; successful ordered
outcomes record the reward together with the instruction. Farm presentation
animals use `farmAnimal:<type>:<slot>` with the farm ID as `targetID`. Slots
are the three existing rendered farm animals, not simulated individual IDs.
The transient projection is not saved. Existing saved objects can be collected
after reload through the normal Walk hit and reach checks.

**v40 change (D-632/D-634):** `WorkerView.skillProgress` is an array of
`SkillProgressView` values for the worker's known skills, in `Skill.allCases`
order. Each record has `skill: Skill`, `level: Int`, `currentXP: Double` and
`nextLevelXP: Int?`. Current XP includes fractional progress and carries over
when levelling up. The threshold is `90 + 10 × level` (D-778); at level 40,
`nextLevelXP` is nil and current XP is zero. Level-zero skills already present
in a save are included. UI can use `currentXP / Double(nextLevelXP)` for
uncapped bars and display capped skills separately.

The engine saves XP in `World`; a pre-XP world's stored D-259 school remainder
is projected and migrated as the same fraction of the current level threshold.
Older *snapshots* do not contain XP: when their `skillProgress` is absent, the
decoder synthesizes zero-XP entries from their known skill levels. These zeros
are fallback values, not recovered historical progress. New v40 snapshots
require the field, including an empty array for workers without skills.
The mock demonstrates fractional XP. Exact saves and progression still need
running-window and save/reload verification. In-progress legacy wood craft
with no product identity cannot reliably award recipe-specific XP; pre-XP
mid-activity saves cannot reconstruct all earlier work or market offers.

**v39 change (D-629, incomplete):** `WorldSnapshot.scavengerHuntEnabled` is
the saved-game setting; earlier snapshots and worlds default to false.
The setting can be enabled or disabled; enabling after sunrise waits until the
next sunrise. The v41 state projection carries saved daily state.

**Find-reward previews (D-635/D-636; no snapshot-shape change):**
`GameEngine.scavengerHuntEligibleFindRewards()` returns a typed result containing
the current visitor-skill-eligible valuable IDs in `VisitorItemKind.allCases`
order, or `.gameOver`, `.simulationFailed` or `.invalidSkillProgress`. The
preview does not advance RNG, select or grant an item, determine quantities,
or assert that a workbench exists. It does not enable the hunt. Selection must
sample uniformly from this full eligible subset at completion.
`ScavengerHuntRewardRules.gatheredFindRewardQuantity(for:)` independently
returns the four-source quantity for food, wood, iron or stone, and nil for a
crafted item; it neither grants the reward nor calculates crafted quantities.
`GameEngine.scavengerHuntFindRewardQuantity(for:)` is a read-only typed
quantity preview. It checks current visitor skill eligibility and uses a
fixed reference level-1 workbench and level-1 castle (D-636); no workbench or
materials are required. For crafted items, quantity is
`floor(batchOutput × 240 / 660)`, using exactly 4 in-game hours against the
660-minute batch. It does not select or grant rewards.

**Do-quest rule (D-637; no snapshot-shape change, partially implemented):** each quest
targets one specific action from the existing call, gift, resident instruction,
school-bell or animal-interaction families. Generate only targets currently
available, and count only successful completion, not selection or start.
Bell, call, gift, go-home, work-instruction, outdoor chicken and farm-scene
animal completions are connected. Target eligibility is sampled at sunrise
and can change later; this does not remove a quest.

**Search placement architecture (D-638–D-641; no snapshot-shape change):**
GameCore and App use the same pure outdoor Walk-map/reachability model. D-640
restricts outdoor Walk starts and hunt placements to the stable outdoor
component reachable from the village square while the drawbridge is closed;
the visitor spawns at the nearest valid position in that component to the
current viewport. Current outdoor placements exclude the castle island; house
interior locations are also generated, but their reach is not established by
the outdoor projection. Outdoor placements are checked against the projection's enumerated starts.
Pass-through scene geometry can be represented as placement-only exclusions
without treating it as a movement obstacle. Complete scene coverage and all
possible starts are not proven; D-641 permits practical placement anyway. The
`GameEngine.installOutdoorWalkMapForPlacement` API validates an explicitly
complete geometry/spawn set, and
`outdoorWalkSafePlacementCandidates` queries placements with clearance and
routes from every start. `installScavengerHuntPlacementMap` additionally
requires the closed-bridge/presentation validation and five distinct visible
types. The App instead installs a practical projection immediately before
07:00, falling back to the marker's footprint when the standard clearance
cannot place five. A daily seeded pool of up to 30 yields up to six potential
placements, with at most one outdoor item and one per interior floor in the current
selection; six compatible locations are not guaranteed. Fewer placements or no projection use other existing actions to
fill the list when possible. Without a projection, action reach is not
established. Overlarge projection grids are bounded around the village square.
Geometry is not persisted; actual visibility and reach need live checks.

**v38 change (D-631, visitor XP):** `WorldSnapshot.visitorSkills` contains six
`VisitorSkillView` records, in wood/iron/stone gathering then wood/iron/stone
working order. Each has `skill`, `level`, `currentXP` and `nextLevelXP` (nil
at level 40). The app displays these read-only in Player settings; the engine
owns progression. Each collected unit grants one gathering XP and each
produced crafted unit grants XP equal to its recipe's minimum skill. Level 0→1
needs 10 XP; thereafter level L needs 10 × L XP. Overflow carries, and level 40
is the cap (D-634).
Plant gathering has no corresponding visitor skill. Whole craft batches earn
XP as produced; partial output earns XP at settlement. XP and levels are saved
in `World`; pre-XP worlds start with zero XP, without retroactive awards.
Pre-v37 snapshots default to level 1, and v37 skill levels decode with zero XP.
Already accrued output in a pre-XP craft action is not credited again. A craft
uses the starting skill level saved with the action; older actions use level 1.
Skill gains during an action affect only the next workbench action (D-633);
the same action retains its starting skill until stopped.
Only the existing three decoration products are currently craftable by visitors.
This version does **not** implement the Speurtocht toggle, quests, placement,
completion or rewards.

**v37 change (D-629, superseded progression):** `visitorSkills` previously
contained six `SkillLevel` values. The unshipped provisional 1% skill-roll
implementation has been removed; D-631 supersedes it.

**v36 change (D-621):** `HouseView.visitorHouseStock` exposes identified
visitor-item quantities in stable `VisitorItemKind` order and the count of
unidentified goods. Nil means the stock is unavailable or unrepresentable; it
must not be treated as empty. Older snapshots may omit it. The engine validates
and performs transfers; the UI does not calculate household stock.
In v48, its optional `foodInventory` field describes the subtypes of the same
aggregate food quantity; nil still means unavailable or legacy, not empty.

**v35 change (D-619):** `HouseView.missingVisitorItemKinds` lists, in
`VisitorItemKind.allCases` order, kinds definitely absent from household stock.
It is required on v35 snapshots and nil on older snapshots. When legacy goods
lack product identities, specific unidentifiable goods are not claimed missing.
The field is derived, requires no save migration, and does not include items
still carried by residents. The UI intersects it with the visitor's backpack.

**Visitor commerce quantity implementation note:** The existing purchase and
gift APIs also accept a quantity or a list of item IDs. Each request applies
all units or none; existing one-unit APIs remain available. No snapshot or
saved-world fields change. Multi-unit controls and the recipient's thank-you
still need running-window acceptance.

**v34 change (divine building orders):** Resident instruction options may
use task `.builder`; `workplaceID` identifies the active construction project.
Optional `workplaceName`, `workplaceType` and `workplacePosition` identify
the site even when it is not in the snapshot. The `.teacher` and `.student`
tasks identify a school by `workplaceID`; student options carry the chosen
`studySkill` and its current `skillLevel`. An instruction result may report
`.residentDied` if immediate settlement causes the resident's death; the world
contains that outcome and no further work is assigned. Building orders and their
earned wage claims use optional saved world state. Unsupported interruption
states still fail atomically. Snapshot fields are unchanged.

**D-596 implementation note:** interrupted divine craft output is kept in an
optional Codable world field with its product identity until delivered. Older
saves omit it; no SQLite migration or snapshot-shape change is required.
Supported active craft orders can be replaced by craft, gathering or farm
orders, or interrupted by go-home; incompatible states still reject the
request. Running-window and save/reload verification remain open.

**D-586/D-594 implementation note:** supported active divine gathering orders
and ordinary gathering with collected output can also be replaced by gathering,
crafting or farm orders. Earned materials and daily skill attribution remain in
optional Codable world state until delivery or day-end settlement; older saves
omit the new material field. This
does not change the snapshot shape or require a SQLite migration. Runtime and
save/reload verification remain open.

**Market seller interruption note:** supported orders and go-home can interrupt
active sellers. Their carried goods and proceeds use optional Codable world
state until delivery; incompatible states reject the instruction. Older saves
omit this field. No snapshot or SQLite schema change is required. Runtime and
save/reload verification remain open.

**v33 change (D-589):** `HouseView.immigrantLanguage` is the household's
assigned language during its first 180 days after immigration and is nil
afterward. `WorkerView.conversationLanguage` is populated for the four original
immigrant residents during that same period; later-born and adopted residents
do not inherit it. The engine saves the language and arrival day in optional
Codable world fields; earlier saves decode with no immigrant language. No
SQLite schema migration is required.

**v32 change (partial home-order craft interruption):** A supported
`visitorSendResidentHome` may interrupt an unfinished craft. The preview and
execution return `VisitorOrderPlan.returnedRawInput` and `returnedNails`;
reservations are returned to the household, with no partial output. A missing,
inconsistent or overflowing reservation returns
`VisitorOrderError.invalidCraftReservation` without mutation. Finished craft
output in transit is preserved and delivered normally. No snapshot fields were
added. This does not complete the general resident work-order API: alternatives,
deferred orders and unsupported interruptions remain unimplemented.

**v31 change (partial resident work instructions):** The v30 gathering-order
API also supports interrupting a resident's gathering before any output was
earned, including travel to a workplace, exploration, or a target. Mid-edge
travel is reversed without losing progress; the abandoned target is not
collected. A redirect requiring a tool is rejected when the resident has
already passed that day's tool allocation, or when gathering would begin
immediately without a workplace-arrival allocation. Orders still reject
earned-output and other unsupported interruption states atomically. No snapshot
fields were added. Consumers must accept v31.

**v30 change (partial resident work instructions):** `visitorGatheringWorkPreview`
and `visitorGatheringWork` accept a resident ID and a
`ResidentGatheringInstruction` (wood, iron, stone, hunting, plants), returning
a typed plan or error. Successful orders replace idle work or interrupt an
unfinished craft, returning reserved input and nails under D-579. The normal
snapshot activity and route show the assigned work; no snapshot fields were
added. This is a deliberately incomplete API: impossible requests do **not**
yet select an autonomous alternative, late orders are **not** yet deferred,
and interruptions of other work types are rejected without mutation. The UI
must not present it as complete D-527–D-531/D-569–D-572 support. Previews do
not mutate state or advance the saved RNG. Consumers must accept version 30.

**v29 change (D-574):** `WorldSnapshot.visitorAction` exposes an optional,
saved visitor gathering or crafting action, including the remaining gathering
time or the selected craft and accrued work. Earlier snapshots decode it as
`nil`; active visitor actions are saved in `World`, so no SQLite migration is
required.

**v28 change (D-546/D-562–D-565):** `WorldSnapshot.immigrationEnabled` reports
whether this game's saved immigration schedule is active. It defaults to
`false` when decoding snapshots before v28. `EventKind.immigrationArrival`
records a family's arrival with its home and resident count. The save state is
stored in the Codable `World`; no SQLite schema migration is required.

**v27 change (D-550–D-552):** `CastleView` adds the carriage's current map
position, remaining route, route progress and per-edge travel times. The
position is the courtyard/main-building anchor when the carriage is home and
its current road cell while travelling. The fields are required for new v27
snapshots; earlier snapshots may omit them. Active trips loaded from older saves
remain walking trips and retain their saved state; newly planned trips use the
carriage. A carriage leg's route is saved so it is not replanned mid-leg.
The horse keeper works 07:00 inclusive until 19:00 exclusive (D-552).

**v26 change (D-550):** `CastleView.stable` exposes the castle stable, its three
identified horses and the horse groom. Each horse reports its home stall and
current location (`stable` or `carriage`); the first two are with the carriage
while the queen is away, and the third always stays in the stable. The keeper
has a stable/bedroom location and the staff-quarters room for the bedroom.
Stable data is required in v26 snapshots; earlier snapshots may omit it. The
stable shares the castle ID because it is part of the castle, while horse and
keeper IDs are allocated and saved in `World`. The snapshot projection is
deterministic and does not use randomness.

**v25 pregnancy draft warning:** An incomplete producer previously emitted v25
without the required `BirthConsideration.reservedSlots` and `eligibleWomen`
fields, so its snapshots did not round-trip. Producers before v46 left
those fields and `WorkerView.isPregnant` unknown. The decoder retains support
for complete v25-shaped snapshots and rejects incomplete v25 pregnancy payloads;
saved-world pregnancy data is preserved. See v46 for current behavior and
remaining work.

**v24 change (birth consideration, user request):** Each `HouseView` has
`birthConsideration: BirthConsideration?`, non-nil on every newly generated
snapshot; missing/null on v23 or earlier means unknown, not blocked. Version 24
and later reject a missing/null consideration. This is a **current-state
projection**, not a recorded decision, nor a prediction of the next midnight.
It is recomputed without random draws or saved-world changes. Events before the
next birth check, multiple women considered sequentially, and subsequent draws
can all change the outcome; game-over/failure also prevents normal advancement.

The UI reads `house.birthConsideration` directly, localizes the enum cases, and
updates from each snapshot. `freeSlots`, `adultWomen`, `hasAdultMale`, `children`,
`foodAvailable`, `foodRequired` and `riskEffect` describe living residents and
the current risk-adjusted food threshold (including the prospective child).
The effective risk displayed elsewhere is the weighted input; `riskEffect` is
the nonlinear value actually used for food tolerance and chance.
`scenarios` lists the persistent queen strictness first and, **only if** current
preliminary checks reach a queen decision and her current good mood permits
the existing temporary relaxation, the next less-strict outcome second. Each
scenario has `strictness`, `blockers`, and `chance`: `chance` is nil when blocked;
otherwise it is the existing conditional birth-roll probability per considered
woman, not a guarantee or a house-wide forecast. There is no separate money
minimum or birth charge. Money may nevertheless affect the existing queen
child-safety check indirectly as a destination tie-breaker.

Blocker values are `noAdultWoman`, `noSpace`, `noPartner`, `insufficientFood`,
`queenChildLimit`, and `queenChildSafety`. `noPartner` includes the condition
that a lone woman requires an actually extreme decision; the original preliminary
check also requires the persistent setting to be extreme. `queenChildSafety`
represents the engine's existing invested-child/destination test, not a generic
claim that every child is unsafe. More than one blocker can be shown; queen
outcomes describe alternatives, not another random roll to perform in the UI.
The current engine immediately creates the child at the check and does not
implement D-34's birth-day work restriction; this diagnostic does not add
pregnancy. Mock houses show blocked examples. Consumers must accept v24.

**v23 change (user request, building events):** Building event facts include
`buildingType`, whose text is the language-neutral `BuildingType.rawValue`.
This captures the type at the time of construction or collapse, including
houses and buildings subsequently removed or converted. Existing events may
lack this fact; their type is unknown unless the current entity still exists,
in which case the UI may identify it explicitly as the current type. No old
event is rewritten. The mock includes a completed farm event.

**v22 change (user decision, household dinner):** `WorkerView.dinnerLocation:
DinnerLocation?` is `.diningRoom`, `.garden`, or nil. Only a living resident
with a complete allocated dinner portion who is currently inside their assigned
home has a non-nil location, from 18:00 inclusive until 18:30 exclusive (D-166,
D-162). A fed resident still travelling retains their actual position and route;
they are not simultaneously placed at dinner. `insideBuildingID` and map
coordinates keep their existing meanings; the new field tells the house interior
where to render a diner. It does not change breakfast, queen meals, or food
allocation.

At 18:00 each occupied household saves one shared dinner choice. Rain, storm,
or temperature at or below 0 °C force `.diningRoom`; otherwise a separate
seeded stream selects between both locations. This stream does not consume
gameplay RNG. The saved world retains the day, choice and IDs allocated full
portions. Missing data in an older world or snapshot remains nil rather than
reconstructing a past meal; tracking starts at the next dinner. Absence of the
optional snapshot field is accepted, including for v22. Consumers must accept
schema version 22.

**v21 change (D-511):** `AnimalView.chickenGroupLeaderID` identifies the
leader of the actual outdoor foraging group; every member has the same ID.
It is nil for cats, mice, and older snapshots. The engine selects a rooster
first, otherwise a seed-selected hen, otherwise a chick. Laying-hen priority
is not yet available because D-509's laying visit is not implemented. This
projection does not consume gameplay randomness or change saved worlds.

**v20 change (D-506/D-507):** `BuildingView.farmType: FarmType?` and
`farmStock: Int?` identify a farm's specific type and ordinary food stock;
both are nil for other buildings and in older snapshot JSON. `FarmType` is a
string-backed Codable enum with cases `cows`, `chickens`, `pigs`, `goats`,
`sheep`, `grain`, `potatoes`, and `corn`. `GameEngine.setFarmType(buildingID:type:)`
returns false for an unknown or non-farm ID, game over, or simulation failure;
successful changes are free and preserve stock. The legacy `BuildingType`
changes between `farmAnimals` and `farmPlants` to match the selected type.
Saved-world migration selects a stable type within the old category without
consuming the gameplay RNG. Consumers must accept schema version 20.

**v19 change (D-446–D-448):** `WorldSnapshot.queenGoodMood` exposes the
engine's existing temporary jester-induced good mood, using the same expiry as
queen decisions. It does not consume randomness or change saved worlds.
Pre-v19 snapshots may omit it (nil means unknown); v19 and later require a
non-null boolean. The mock illustrates an active mood.

**v18 change (D-504):** `WorldSnapshot.villageName` exposes the world's
editable village name. `GameEngine.renameVillage(name:)` validates the existing
name policy. Pre-v18 snapshots decode a missing name as nil; v18 and later
require a non-null name. Saved worlds already contain the village name and
require no migration. The saved-game display name follows it on save.

**v17 change (map gatherables, D-62/D-392/D-393; explicitly approved):**
`WorldSnapshot.gatherables: [GatherableView]` contains every existing
`world.gatherables` object, including objects not yet discovered by any worker,
in ascending ID order. `GatherableView` has `id: ID`, `kind: GatherableKind`
and `position: GridPoint`; `GatherableKind` is a string-backed Codable enum with
cases `tree`, `iron`, `stone`, `wildAnimal`, `plant`. Positions are the exact
simulation grid positions (D-392), not generated or inferred by the UI. A
gatherable wild animal is separate from `animals` (cats, mice and foraging coop
birds); presentation-only wildlife is not included. Collection/removal and
replenishment are reflected in the next snapshot. No game rules, saved `World`
fields or old saves change. Pre-v17 JSON snapshots without `gatherables`
decode it as an empty array; this does not reconstruct missing historical
objects. For v17 and later, a missing or null `gatherables` field is a decoding
error (an explicitly empty array is valid). Other
legacy fields retain their existing decoding requirements. Mock data includes
all five kinds. Consumers must accept `schemaVersion` 17.

**v16 change (D-376, independent house skins):** `BuildingAppearance` adds
optional `houseSkinIndex` (0...5, standard plus five alternatives). It applies
only to houses; other buildings leave it nil. A missing value in an older save
or snapshot displays the previously selected house `layoutIndex` as its skin,
preserving its appearance. On the first layout or skin edit the engine stores
an explicit skin, so the two choices thereafter remain independent. Colour
edits preserve both choices. Appearance remains local to each game.

**v15 change (queen market travel, D-347/D-354/D-435–D-437):** `CastleView`
adds optional `queenPosition`, `queenRoute`, `queenRouteProgress` and
`queenRouteStepMinutes`, with the same interpolation semantics as worker
routes. Position is present only while the queen is outdoors; while she is at
a market `queenTargetBuildingID` identifies the market. The engine persists
her selected market, journey and visited markets; purchases are delivered to
the main building only on return. Older snapshot JSON decodes with nil fields.
Older saves without an itinerary do not reconstruct an unknown location;
previously purchased goods in transit are still delivered at their saved return
time, and actual tracking begins when the next market day is prepared.
The queen's castle room follows her persisted room schedule and meal/sleep
times. Implementation status is tracked separately in the build plan.

**v3 change (D-343):** `WorkerView.ageInDays` replaced by `age: Int?` where a
child's age is their highest skill level; adult age is not decided.

**v4 change (D-349):** added `WorkerView.isDead` so dead villagers remain
visible in the worker table with a died remark, no job, and non-editable name.

**v13 change (D-434, several markets):** `WorldSnapshot.market` is replaced by `markets: [MarketView]` (one entry per market building, ordered by building ID, each with its own 10 `stalls`). All markets trade; sellers use the market closest to their home. `market` remains only as a computed `markets.first` convenience. App must accept schemaVersion 13 and draw every market from its own `MarketView`.

**v14 change (daily detail data):**

- `WorkerView` adds `highestSkillLevel`, `earnedToday` and `productionToday`.
  Earnings are gross coins from that worker's actual sales only (there are no
  coin wages); `earnedYesterday` is the prior tracked day's gross sales.
- `HouseView` adds `catNames`/`catCount`, `occupiedDays`/`emptyDays`, and
  `collectedToday`. Cat names are ordered by cat ID. Daily yields aggregate
  residents' tracked collection and production; they are not current inventory.
- `BuildingView` adds completed `consecutiveIdleDays` and
  `consecutiveActiveDays`, `hasWorkedToday`, and `producedToday`. Only actual
  work counts; market use remains seller work, not buyer errands. Counters do
  not change collapse rules. Main-building/co-op duration is not applicable.
- `AnimalView.homeID` identifies the cat's assigned house. `CoopAnimalView.id`,
  `CoopView.eggsLaidToday`, and `eggsIncubating` expose existing animal IDs,
  today's recorded laying events, and current broody eggs.
- New persisted tracking fields are optional when decoding `World`, so older
  saves still load. Exact sales/production history is not reconstructed:
  snapshots stay unavailable for the untracked portion of a legacy save, then
  begin at the next tracked day boundary. Existing house vacancy timestamps
  remain usable; occupied durations of legacy houses without a start timestamp
  stay unavailable until their next known vacancy-to-occupied transition.
- Newly added snapshot fields are optional so older snapshot JSON can still be
  decoded. The v14 mock demonstrated these fields; the current mock produces
  schemaVersion 44.

**Sold-out stalls (D-465; no schema shape change):** `MarketStallView` no
longer identifies a seller once their offered goods are exhausted and they
leave; the offer remains in simulation state until proceeds settle at home.

**Treasury (D-468; no schema shape change):** `CastleRoomView.chestCount`
is two plus one per full 10,000 coins earned by the queen. Spending does not
reduce it and the queen's funds remain unlimited. The mock uses two base chests.

**v12 change (D-432/D-433, market stalls):** `MarketView` gains `stalls: [MarketStallView]` (always 10, ordered by `index`: 0...3 are priority places for food, wood, stone, iron — see `priorityKind` — and 4...9 are free). Each stall has `sellerID`, `item` and `price` (all nil when unused today). A priority place that no seller of its kind takes shows the other seller's goods; the App must draw stall occupancy from `stalls`, not from `workerIDs`/`prices`. The last market never collapses (D-432). In v12 only the first market traded; this limitation was superseded by v13 above.

**v11 change (D-428, animals):** new `WorldSnapshot.animals: [AnimalView]` (after
`coops`), sorted cats, mice, then coop birds, each by id. `AnimalView`: `id`,
`name: String?` (nil for mice), `kind: AnimalKind` (`cat`, `mouse`, `rooster`,
`hen`, `chick`), `position: GridPoint?` (current cell; equals `route[0]` when a
route exists), `route: [GridPoint]`, `routeProgress: Double` and
`routeStepMinutes: [Double]` with exactly the semantics and **the same
interpolation algorithm as the v9 worker fields**. Differences: animals get no
road speed bonus (steps are 1 or √2 house-widths × the base walking minutes;
mice use their own speed factor); cats and mice prefer cells next to houses or
buildings and other animals avoid them (`Balance.animalHouseSideWeight`, 50%
route cost outside the preferred zone, D-474). Cats and mice are always listed; chickens only while
foraging in daylight (inside the coop they are absent). A chicken move is a
one-step route `[from, to]` with progress 0 and a one-minute step. Derived data,
not saved. v10 JSON lacks `animals` (migration: empty array). D-427 behaviour
notes (no snapshot change): D-781 permits a newly adult child to take 100 food
when first moving out; movers take no money. Births and adoption
prefer the household with the most free slots; the brick learner is drawn anew
each day per household (several may study); an orphan chick stays at the
nearest hen group, even when it exceeds three, or joins an orphan group when
no hen exists (D-496); animal movement, timing and naming use their own stream
derived from (seed, day, minute, entity id) and never draw from the shared world
RNG; a skill tie in task choice is a seeded draw.

**v10 change (explicit castle):** `CastleView` gains `id: ID` (the main-building
entity ID; the same ID `GameEngine.renameBuilding(id:name:)` and the appearance
edits accept), `name: String` and `level: Int` (equals `QueenView.mainBuildingLevel`).
The main building is never in `WorldSnapshot.buildings` or `houses`; the App reads
everything about it from `snapshot.castle` and must not look at `engine.world.main`.
v9 JSON lacks the three fields.
`GameEngine.renameQueen(name:)` edits the existing queen name with the same
validation as other names; the updated name is reflected in `QueenView` and the
saved world. This action does not change the snapshot shape.

**v9 change (smooth walking):** `WorkerView` gains derived, unsaved fields
`routeProgress: Double` (0..<1, fraction of the first step `route[0]`→`route[1]`
already walked at the snapshot minute; 0 without a route),
`routeStepMinutes: [Double]` (in-game minutes each remaining step takes, road
steps ×0.75, diagonals ×√2; count = `route.count - 1`, empty without a route) and
`isRouteDelayed: Bool` (a winter slip pauses the journey; v92 also covers fair
resident boundary stops). Animals get the same fields in v11 (`AnimalView`). **Interpolation:** the drawn pose at
the snapshot is `route[0] + routeProgress × (route[1] − route[0])`. To animate
`m` in-game minutes later (`m` = elapsed real seconds × speed × 1440 / 300, at
most 1 until the next snapshot): start with `p = routeProgress`; for each step
`i` from 0, `need = (1 − p) × routeStepMinutes[i]`; if `m ≥ need` then
`m −= need`, `p = 0`, move to step `i+1`, else `p += m / routeStepMinutes[i]`
and stop; stop at the destination. Do not extrapolate when `isRouteDelayed` or
the route is empty; each new snapshot replaces the extrapolation. The App must
never derive wall-clock progress itself. v8 JSON lacks the fields (migration:
`routeProgress` 0, empty steps, `false`).

**D-426 (names, no schema change):** `World(seed:language:)` and
`GameEngine(seed:language:)` take `NameLanguage` (`.english` default, `.dutch`);
generated building names (names in `BuildingView.name`, `HouseView.name`) follow
that language and never change afterwards.

**D-494 (cat action, no schema change):** the App can query
`GameEngine.canAddCat(houseID:)` and request `addCat(houseID:)`. The engine
enforces eligibility, names and the per-house limit; the App refreshes the
snapshot, ingests emitted events and saves the changed world. Rejections are
reported to the player. A save failure is reported separately because the
in-memory cat has already been added.

**D-500 (cat edits, no schema change):** the App can request
`GameEngine.renameCat(id:name:)` and `removeCat(id:)`, and query
`canRemoveCat(id:)`. Cats are identified by their stable `AnimalView.id`;
the engine validates names and owns removal and subsequent stray assignment.
The App refreshes, ingests events, saves and reports failures.

**D-495 (coop actions, no schema change):** the App can query
`GameEngine.canAddCoopAnimal(coopID:animal:)`, `eligibleCoopMotherIDs(coopID:)`
and `canRemoveCoopAnimal(coopID:animalID:)`, then request `addCoopAnimal` or
`removeCoopAnimal`. A chick addition includes the chosen mother's ID. The
engine owns all eligibility and state changes; the App refreshes, ingests
events, saves, and reports rejections or a failed save.
`renameCoopAnimal(coopID:animalID:name:)` edits a bird's name under D-225
without changing its ID or historical event facts.

**D-499 (new coop action, no schema change):** the App requests
`GameEngine.addChickenCoop()`. The engine creates the free coop and its initial
animals using seeded placement, IDs and names. The App refreshes, ingests events,
saves, and reports rejection or a failed save.

**v8 change (D-417):** `WorldSnapshot.generalRiskLevel: Int` and
`HouseView.riskLevel: Int` are the saved settings (0–6), and
`HouseView.effectiveRisk: Double` is the weighted result including strictness.
Snapshot v7 JSON lacks these fields and needs migration. Older `World` saves
default missing settings to zero. `GameEngine.setGeneralRisk(_:)` and
`setHouseholdRisk(houseID:_:)` reject invalid inputs and return success.

**v7 change:** `CastleView.position: GridPoint` is the main-building grid
position. `WorkerView.route: [GridPoint]` contains the current grid cell followed
by all remaining route cells, including the destination; it is empty when there
is no journey or the worker is dead. Routes are ordered and may change as the
simulation chooses new journeys; sub-cell travel progress is added in v9. The UI must not infer the route itself. v6 JSON lacks these fields and
requires a separate migration.

**v6 change (D-406):** `WorldSnapshot.roads: [GridPoint]` and
`squareCells: [GridPoint]` expose the engine's grid road surface and central
square. Through v61 square cells are also included in roads; each array contains distinct
cells in ascending y, then ascending x order. Positions share the D-392 grid
(one house-width per cell, y downwards). Both arrays describe the current
world, not presentation-only mockup paths. Consumers must read the v6 fields;
v5 snapshot JSON does not contain them and requires separate migration.

**v5 change (D-399, DQ-20/DQ-21):** adds the fields the closed specs need.
The exact types live in
[`GameCore/Sources/GameCore/WorldSnapshot.swift`](../../GameCore/Sources/GameCore/WorldSnapshot.swift)
(typechecked; mock in `MockWorldSnapshot.swift`). The type listings below are the
v4 baseline; where they differ, the v5/v6/v7/v8 sections and that file win.

| Area | v5 addition | Decision |
|------|-------------|----------|
| Time/weather | `WorldSnapshot.season: SeasonView` (season, day in season, weather incl. snow/heatwave, temperature °C, slip chance, visual flags) | D-345, D-390 |
| Positions | `GridPoint` on workers, houses, buildings; `destination`, `insideBuildingID`; no routes | D-392, D-393 |
| Appearance | `BuildingAppearance` (wall colour, roof colour or nil, layout index) on houses, buildings, castle | D-376 |
| Castle | `castle: CastleView` (drawbridge, queen room/activity/target, rooms with staff and chest count, jester; v26 stable, horses and keeper; v27 carriage position and route) | D-367–D-375, D-550–D-552 |
| Queen | `QueenView.strictness: QueenStrictness` (7 named levels); `dailyBudget` removed; `GameController.setQueenStrictness` | D-398 |
| Market | `MarketView.prices: [ItemPrice]` (ResourceAmount shortcut removed), `isOpen`, `unusedDays` | D-31, D-388 |
| School | `school: SchoolView` (teachers, pupils, in session, playground) | D-394 |
| Coop | `coops: [CoopView]` with `CoopAnimalView`, eggs, broody days | D-395 |
| Worker | `playing`, `sleeping`, `collectingEggs` activities; `knownObjectCount`, `hasUmbrella`, `isTanned` | D-390, D-393–D-395 |
| Events | `EventKind` = full catalogue plus `slippedOnIce` and `feastStarted`; `message` replaced by `minuteOfDay`, `defaultSeverity`, `facts: [EventFact]`; `newEvents` + `latestEventID` in the snapshot (replaces the 200-event list); `GameController.events(matching:)` pages the full history | D-204–D-209, D-390, D-760 |

Event settings (language, per-type subscriptions and severity overrides,
filters) are local UI preferences, not part of the snapshot or the save
(D-205/D-207/D-213). Severity shown to the player is the override or
`defaultSeverity`. The UI renders and translates text from `kind` and `facts`.

This is the only interface between the simulation and the front-end. The UI reads
a `WorldSnapshot`; it never reads SQLite or calls engine rules. The persistence
layer reads/writes the engine's `World`, not the snapshot.

## Principles

1. Snapshots are **immutable value types**. The UI only reads them.
2. Snapshots contain **display-ready** values, but no formatting (formatting is
   the UI's job). Example: `skills` is a list of levels, not a string.
3. IDs are `Int64`, stable for the life of a worker/building/house, and unique
   across reloads.
4. Arrays have a stable, documented order (see each type) so the UI does not jump.
5. No SwiftUI, Foundation UI, or SQLite types cross the boundary.
6. A missing field is a request to the simulation developer — not a computation
   inside a view.

## Allowed UI computations

Presentation only:

- Formatting numbers, money, dates, plurals.
- Sorting and filtering visible rows.
- Summarising a list for display (e.g. "Wood 10 · Build 5 · +3 more").
- Colours, badges, icons, disabled states, tooltips.

Not allowed in the UI:

- Capacity formulas, food consumption, wages, prices, starvation or death checks.
- Deciding whether a worker may work or study.
- Reading or writing SQLite.
- Advancing the day.

If a value requires a rule, the engine computes it and the contract carries it
(e.g. `isStarving`, `activityText`).

## Types (draft)

```swift
import Foundation

public typealias ID = Int64

public enum Sex: String, Codable, Sendable, CaseIterable {
    case male, female
}

public enum WorkerKind: String, Codable, Sendable {
    case child, adult
}

public enum WorkerActivity: String, Codable, Sendable {
    case gatheringWood, gatheringIron, gatheringStone
    case craftingWood, craftingIron, craftingStone
    case building, upgrading
    case studying, teaching
    case trading, hunting, farming, gatheringPlants
    case buyingFood, idle, dead
}

public enum Skill: String, Codable, Sendable, CaseIterable {
    case woodWorking, ironWorking, stoneWorking, buildingEfficiency
    case woodGathering, ironGathering, stoneGathering
    case hunting, farming, trading, teaching
}

public struct SkillLevel: Codable, Hashable, Sendable, Identifiable {
    public var skill: Skill
    public var level: Int
    public var id: Skill { skill }
}

public enum ResourceKind: String, Codable, Sendable, CaseIterable {
    case wood, iron, stone, food, luxury
}

public struct ResourceAmount: Codable, Hashable, Sendable {
    public var resource: ResourceKind
    public var amount: Int
}

public enum BuildingType: String, Codable, Sendable, CaseIterable {
    case main, house, school
    case forge, stoneMasonry, woodWorker
    case farmPlants, farmAnimals
    case woodGathererOffice, ironGathererOffice, stoneGathererOffice, huntingOffice
    case market
}

public enum BuildingStatus: String, Codable, Sendable {
    case idle, active, upgrading, underConstruction
}

public enum EventKind: String, Codable, Sendable {
    case birth, death, skillLearned, upgradeStarted, upgradeCompleted
    case upgradeCancelled, buildingBuilt, buildingCollapsed
    case marketOpened, starvationWarning, queenPurchase, gameOver, feastStarted
}
```

### Worker

```swift
public struct WorkerView: Codable, Identifiable, Hashable, Sendable {
    public var id: ID
    public var name: String            // random initially; player may rename (D-58)
    public var sex: Sex
    public var kind: WorkerKind
    public var age: Int?               // child: highest skill level (D-343); adult age not decided
    public var isDead: Bool            // D-349: dead villagers stay visible, no job, name not editable
    public var deathTime: ResidentDeathTime? // recorded event day/time, nil when unknown or alive
    public var activity: WorkerActivity
    public var activityText: String     // legacy plain-text activity label
    public var skills: [SkillLevel]     // saved known skills, including possible level 0
    public var skillProgress: [SkillProgressView] // v40, known skills in Skill.allCases order
    public var homeID: ID?              // nil = homeless
    public var homeName: String?        // convenience for the table
    public var workplaceID: ID?         // nil = none
    public var workplaceName: String?   // convenience for the table
    public var constructionTargetName: String? // v99; assigned building project
    public var craftingProduct: VisitorItemKind? // v99; assigned craft product
    public var studyingSkill: Skill?    // suggested UI extra: current study target
    public var earnedYesterday: Int?    // suggested UI extra: coins earned
    public var dinnerLocation: DinnerLocation? // v22: currently present and fed at dinner
    public var mood: MoodView?           // v76; nil = unknown, never inferred by App
    public var knownParentIDs: [ID]?    // v81; sorted known parents, nil = unknown
    public var knownSiblingID: ID?      // v81; known immigrant sibling, nil = unknown
    public var knownFamilyHomeID: ID?   // v82; birth/immigrant family home, nil = unknown
    public var knownAdoptiveHomeID: ID? // v81; recorded adoptive home, nil = unknown
}

public enum DinnerLocation: String, Codable, Sendable {
    case diningRoom, garden
}
public enum MoodView: String, Codable, Hashable, Sendable {
    case angry, neutral, happy
}

public struct ResidentDeathTime: Codable, Hashable, Sendable {
    public var day: Int
    public var minuteOfDay: Int
}
```

### House

```swift
public struct HouseView: Codable, Identifiable, Hashable, Sendable {
    public var id: ID
    public var name: String
    public var level: Int
    public var capacity: Int            // resident slots allowed (finite, max 6 at max level; D-46)
    public var residentIDs: [ID]
    public var residentNames: [String]  // same order as residentIDs
    public var householdBudget: Int     // coins
    public var inventory: [ResourceAmount] // storage capacity is infinite (D-47)
    public var missingVisitorItemKinds: [VisitorItemKind]? // v35; nil = legacy unknown
    public var visitorHouseStock: VisitorHouseStock? // v36; nil = unavailable
    public var taxPerDay: Int
    public var isStarving: Bool         // at least one living resident has missed a meal
    public var birthConsideration: BirthConsideration? // v24; nil = legacy unknown
}

public struct BirthConsideration: Codable, Hashable, Sendable {
    public var freeSlots: Int
    public var adultWomen: Int
    public var hasAdultMale: Bool
    public var children: Int
    public var foodAvailable: Int
    public var foodRequired: Int
    public var riskEffect: Double
    public var scenarios: [BirthConsiderationScenario]
}
public struct BirthConsiderationScenario: Codable, Hashable, Sendable {
    public var strictness: QueenStrictness
    public var blockers: [BirthBlocker]
    public var chance: Double? // conditional per-woman roll; nil if blocked
}
public enum BirthBlocker: String, Codable, Hashable, Sendable {
    case noAdultWoman, allWomenPregnant, noSpace, noPartner, relatedPartner, insufficientFood, queenChildLimit, queenChildSafety
}
```

### Other building

```swift
public struct BuildingView: Codable, Identifiable, Hashable, Sendable {
    public var id: ID
    public var name: String?            // optional; houses/main have their own views
    public var type: BuildingType
    public var level: Int
    public var status: BuildingStatus
    public var assignedWorkerIDs: [ID]
    public var workerCapacity: Int
    public var upgradeProgress: Double? // 0...1, nil when not upgrading
    public var upgradeTargetLevel: Int? // nil when not upgrading
    public var farmType: FarmType?      // v20; nil for non-farms
    public var farmStock: Int?          // v20; ordinary food, nil for non-farms
    public var farmFoodInventory: FoodInventory? // v48; food subtypes, nil for non-farms/legacy
}
```

### Queen / main building

```swift
public struct QueenView: Codable, Hashable, Sendable {
    public var name: String             // random initially; player may rename (D-58)
    public var mood: MoodView?           // v76; nil = unknown; existing good mood maps to happy             // random initially; player may rename (D-58)
    public var mainBuildingLevel: Int
    public var moneySpentTotal: Int
    public var moneyEarnedTotal: Int
    public var spentToday: Int
    public var food: Int
}
```

### Market (optional until D-04/D-05 are decided)

```swift
public struct MarketView: Codable, Identifiable, Hashable, Sendable {
    public var id: ID
    public var buildingID: ID
    public var prices: [ResourceAmount] // reuse amount as price? see note below
    public var workerIDs: [ID]
    public var isOpen: Bool
    public var unusedDays: Int
    public var stalls: [MarketStallView] // v12
}
```

> v5: `prices` is `[ItemPrice]` (`item`, `price`); the `ResourceAmount` shortcut is removed.

### Events

```swift
public struct GameEventView: Codable, Identifiable, Hashable, Sendable {
    public var id: ID
    public var day: Int
    public var kind: EventKind
    public var message: String
}
```

### The snapshot

```swift
public struct TrainStationView: Codable, Hashable, Sendable {
    public var id: ID
    public var position: GridPoint
    public var appearance: BuildingAppearance
}
```

```swift
public struct WorldSnapshot: Codable, Sendable {
    public var schemaVersion: Int       // == 99 for newly produced snapshots
    public var queenGoodMood: Bool?     // nil only for legacy snapshots
    public var roads: [GridPoint]        // includes square; sorted y then x
    public var squareCells: [GridPoint] // sorted y then x
    public var squareFootpaths: [GridPoint] // reserved pedestrian access cells; sorted y then x
    public var castleClearance: [GridPoint] // reserved castle buffer, excluding roads; sorted y then x
    public var day: Int                 // starts at 1
    public var dayProgress: Double      // 0...1 within the current day
    public var isPaused: Bool
    public var speed: Double            // integer multiplier 1...60 (D-503)
    public var workers: [WorkerView]    // sorted by name, then id
    public var houses: [HouseView]      // sorted by name, then id
    public var buildings: [BuildingView]// workplaces only; excludes houses and main
    public var trainStation: TrainStationView? // v77; nil in legacy snapshots
    public var queen: QueenView
    public var markets: [MarketView]    // v13: one per market building, ordered by building ID; empty until the first market exists
    // `market` is a computed convenience (markets.first), not encoded
    public var animals: [AnimalView]    // v11; cats, mice, foraging chickens
    public var gatherables: [GatherableView] // v17; all kinds, ordered by ID
    public var busService: BusServiceView? // v57; nil for legacy/unavailable service
    public var restaurantDinners: [RestaurantDinnerView] // partial; absent decodes as []
    public var feast: FeastDayView?       // v63; nil outside an active feast and in legacy snapshots
    public var fair: FairView?            // v82; nil in older snapshots
    public var resourceTotals: [ResourceAmount] // whole village, glossary order
    public var events: [GameEventView]  // newest first, max 200
    public var isGameOver: Bool         // per D-18
    public var savedAt: Date?
}
```

## Controller (UI-facing)

```swift
@MainActor
public protocol GameController: AnyObject {
    var snapshot: WorldSnapshot { get }

    func pause()
    func resume()
    func setSpeed(_ multiplier: Double) // integer multiplier 1...60 (D-503)
}
```

The app layer (front-end) wraps this in `@Observable` (macOS 14+) or an
`ObservableObject` with `@Published` (older macOS). The engine's timer calls
`advanceDay()` and then publishes a new snapshot. The UI must never call
`advanceDay()` itself.

Until the engine exists, implement `MockGameController` against this protocol.

## Mapping to the four required tables

| Draft table | Snapshot source | Required columns |
|-------------|-----------------|------------------|
| Workers | `workers` | name, activity, sex, child/adult, skills, home, workplace |
| Houses | `houses` | name, level, capacity, household budget, inventories, resident names |
| Other buildings | `buildings` | type, level, assigned worker count (vs capacity) |
| Main building | `queen` | level, money spent, money earned |

## Change process

1. Propose the field and why a view needs it (front-end → simulation).
2. Update this file and bump `schemaVersion`.
3. Simulation adds it to the snapshot and the mock; persistence stores the
   underlying state if needed.
4. Front-end updates its mock, then the real screen.
5. QA re-runs the table checks.

Do not add fields that expose secrets of the engine (internal queues, raw
weightings). If the UI needs a number, the engine should compute it, not explain
it.
