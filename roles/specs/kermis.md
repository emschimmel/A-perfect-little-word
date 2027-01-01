# Kermis

Status: `Partly implemented` (D-865–D-870, D-873–D-898, D-905, D-914–D-933; D-931/D-932/D-933 implemented in GameCore). The spring calendar,
opening-state projection and persistent fair wallet are implemented. Calendar
values load from `Shared/Sources/Shared/Resources/game-config.yml`;
the currently bundled partial rule set applies only the fair values at startup.
Invalid fair timing stops the simulation and reports a configuration
error; its diagnostic is logged. The year-round tab displays the wallet, allows
inline editing of attraction names and the three saved souvenir prices, and
clearly marks unavailable statistics. Enter saves an edit; X, Escape or an
outside click cancels it, without a separate save button.
Price and attraction-name edits are saved before changing the live setting;
a failed save leaves the previous value in use.
The web tab also shows the fair cards and saves edits to stall names,
attraction names and souvenir prices before confirming them. Its countdown
and price bounds come from the server. Visitor counts after the first fair
remain unavailable until their counting rule is decided; the admission price
is displayed but cannot yet be changed.
Custom attraction names also appear on plaques facing the fair's central aisle;
unnamed rides do not receive an invented plaque name. A small boarding frame at
the coaster platform's aisle edge carries the plaque and gives the visitor a
clickable coaster target within reach of the boarding strip; boarding position
and reach checks are unchanged.
Interactive validation remains open. The terrain, attendance and rides remain
incomplete. A solo Walk visitor can request admission to a reserved site and
start either ride; payment and ride starts are saved before confirmation.
Decorative placements avoid the immediate approach outside the gate; this does
not establish a complete Walk route or a safe railway crossing.
In solo play, eligible residents can visit before or after dinner as a household group;
children travel with an adult, admission is settled on arrival, and souvenirs
are selected and purchased separately. Unaffordable admission skips a visit;
invalid household financial state encountered while evaluating admission stops
the simulation instead of silently discarding the choice. A household that
becomes available later in the evening can still make its daily choice if the
return fits before closing. A group can choose either food stall if that
stall's route permits the required meal and return times. Two replacement
attendants serve free portions at the stalls; each portion is counted and paid, with the queen covering
any shortfall. A portion served by 18:00 satisfies that resident's dinner once.
A trip with no surviving group members is cleared without stopping the simulation.
If a slip delays a group beyond closing, it returns without a late food sale;
its original site and return route remain available across the day boundary.
When a group's planned departure is due, it turns back instead of continuing
toward a stall or ride; a slip or stopped route can still delay its return.
After the parents die, a child is out of luck if no adult wants to accompany
them (D-923). If an escort dies on the way to, at, or returning from the fair,
surviving children go home alone (D-924/D-926).
Residents with a current restaurant staff assignment or stock commitment do
not leave as fair visitors; a household that could not yet choose can do so
once it becomes free. A completed gatherer's home-return handler does not
interrupt their fair visit.
A finished restaurant plan with no pending bookings or stock no longer keeps
its former employees away from visits or stall work; a plan for a removed
restaurant also does not block them. Existing stock commitments still do.
An admitted local Walk visitor can request a free portion at a staffed counter;
the portion and payment are saved before confirmation. Group journeys and their
return routes survive saving and reloading. Local resident and Walk visits
remain enabled in multiplayer, including while connections start or recover
(D-925). Trains and fair traffic are not yet coordinated; the user accepts this
temporary unsafe behaviour. GameCore also has an opt-in boundary for fair
resident journeys: it can stop new entry, let an occupant finish crossing and
retain a delayed return across midnight and reload. Reload closes the boundary.
Fair transactions stage an already-initialized engine without reopening the save,
so staging does not change an explicitly opened boundary.
An optional wider scope also stops ordinary resident journeys, including
restaurant guests, newspaper couriers, work orders and approaches to bus stops;
snapshot interpolation respects the same stop. It is not connected to the app
or trains and only considers grid-centre paths. When that wider boundary is
closed, GameCore can report resident grid centres and in-progress edges inside
it, or report an incomplete observation. Changing or removing that wider
boundary is refused while a resident occupies it or resident occupancy is
uncertain, even when it was open. A separate optional scope stops new cat,
mouse, chicken nest-journey and direct foraging-group movements at that
boundary while allowing an in-progress edge to finish. Its grid-centre and
in-progress-edge observation can reject boundary removal or narrowing when
occupied or uncertain. This does not cover every way animals are placed or
all visible body footprints. Neither observation is clearance for other
traffic; the queen, Walk visitors and vehicles are not protected and this
does not establish a safe railway crossing.
While a resident boundary is closed, an invalid boundary or malformed journey
index stops entry; malformed routes are not sliced or extrapolated in the
snapshot instead of implying clearance.
Resident checks can optionally expand the boundary by a caller-supplied
whole-grid envelope; the caller must certify that it covers each body and all
presentation and hidden-resident offsets. The envelope-aware report is
unavailable without that certification and rejects malformed journeys. This
optional mechanism is not connected to the app or a crossing clearance.
Remote admission receipts exist in GameCore, but
visits to another player's fair are not yet connected. GameCore can also record a
remote food portion or ride start against a previously admitted player and save
its request receipt; replay does not repeat the sale, wage or ride count. A
remote ride start also saves an exclusive reservation that blocks other
remote, local Walk and resident starts until its owner is explicitly released.
That reservation and the finished status survive reload; repeating a finished
release cannot free a newer reservation. A replayed start receipt records the
original outcome, not permission to board; the caller must separately check
that the reservation is still active, exclude a local Walk ride before
starting, verify the rider has left before release and persist each change.
This is not evidence of physical access or permission to cross. The host can
persist an authenticated finish request and replay its reply after reconnect,
including after a day change. The Walk client queues a durable finish when a
confirmed ride ends or needs recovery; the full network ride flow remains
disabled and unverified in live play. A host replays a ride-start confirmation
only while its matching reservation remains active; finished or legacy
receipts return an unavailable reply instead of granting a new ride. A source
that already saved the original start accepts a later unavailable reply
without changing that receipt. A rejected finish does not count as a
completed release and remains eligible for recovery after reconnection or the
next day change. The visiting world can also save
outgoing admission, food and ride requests and their matching replies, so
retries after reload retain the same request ID. LAN protocol 44 can retransmit
pending requests and recover previously saved successful receipts, saving
before sending, replying or acknowledging. Outgoing requests, ride-recovery
requests and incoming replies are staged before saving, so a failed save does
not modify the live outbox. Walk matches food replies separately from admission
and ride replies and allows only one outstanding food request in the scene.
Requests use the visited village's day, which may differ from the visitor's
own day; ride-finish recovery retains the destination day of the original start.
Walk also reports whether a remote admission succeeded or was rejected rather
than leaving its pending notice as the only feedback.
Admission and food requests now
have entrance/counter position checks, staged save-before-reply settlement,
durable rejections and a Walk response path. Local and remote ride-position
checks use the same boarding geometry;
the host can commit a checked ride start and exclusive reservation before
replying, but no remote boarding is enabled yet. Remote access remains disabled:
D-925 permits the temporary railway
exception only in the player's own village. Ride exclusivity and railway
safety across participants are not yet established. A request ID cannot be reused for a different
kind of fair action.
The LAN village layout does not currently include the reserved fair plot in
its bounds, so another village's placement may overlap it. Including the plot
also changes the layout when the fair appears or disappears; active train
journeys and reserved station positions must be coordinated before relying on
such a change.
GameCore has internal, saved group-arrival and souvenir-purchase settlement:
it checks actual presence, child escorts, household food reserves and fair
wallet overflow, and records the applicable mood and next-day bonus eligibility.
Admission and souvenir affordability use the existing risk-scaled one-day
food-money reserve, based on the last food price or the basic market price;
the food-price choice for that reserve remains an existing design TODO.
The child's school-learning bonus and the snapshot's seven-day souvenir
projection are connected to those records. Some other applicable work remains
unconnected. The adult bonus
is applied to ordinary gathering, crafting, farming, construction and teaching,
as well as divine gathering, crafting, farming and construction.
An interrupted completed builder day retains its earned bonus and fractional
construction credit.
Recorded lessons retain the teacher's earned fair bonus even if the teacher
dies before the lesson is settled.
Current souvenirs are also shown on awake residents in house, school, workplace
and market interiors, on miniature bus passengers on the map, and on the
outdoor residents in the simplified castle balcony view; these
presentations await interactive validation.
The web host also enables local resident trips and rides, including when
resuming a saved trip; the web frontend does not yet support Walk mode.
GameCore initializes and saves per-edition attraction and food-stall count
storage when its calendar reaches an edition. Older saves acquire empty counts
without inventing historical visits or sales.
Per-edition and cumulative ride-start counts are projected in the snapshot and
shown in the year-round tab; solo Walk ride starts are counted. Known stalls
show zero sales until a portion is actually served; older unknown data remains
unavailable, including a cumulative total when any edition lacks that stall's
sales count. Known stall statistics use the red and teal canopy colors shown
on the map; an older stall without a matching side is identified by its ID.
Solo residents can walk to a ride and, if there is enough time, start an
exclusive group ride. The configurable initial duration is 20 game minutes;
each actual rider start is counted. An adult with children uses the carousel;
a single adult may use either attraction. Residents may ride while Walk is
active, but wait while the visitor has reserved a ride; the visitor cannot
board while residents are riding (D-920/D-922). The map seats residents on
their ride anchors, follows the attraction's direction, and restores their
normal pose when they disembark or the scene changes.
In solo mode an available resident with restaurant experience can travel to a
stall after eating at home, without interrupting restaurant commitments or
leaving children without an adult. The resident enters free and their household
receives the per-portion wage; a replacement serves when they are absent (D-921).
Previous restaurant experience remains valid if that restaurant has closed.
Employees who become available later may still leave when a complete return
before closing is possible. Staff work does not prevent the rest of their
household from making its separate daily visit choice, provided children remain
supervised. A staff member can also leave after the children have departed with
their fair escort. Staff arrivals and departures are settled before customer
service in the same game minute.
During a fair week, new construction, immigrant roads and buildings, replenished
resources, and newly placed meadows, bus stations and hotels avoid the reserved
site and its existing obstacle margin. This reservation expires outside the fair
week; while the site is available, ordinary new walking routes go around the
fenced plot without cutting its corners. If an obstruction makes the site
unavailable, ordinary routes no longer avoid the absent fence; they avoid it
again as soon as the obstruction clears. A resident already inside can still
route out, but cannot re-enter on that route. The separate fair-group route uses the gate. Active resident
routes are also reserved through their return. Existing
obstructions still make the site unavailable rather than being
moved. A delayed group keeps its original site and return route reserved
across editions. A saved newer site that overlaps an unfinished older route
stays obstructed until that group has left.
New sites must have grid access to the village square and, when possible,
at least one occupied house connected to that square. If no occupied house is
connected, the fair can still serve Walk visitors; residents require their
own valid route. Existing saved sites are retained. Grid access alone does
not prove Walk-scene or railway-crossing safety.

