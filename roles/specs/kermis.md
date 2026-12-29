# Kermis

Status: `Partly implemented` (D-865–D-870, D-873–D-898, D-905, D-914/D-915). The spring calendar,
opening-state projection and persistent fair wallet are implemented. Calendar
values load from `Shared/Sources/Shared/Resources/game-config.yml`;
the currently bundled partial rule set applies only the fair values at startup.
Invalid fair timing stops the simulation and reports a configuration
error; its diagnostic is logged. The year-round tab displays the wallet, allows
inline editing of attraction names and the three saved souvenir prices, and
clearly marks unavailable statistics.
Interactive validation remains open. The terrain, attendance and rides remain
incomplete. A solo Walk visitor can request admission to a reserved site and
start either ride; payment and ride starts are saved before confirmation.
Resident visits and food service are not connected. Remote admission receipts
exist in GameCore, but multiplayer access remains closed until the railway and
recovery protocol are safe. Remaining implementation choices and dependencies
are listed separately.
GameCore initializes and saves per-edition attraction and food-stall count
storage when its calendar reaches an edition. Older saves acquire empty counts
without inventing historical visits or sales.
Per-edition and cumulative ride-start counts are projected in the snapshot and
shown in the year-round tab; solo Walk ride starts are counted. Food-stall sales
remain unavailable until food service is connected.
During a fair week, new construction, immigrant roads and buildings, replenished
resources, and newly placed meadows, bus stations and hotels avoid the reserved
site and its existing obstacle margin. This reservation expires outside the fair
week; existing obstructions still make the site unavailable rather than being
moved.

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
| Walk mode | The visitor can reach and ride the coaster and carousel. Attractions are visible only during fair week. | Required; ride timing, pause and exit behavior remain open |
| Opening and admission | Open 16:00–22:00; everyone must be outside by 22:00. Admission is 100 coins per person per day even for an hour; employees are exempt. Admission goes into the fair's wallet (D-868). The Walk visitor also pays 100 coins per day as an external payment without a visitor wallet (D-878). | Required; visit eligibility remains open |
| Residents | Attendance is optional; work and school continue. Children have a stronger desire to attend and need at least one adult escort. Apply existing household effective-risk rules to admission affordability rather than a separate fair reserve (D-870). | Required; escort and attendance selection remain open |
| Food | Admission includes free food from the fair's unlimited supply. Restaurant employees can run food stalls and receive 10 coins per visitor served, paid from the fair's wallet (D-868); the queen covers a shortfall if it cannot pay an employee (D-869). Separate fair employees take over when restaurant employees are unavailable and receive the same payment (D-892/D-896). Food actually eaten at the fair before or at the 18:00 dinner can satisfy that dinner once; attendance alone does not (D-867/D-895). | Required; detailed staffing and meal settlement integration remain open |
| Wallet | The first fair starts with zero coins (D-874); the queen covers any shortfall paying employees (D-869). Money remaining after a fair stays in the wallet for the next fair (D-875). | Required |
| Bonuses | A child who attends gets 25% extra learning efficiency the following day; an adult who accompanies at least one child gets 10% extra work efficiency the following day. Repeated visits or accompanying multiple children do not stack the same bonus; both are additional to mood, skill and other bonuses (D-865/D-894). | Required; qualifying attendance remains open |
| Souvenirs | Residents can visibly carry purchased souvenirs for seven in-game days after purchase, including in the village outside fair week (D-888). Souvenirs are acquired separately, subject to existing household risk rules (D-881). An adult escort may buy one for an accompanying child to carry (D-882); the buyer's household pays under its own risk rules (D-897). Sales revenue goes to the fair wallet (D-883). The initial assortment is balloons, cuddly toys and party hats (D-885), each initially priced at 10 coins; the player can set each type's price separately in the fair tab (D-886/D-887), from zero for a free souvenir up to 1,000 coins (D-889/D-890). Price changes apply immediately to new purchases (D-891). | Required; selection remains open |
| Mood | Fair attendance gives a positive mood until 22:00 on the next day; if the resident bought a souvenir, it lasts until 22:00 on the second day after the visit (D-915). | Required; resident attendance, purchases and the remaining shared mood details are not yet connected |
| Newspaper | The weekly newspaper carries an advertisement during fair week (D-866). It is informational and adds no separate attendance modifier (D-898). | Required |
| Statistics | A separate fair tab shows visits per attraction, food stalls with individual sales counts, and the fair wallet balance (D-868). Visit and sales counts are available per edition and as totals across all editions (D-876). The tab is available year-round (D-877). Each person starting a ride counts once, including repeat rides and rides not completed (D-879). Each food portion served counts as one sale, including free portions (D-896). | Required |
| Future expansion | Using the fair budget for possible future improvements is an idea, inspired by OpenRCT2. | Not a decided upgrade or spending mechanic |
| Conflict | The fair never overlaps a seasonal feast. | Required |

## Remaining implementation choices and dependencies

Under D-893 the developer may resolve operational choices within the decided
requirements; consult the designer for genuine conflicts, not routine details.
The shared festival mood rules remain a separate unresolved dependency.

- Establish exact safe site dimensions and access clear of tracks, plus the
  coaster's Walk-mode ride interaction and pause/exit behavior.
- Use the existing effective-risk rules for affordability; implement visit and
  escort selection and account for qualifying visits and next-day bonuses.
- Integrate fair meal settlement with the existing meal flow without counting
  an obligation twice.
- Detail staffing and souvenir selection, and any fair events.
- Connect visitor admission to validated entrance and durable LAN request
  handling. GameCore retains successful request receipts and rejects stale
  unprocessed requests; the LAN integration must persist those receipts before
  responding and recover pending requests after reconnect.
- Detail the shared festival mood implementation and save/snapshot projection
  without inventing undecided mood rules.

## Railway crossing

The crossing is not implemented yet. During an active multiplayer session,
both tracks must be clear before the barriers open. Close them for an
approaching train and make pedestrians wait; a pedestrian already on the
crossing must be able to leave, and a train must wait if necessary until the
crossing is clear (D-905). Do not grant unsafe access when train or connection
status is uncertain. Account for multiple trains and participants, and prevent
crossing the active tracks at other points. Rails between stations appear only
in multiplayer (D-830); a solo game must retain access without requiring a
multiplayer connection.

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
| K-13 | Open the fair statistics tab | Each attraction's visit count, each food stall's sales count and the wallet balance are shown |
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
| K-38 | Rename each fair attraction, save, and reload | Each custom name persists independently and appears in its statistics; unset names use the localized defaults and names may duplicate |