## Latest decisions (D-931–D-933, D-942–D-943)

- **D-931:** A fair edition is decided at the start of fair week from the number of living adults and children. Fewer than the configured minimum skips the entire edition; the held/skipped choice and count are saved. A skipped week is not a fair week and the engine countdown advances to the next spring.
- **D-932:** Only the west stall serves by default. The east stall opens after site occupancy exceeds the configured threshold and stays open for that fair day; the saved opening day resets its state on subsequent days. Closed stalls cannot serve or pay staff.
- **D-933/D-942/D-943:** Each stall saves a presentational `FairFoodProduct` choice. A new game's initial products are chosen using its seed; existing games retain their saved choices, and older saves without products retain their legacy defaults. A player's choice persists and is not overwritten when a stall opens. The in-game stall display reflects its product. Choices do not alter meal value, demand, staffing, or free service. The second stall is not shown in the fair tab while it is closed; D-932 still controls when it opens.

## Goal

Once per game year, hold a one-week spring fair that does not overlap the
existing end-of-season feast (`feast.md`). Include a roller coaster that the
Walk visitor can physically reach and ride, a carousel, food stalls, and a
positive mood effect for residents who attend. The roller coaster, carousel and
food stalls are minimum required fair attractions from the user's clarification.

The existing season cycle has four 20-day seasons, so consecutive springs are
80 days apart. The fair recurs once per spring; this does not introduce a
separate general calendar rule.

## Decided requirements and proposals

| Topic | Requirement or recommendation | Status |
|---|---|---|
| Timing | Hold the fair on Spring Days 1–7 (Days 61–67 of each 80-day cycle), once per spring (D-873). This avoids the Spring Day 20 feast. | Required |
| Attractions | Include at least one roller coaster and one carousel. Both must be usable by the visitor in Walk mode (D-865/D-880). The player may set a saved custom name for each by clicking its name in the fair tab; otherwise show the localized default (D-914). | Required |
| Ride site | Place the temporary fair south of the train station, far enough south to leave the train tracks clear. Its size is at least six house-sized tiles. Where the active multiplayer railway intersects the access route, use a level crossing with barriers (D-905). | Required; exact dimensions, layout and implementation remain open |
| Walk mode | The visitor can reach and ride the coaster and carousel. Attractions are visible only during fair week. | Required; local boarding, pause and exit behavior are implemented but await interactive validation |
| Opening and admission | Open 16:00–22:00; everyone must be outside by 22:00. Admission is per person per day even for an hour; employees are exempt. Admission goes into the fair's wallet (D-868). The Walk visitor pays the same daily price as an external payment without a visitor wallet (D-878). The player can change the price in the fair tab (D-927). | Required; visit eligibility and the new price limits/timing remain open. Until implemented, the configured price is 100 coins. |
| Residents | Attendance is optional; work and school continue. Children have a stronger desire to attend and need at least one adult escort. Apply existing household effective-risk rules to admission affordability rather than a separate fair reserve (D-870). | Required; local group visits and escorts also run during multiplayer; cross-village visits remain open |
| Food | The fair has at least one food stall (D-927). The two current stalls have separately editable saved names; before their first edition they are shown as planned (D-928). Admission includes free food from the fair's unlimited supply. Restaurant employees can run food stalls and receive 10 coins per visitor served, paid from the fair's wallet (D-868); the queen covers a shortfall if it cannot pay an employee (D-869). Separate fair employees take over when restaurant employees are unavailable and receive the same payment (D-892/D-896). Food actually eaten at the fair before or at the 18:00 dinner can satisfy that dinner once; attendance alone does not (D-867/D-895). | Required; local service and restaurant-experienced resident staffing also run during multiplayer; remote service remains open |
| Wallet | The first fair starts with zero coins (D-874); the queen covers any shortfall paying employees (D-869). Money remaining after a fair stays in the wallet for the next fair (D-875). | Required |
| Bonuses | A child who attends gets 25% extra learning efficiency the following day; an adult who accompanies at least one child gets 10% extra work efficiency the following day. Repeated visits or accompanying multiple children do not stack the same bonus; both are additional to mood, skill and other bonuses (D-865/D-894). | Required; local attendance records eligibility, and school learning, ordinary productive work and divine gathering, farming, construction and crafting use the bonus. Other applicable work remains open |
| Souvenirs | Residents can visibly carry purchased souvenirs for seven in-game days after purchase, including in the village outside fair week (D-888). Souvenirs are acquired separately, subject to existing household risk rules (D-881). An adult escort may buy one for an accompanying child to carry (D-882); the buyer's household pays under its own risk rules (D-897). Sales revenue goes to the fair wallet (D-883). The initial assortment is balloons, cuddly toys and party hats (D-885), each initially priced at 10 coins; the player can set each type's price separately in the fair tab (D-886/D-887), from zero for a free souvenir up to 1,000 coins (D-889/D-890). Price changes apply immediately to new purchases (D-891). Count successful purchases per kind, including free ones; show the current or last edition and all-time counts separately, with unavailable history unknown (D-928/D-930). | Required; local resident purchases also run during multiplayer, including bus-passenger visuals awaiting interactive validation; cross-village purchases remain open |
| Mood | Fair attendance gives a positive mood until 22:00 on the next day; if the resident bought a souvenir, it lasts until 22:00 on the second day after the visit (D-915). | Required; connected to local resident arrivals and purchases |
| Newspaper | The weekly newspaper carries an advertisement during fair week (D-866). It is informational and adds no separate attendance modifier (D-898). | Required |
| Statistics | A separate fair tab shows visits per attraction, food stalls with individual sales counts, and the fair wallet balance (D-868). Visit and sales counts are available per edition and as totals across all editions (D-876). The tab is available year-round (D-877). Each person starting a ride counts once, including repeat rides and rides not completed (D-879). Each food portion served counts as one sale, including free portions (D-896). | Required |
| Future expansion | Using the fair budget for possible future improvements is an idea, inspired by OpenRCT2. | Not a decided upgrade or spending mechanic |
| Conflict | The fair never overlaps a seasonal feast. | Required |

## Remaining implementation choices and dependencies

Under D-893 the developer may resolve operational choices within the decided
requirements; consult the designer for genuine conflicts, not routine details.
The shared festival mood rules remain a separate unresolved dependency.

- The requested park visitor totals are not currently recorded. Decide whether
  park visitors means daily admissions or distinct people across days/editions;
  D-930 specifies the current/last edition and all-time display periods. The requested food
  stall proceeds need clarification because food is free (D-868/D-896):
  portions served are available, but are not revenue. Older souvenir sales are
  not invented; unavailable edition and all-time totals are shown as unknown.
- D-927 makes the admission price player-editable; minimum, maximum, whether
  free admission is allowed, and when changes take effect remain undecided.
  Until implemented the existing configured admission price remains in use.
- Establish access clear of tracks and verify both Walk-mode rides, including
  their boarding, pause and exit behavior, interactively.
- Extend visits, meal service and souvenir purchases to other players' fairs
  without bypassing escort or affordability rules. Admission and food request
  handling has position checks and durable settlement, but remains disabled
  pending the remote crossing and interactive LAN verification.
- Verify the connected local meal, staffing and souvenir flows interactively;
  any additional fair events remain to be detailed.
- Finish and verify remote visitor admission, ride exclusion and recovery
  across multiple Macs after the crossing is available.
- Detail the shared festival mood implementation and save/snapshot projection
  without inventing undecided mood rules.

## Railway crossing

The crossing is not implemented yet. D-925 temporarily permits local fair
traffic during multiplayer without train coordination; it does not remove the
requirement to implement the crossing. During an active multiplayer session,
both tracks must be clear before the barriers open. Close them for an
approaching train and make pedestrians wait; a pedestrian already on the
crossing must be able to leave, and a train must wait if necessary until the
crossing is clear (D-905). The completed crossing must not grant unsafe access
when train or connection status is uncertain. Account for multiple trains and participants, and prevent
crossing the active tracks at other points. Rails between stations appear only
in multiplayer (D-830); a solo game must retain access without requiring a
multiplayer connection. The map no longer animates an independent decorative
train; displayed travelling LAN trains follow participant presentations instead.
Fair-site emergency repositioning stays on the same side of the known track
corridor, with a margin for the visitor's collision radius. After a disconnect,
the last known layout is used only for this exclusion, not as evidence that the
tracks are clear.

Train-start registration is invalidated before a train appears or moves.
Stopped-train diagnostics can compare multiple held trains in the crossing's
coordinate frame. Under an active hold, a participant with no local train and
no train presentation explicitly reports that absence; old idle, stale or
incomplete reports remain uncertain. This is train-only evidence: it does not
release a train, establish pedestrian clearance or grant access.
Later invalid train presentations or updates that contradict a held or absent
report invalidate the stop round; a held train's travel phase must agree with
its reported destination as well as its position. Queue changes also invalidate
earlier clear reports. Delayed updates can therefore invalidate a round
conservatively; they never release the train hold. An invalid local presentation
also invalidates local registration and stop evidence. Without a registration
message to relay the invalidation, the host detects a client-side failure by
the stop heartbeat timeout, not immediately.

Engine groundwork, not a safe crossing: the opt-in movement boundary can also
cover the two village buses (`includesBuses`). A parked bus then does not
start a round whose planned grid-centre route touches the rectangle, and
`fairBusBoundaryCommitments()` reports buses inside it or whose remaining saved
round still touches it. A bus already on a round is observed, not stopped.
Likewise `includesQueen` covers the queen's royal market trips and visits
(carriage or on foot): a trip whose possible grid-centre path (outward, every
possible next market, and home) touches the rectangle is cancelled for that day
at its start instead of starting, and a cancelled market trip is not re-planned
while the closed boundary stays. A trip under way is observed, not stopped;
`fairQueenBoundaryCommitments()` checks the current and possible remaining
paths, including an early return from any point of a walking visit and
subsequent walking market legs. It returns nil for invalid journey state,
when a path cannot be established or on a feast day.
Market trips by carriage also remain uncertain and cannot start under the
closed queen boundary: their later legs can start at road access points whose
routes have not yet been established.
Visitors, other vehicles, bodies and train state remain uncovered, so this is
no clearance (D-905, D-925).

## Inspiration and boundaries

OpenRCT2's ride-rating documentation describes excitement as affected by nearby
track, paths, scenery and water. This is useful inspiration for making the ride
feel integrated with its surroundings, not a rule or formula to import into
this village simulation:
[OpenRCT2 ride-rating calculation](https://github.com/OpenRCT2/OpenRCT2/wiki/Ride-rating-calculation).

Context7 also surfaced these useful, optional design ideas:

- OpenRCT2 distinguishes food, drinks and souvenirs at stalls and gives guests
  reactions to whether a purchase feels like good or poor value. A small fair
  could have one familiar food stall and, if desired, a separate drink or
  souvenir stall. Showing a resident carrying a bought souvenir is a natural
  visual payoff; any pricing or mood effects need their own decisions. See
  [shop item definitions](https://github.com/OpenRCT2/OpenRCT2/blob/develop/src/openrct2/ride/ShopItem.h).
- Guests seeking food or drink head toward a suitable nearby stall. This
  suggests making the fair's food stalls easy to find and reachable from the
  rides, without adding a new resident hunger-seeking rule. See
  [guest behavior](https://github.com/OpenRCT2/OpenRCT2/blob/develop/src/openrct2/entity/Guest.cpp).
- Queue paths, path-facing stalls, decorations and nearby scenery can make the
  fair feel cohesive. These are presentation/layout ideas, not a request to
  implement OpenRCT2 queues, ratings or park-management simulation. See
  [OpenRCT2 feature notes](https://github.com/OpenRCT2/OpenRCT2/wiki/Changes-to-original-game).

Do not import OpenRCT2 code, assets, formulas, guest needs, or economy rules.
The proposed kermis should reuse this game's own feast, Walk, mood and food
rules while preserving the decided requirements and their dependencies.

The feature remains local and snapshot-driven. No OpenRCT2 code, assets,
formulas, or external runtime services are required.

## Acceptance scenarios after decisions

| ID | Scenario | Expected result |
|---|---|---|
| K-01 | Advance through one complete game year | Exactly one seven-day spring fair occurs, with no overlap with the seasonal feast |
| K-02 | Visit the fair in Walk mode | Visitor can reach and ride the coaster and carousel without teleporting; food stalls are present |
| K-03 | Enter Walk mode outside fair week | Temporary fair attractions are not visible |
| K-04 | Residents attend | Attendance is optional, work and school continue, children have adult accompaniment and admission follows the decided price and exemptions |
| K-05 | Resident attends versus does not attend | Only qualifying attendance grants the approved positive mood effect |
| K-06 | An admitted visitor eats at a fair food stall | Food is free to the visitor, supplied by the fair, and the employee receives 10 coins for that visitor |
| K-07 | Save and reload during fair week | Fair timing, transactions and any active Walk ride restore according to the approved persistence rules |
| K-08 | A resident receives a purchased souvenir | The carrying visual can appear for seven in-game days after purchase, including within the village and outside fair week |
| K-09 | Weekly newspaper is published during fair week | The issue contains a fair advertisement on the existing publication schedule |
| K-10 | A child attends with an adult escort | The child and escort receive their respective additional learning and work bonuses the following day |
| K-11 | A resident eats at the fair | The food may replace that resident's mandatory meal; attendance without eating does not |
| K-12 | A guest pays admission and an employee serves food | Admission is credited to the fair wallet and the employee's payment comes from that wallet |
| K-13 | Open the fair statistics tab | Each attraction's visit count, each visible food stall's sales count and the wallet balance are shown |
| K-14 | The fair wallet cannot fully pay an employee | The queen covers the shortfall so the employee can be paid |
| K-15 | A household considers admission | Affordability uses its existing effective risk without adding or changing risk settings |
| K-16 | The first fair starts | Its wallet contains zero coins before the first transaction |
| K-17 | A fair ends with money remaining in its wallet | The balance persists until the next fair |
| K-18 | Several fair editions have recorded attraction visits and food-stall sales | The tab shows the counts per edition and the totals over all editions |
| K-19 | Open the fair statistics tab outside fair week | The tab, past counts and current wallet balance remain available |
| K-20 | The Walk visitor enters and re-enters the fair on the same day | The fair receives 100 coins once for that day as an external payment, without requiring or debiting a visitor wallet |
| K-21 | A person starts a ride, including a repeat or subsequently interrupted ride | Add one visit to that attraction's edition and overall totals |
| K-22 | A resident considers a souvenir | The souvenir is a separate purchase and affordability follows existing household risk rules |
| K-23 | An adult escort buys a souvenir for an accompanying child | The child can visibly carry it |
| K-24 | A souvenir is purchased | Its sale revenue is credited to the fair wallet |
| K-25 | The first fair's souvenirs are offered | Each initially costs 10 coins; each type's price is independently adjustable in the fair tab |
| K-26 | Inspect the first fair's souvenir assortment | Balloons, cuddly toys and party hats are available |
| K-27 | Set a souvenir's price to zero in the fair tab | That type of souvenir is free |
| K-28 | Set a souvenir price in the fair tab | The permitted price range is 0–1,000 coins per item |
| K-29 | Change a souvenir price during the fair | The new price applies immediately to new purchases and does not change completed purchases |
| K-30 | No restaurant employee is available for a food stall | Separate fair employees take over staffing |
| K-31 | A free food portion is served by a replacement employee | The stall records one sale and the employee is paid 10 coins, with any shortfall covered by the queen |
| K-32 | A visitor attends repeatedly or an adult escorts multiple children on one day | Each eligible person gets their applicable next-day bonus once, without stacking repeated visits or escorts |
| K-33 | A fair advertisement is read | It informs readers without adding a separate attendance modifier |
| K-34 | A train approaches the fair crossing | Both barriers close before it reaches the crossing; pedestrians wait and a pedestrian already on the crossing can leave safely |
| K-35 | The last approaching train has passed and the tracks are clear | Both barriers reopen; multiple trains cannot cause premature opening |
| K-36 | Train or participant status becomes uncertain | No unsafe crossing is granted; disconnection and reconnection do not strand a pedestrian on the tracks |
| K-37 | A visitor walks to the fair in a solo game | The route remains accessible without multiplayer rails or a network connection |
| K-38 | Rename each fair attraction, save, and reload | Each custom name persists independently, appears in its statistics and on its plaque; unset names use the localized defaults in statistics, have no custom-name plaque, and names may duplicate |
| K-39 | A remote ride or admission reply arrives alongside other fair replies | The pending action receives its own reply; unrelated or late replies do not replace it or leave the visitor waiting |
| K-40 | Saving remote admission or a food portion fails after the request is checked | No admission, sale, wage or wallet change is retained; after storage recovers, retrying the request settles it once |
| K-41 | A remote ride finish is rejected or still awaiting a reply at a day change | Recovery retries without treating the ride as released or creating multiple pending finishes |
| K-42 | Saving an outgoing fair request or its reply fails | The live outbox remains unchanged; after storage recovers, the request or reply can be retried safely |
| K-43 | A remote fair food request completes | Walk reports the matching served or rejected result without overwriting admission or ride replies; another food request waits for the pending reply |
| K-44 | A remote admission request completes | Walk reports acceptance or rejection; a stale position or blocked entrance does not silently admit the visitor, and repeated clicks do not create another request |
| K-45 | An escort dies on the way to, at, or returning from the fair, then the game reloads | The child goes home alone without stopping the simulation |
| K-46 | The second stall is closed, then opens after the visitor threshold | Its tab card is absent while closed and appears when open; its chosen product remains unchanged |
| K-47 | Choose each food-stall product, save and reload | App and web stall scenery show the selected product; the choice persists and food service remains unchanged |
