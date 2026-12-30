# Castle and court

Status: `Decided` 2026-12-07 by D-343, D-344, D-346, D-347 and D-367–D-375;
all original Q-C questions are closed. Contract fields were added in v5 (D-399).
The carriage, stable and courtyard clarifications are D-550–D-552 and D-556–D-557.
Bridge controls are clarified by D-523 and D-535; safe manual closing remains open.
Engine and App wiring have focused tests; running-window visual acceptance
remains open.
Confirmation owner:
[`../01-game-designer.md`](../01-game-designer.md).

Terminology: the castle **is** the main building (Hoofdgebouw); they are one
building with two names, not two buildings. Use "main building" in code and
UI text.

## Royal carriage and stable (D-550)

- The queen uses a golden carriage with two horses abreast and a guard driver;
  he remains seated when parked. At home the carriage is in the castle
  courtyard; otherwise it is on the street outside the building she visits.
- Add more roads for carriage access and ensure they have no obstacles; when
  the drawbridge is open it is part of the road (D-551).
- Only road-reachable destinations are eligible. Total travel time remains as
  before even where a road route is longer. Active trips in pre-carriage saves
  continue with their saved destination, position, route progress and remaining
  time; the carriage is used on the next trip. A carriage leg retains its saved
  destination and route if the world changes (D-552).
- New carriage legs to or from the castle follow the straight bridge approach
  for three grid cells before turning, leaving room for the carriage and
  horses to clear the bridge. If that road approach is missing or blocked,
  the leg is unavailable; saved legs are not rerouted.
- On a carriage return, the bridge is requested before the approach rather
  than at the final castle edge. The final edge retriggers an open bridge.
  Occupancy and timer expiry during a long crossing remain unresolved.
- A new castle stable contains three stalls, water, hay, saddles and decorative
  tools. The third horse stays there while the other two pull the carriage.
  A horse-keeper NPC works with them during the day and has his own bedroom in
  the staff room. The keeper works 07:00 inclusive to 19:00 exclusive (D-552).
  Each stall occupies about 70% of available length, with additional decor,
  lamps and hay on the floor (D-556). The v27 snapshot supplies stable, horse,
  keeper and carriage state.
- The presentation-only stable is reached from the courtyard in the popup and
  walk views. Both views consume snapshot state; window verification remains.
- Illustrative kitchen chefs stand by the cooking pots and make continuous
  stirring movements. This is presentation only, pauses with the scene and
  does not produce food or change staff assignments.
- The throne room links to the courtyard and dining hall, not directly to the
  kitchen, staff quarters or dungeon. The courtyard links to the kitchen,
  stable, staff quarters and dungeon (D-557). The courtyard is a presentation
  place, not a new simulation room.

## Requirement map

| ID | Requirement | Technical form | Layer |
|----|-------------|----------------|-------|
| C-01 | Castle on a hill outside the village, visible on first load | Fixed map anchor `castleHill`; drawn from `CastleView`. No build action in v1; always present because it is the main building (D-369) | Presentation |
| C-02 | Moat with swimming crocodiles around the hill | Two cosmetic crocodiles swim in the moat. D-343 limits danger to swimming in water; a swimming action and its consequences are not implemented. | Presentation; water danger remains open |
| C-03 | Drawbridge opens/closes automatically when a character enters or leaves | A trigger opens the bridge for 60 in-game minutes, resets while open, reverses while closing, and it is passable only when open (D-344). Levers open a closed bridge (D-535); safe manual closing remains open (D-523). Animation duration/angle remain presentation | Shared state + presentation |
| C-04 | Road from the drawbridge to the village | Cosmetic path segment between `castleHill` bridge exit and village paths. Travel time over the road is 0.75× (D-370) | Presentation |
| C-05 | Ground floor: throne room, luxury kitchen, luxury dining hall | `CastleRoomID.throneRoom`, `.kitchen`, `.diningHall`; luxury styling is UI-owned | Presentation |
| C-06 | Balcony above the throne room, overlooking the villagers | `.balcony` at `CastleLevel.balcony`; view direction is cosmetic | Presentation |
| C-07 | Dungeon below the throne room | `.dungeon` at `CastleLevel.dungeon` | Presentation |
| C-08 | Right tower: treasury | `.treasury`, `CastleArea.rightTower` | Presentation |
| C-09 | Left tower: bedroom | `.bedroom`, `CastleArea.leftTower` | Presentation |
| C-10 | Staff room: weapon/cloak room for palace guards plus very small sleeping nooks for guards and servants | `.staffQuarters`, `CastleArea.staffWing`. Guards/servants present as visual figures only (D-368) | Presentation until decided |
| C-11 | All rooms reachable through the popup via luxury stairs or doors | Undirected `CastleLayout` graph; every room reachable from `.throneRoom`; both doors and stairs navigate | Presentation |
| C-12 | Court jester is not playable and not controllable | No worker assignment, needs or death; never a map body or worker-table row | Presentation |
| C-13 | Jester visible in the main-building popup, not the bottom tracker; selecting his popup row opens his room (D-367/D-489) | Popup room navigation; no map body | Presentation |
| C-14 | Jester performs random funny animations (handstand, juggling, playing with food) to make the queen laugh | 15 in-game minutes of animation followed by 30 in-game minutes idle (D-346); `JesterSchedule`; deterministic from supplied seed + cycle index. A completed performance gives the queen a good mood only if she attended all 15 minutes: 5% chance of a milder decision until the next performance begins, whether she attends it or not (D-371/D-446–D-448) | Presentation + engine rule |
| C-15 | Queen popup's current activity is clickable | `QueenActivityNavigation`: outdoors → close popup and centre the camera on the queen; indoors → open the target building popup and show the queen inside (D-347). Target data is engine-supplied (D-375) | Front-end + shared target data |

## Classification

| Item | Owner now | Blocked on designer |
|------|-----------|---------------------|
| Castle silhouette, moat, crocodiles, bridge rendering, road | Front-end | Crocodiles as gatherable/hunt target; guard-controlled bridge replacement |
| Bridge open/timer/trigger logic | Engine + shared state | Guards are visual only (D-368); safe manual closing needs occupancy and unknown-state handling (D-523); animation timing is presentation |
| Room drawings, luxury decoration, popup navigation | Front-end | Whether rooms have gameplay effects or capacity |
| Queen's current room and activity target | Simulation, via contract | Real engine data, not the mockup clock (D-375) |
| Jester animation and popup row | Front-end + simulation | Seed and queen reaction are decided in D-374 and D-446–D-448 |
| Guards and servants | Nobody in v1 | Whether D-195 is changed |

## Room layout

| Room | Level | Area | Entry from throne room |
|------|-------|------|------------------------|
| Troonzaal | `ground` | `keep` | Left door to dining hall, right door to courtyard; no exterior door |
| Binnenhof | presentation-only | castle courtyard | Double exterior gate at the back, connected to the drawbridge; not an engine room |
| Keuken | `ground` | `keep` | Door via courtyard |
| Eetzaal | `ground` | `keep` | Door from throne room and kitchen |
| Balkon | `balcony` | `keep` | Luxury stair |
| Kerker | `dungeon` | `keep` | Luxury stair via courtyard |
| Schatkamer | `ground` | `rightTower` | Luxury stair into right tower |
| Slaapkamer | `ground` | `leftTower` | Luxury stair into left tower |
| Wapen-/kleedkamer en slaapvertrekken | `ground` | `staffWing` | Door via courtyard |
| Stal | presentation-only | castle courtyard | Door from courtyard; not an engine room |

Luxury is a presentation token set (gold trim, velvet, chandeliers, tapestries,
carpet). No costs, levels or capacities are implied.
The bedroom and treasury are visually tower rooms; their stairs to the throne
room descend, as do the courtyard stairs to the dungeon. The snapshot's `ground`
classification remains unchanged. In Walk mode, stair openings are enclosed
with castle walls and a ceiling rather than exposing the scene background.
The popup's cutaway uses a back wall in each stair opening without adding
the Walk-only enclosing ceiling or side walls.
The balcony's miniature village shows snapshot buildings, roads and living
residents whose outdoor positions fall within the view, and updates in Walk
mode when that snapshot data changes.
The courtyard's left front door leads to the throne room, left rear to the
stable, right rear to staff quarters and right front to the kitchen. The
kitchen's left door returns to the courtyard and its right door leads to the
dining hall; the dining hall's left door returns to the kitchen and its right
door leads to the throne room. The carriage uses the courtyard's rear gate.
Visitors enter via the open bridge and courtyard before reaching the throne room.
In Walk mode, the go-outside control also leaves the castle when the bridge is
open; otherwise it reports that the bridge is not fully open.

## Navigation graph

| From | To | Kind | UI label |
|------|----|------|----------|
| `throneRoom` | `courtyard` | `door` | Deur naar de binnenplaats |
| `throneRoom` | `diningHall` | `door` | Deur naar de eetzaal |
| `kitchen` | `diningHall` | `door` | Deur naar de eetzaal |
| `courtyard` | `kitchen` | `door` | Deur naar de keuken |
| `courtyard` | `stable` | `door` | Deur naar de stal |
| `courtyard` | `staffQuarters` | `door` | Deur naar de personeelsruimte |
| `courtyard` | `dungeon` | `stair` | Trap naar de kerker |
| `throneRoom` | `balcony` | `stair` | Luxe trap naar het balkon |
| `throneRoom` | `treasury` | `stair` | Trap naar de rechter toren |
| `throneRoom` | `bedroom` | `stair` | Trap naar de linker toren |

Every link is bidirectional. `CastleLayout.isReachable(_:from:)` is the guard;
views must not add private shortcuts.

## Queen activity navigation (D-347)

The queen's current activity row in her popup is a button, not a player movement
control.

| Queen location | Click result |
|----------------|--------------|
| Outdoors | Close the popup; centre the map camera on the queen marker. No new movement is started. |
| Indoors, castle | Open the main-building popup at the castle room that contains her; show her inside. |
| Indoors, other building | Open that building's popup and show her inside (for example, the market during her purchase round). |

`QueenActivityNavigation` supplies the action and the target; the UI does not
infer the target from a label.

## State machines

### Drawbridge

The bridge retains automatic triggers. Levers on both sides open a closed bridge
(D-535). D-523 also permits manual closing only when nobody occupies it; that
control remains unimplemented pending occupancy and unknown-state handling.
The guard UI and assignment rules are not part of v1 (Q-C05).

| From | Event | To | Timer |
|------|-------|----|-------|
| `closed` | character enters/leaves castle | `opening` | full 60 minutes on completion |
| `opening` | animation done | `open` | starts at 60 minutes |
| `opening` | another trigger | `opening` | keep opening; full 60 minutes on completion |
| `open` | another trigger | `open` | reset to 60 minutes; no visual state change |
| `open` | timer reaches 0 | `closing` | 0 |
| `closing` | animation done | `closed` | 0 |
| `closing` | another trigger | `opening` | reverse; full 60 minutes on completion |

Rules and edge cases:

- Timer unit is in-game minutes; pausing the game pauses the timer.
- The timer starts only when the bridge is fully `open`, not during `opening`.
- Repeated triggers while open only reset the timer; they never stack or extend
  beyond 60 minutes from the latest trigger.
- A trigger while closing reverses the motion; a trigger while opening keeps the
  opening motion and does not add a second timer.
- `isPassable` is true only in `open`. Opening/closing animation duration and
  angle are presentation details.
- Travel still follows [`travel-distances.md`](travel-distances.md).
- The current minute-resolution implementation uses one in-game minute for
  each visual transition. Market route planning reserves this time before
  departure and return; the 60-minute open timer excludes the transition.

### Jester

The world seed, day number and saved cycle index determine the animation:
`.handstand`, `.juggling` or `.playingWithFood` (D-374). One animation runs
for 15 in-game minutes, followed by 30 in-game minutes idle (D-346). The
popup shows the jester during idle; the jester is never placed on the map or
in the bottom tracker (D-489).
The engine tracks attendance and the good-mood effect (D-446–D-448).

## UI shape

| View | File | Responsibility |
|------|------|----------------|
| Map scene | `App/Sources/APerfectLittleWorld/MapScene.swift` | Hill, moat, crocodiles, drawbridge, road to village |
| Castle interior | `App/Sources/APerfectLittleWorld/CastleInterior.swift` | Room presentation and navigation; appearance requirements are in [`building-customization.md`](building-customization.md) |
| Queen activity | App/controller | Opens the destination or follows the queen as described above |
| Jester popup | App/controller | Selectable main-building popup row (D-367/D-489); no map body or bottom tracker |

`GameCore` supplies the castle snapshot data without importing SwiftUI or SQLite.

## Contract delta — applied in v5 (D-399)

See `roles/shared/data-contract.md` and `WorldSnapshot.swift` for the current
`CastleView` and its jester data. No view may read SQLite or invent game values.

## Closed questions

| ID | Question |
|----|----------|
| ✅ Q-C01 | Answered by D-343: crocodiles are dangerous only when a character swims in the moat/water. They are not gatherable (D-89). |
| ✅ Q-C02 | D-344 specifies automatic triggers, 60 in-game minutes per trigger, timer reset and reversal. D-523/D-535 add player controls; safe manual closing remains open. Animation duration/angle remains presentation. |
| ✅ Q-C03 (D-369) | Is the castle always present, or tied to main-building existence/level? |
| ✅ Q-C04 (D-370: 0.75×) | Does the road change travel distance or reachability? |
| ✅ Q-C05 (D-368: visual only) | Are guards/servants visual only? D-195 says the queen has no staff in v1; a guard-controlled bridge is future only. |
| ✅ Q-C06 (D-371) | Does jester entertainment affect queen mood/laughter or any simulation value? |
| ✅ Q-C07 | D-346 (15 minutes animation, 30 idle) and D-374 (seed = world seed + day + cycle index; cycle saved). |
| ✅ Q-C08 | D-347 click behaviour; D-375: room/activity are real engine data. |
| ✅ Q-C09 (D-372) | Do the new rooms need snapshot fields (occupants, contents, luxury level)? |

## Acceptance scenarios

| ID | Scenario | Expected result |
|----|----------|-----------------|
| T-C01 | Fresh load | Castle hill, moat, bridge and road are visible before any interaction |
| T-C02 | Crossing in either direction | Bridge opens automatically and stays open 60 in-game minutes from the latest trigger; either lever opens it while closed |
| T-C03 | Crocodiles | Swimming in the moat is the only danger; land, bank and bridge remain safe |
| T-C04 | Popup navigation | Every original room and the stable are reachable from the throne room by doors/stairs through the decided courtyard links |
| T-C05 | Overlay close | X, Escape and backdrop close the popup; door clicks do not start a map drag |
| T-C06 | Jester placement | Main-building popup row, but no bottom tracker row; selecting the popup row opens his room. No map body or worker-table row (D-367/D-489) |
| T-C07 | Jester cadence | Animation lasts 15 in-game minutes, then idle for 30; the popup row remains visible |
| T-C08 | Jester determinism | Same seed + cycle index always gives the same animation; no snapshot is mutated |
| T-C09 | Bridge timer edges | Re-trigger while open resets to 60; trigger while opening keeps opening; trigger while closing reverses |
| T-C10 | Queen activity click, outdoors | Popup closes and the camera centres on the queen; no movement starts |
| T-C11 | Queen activity click, indoors | Target building popup opens at the correct room and shows the queen inside |
| T-C12 | Contract boundary | Current snapshot and mock compile; no new `BuildingType` case |

## Mockup changes 2026-12-07 (designer requests)

These requests were first shown in the HTML mockup. The statuses below identify
which have since been decided; mockup presentation alone adds no game rule.

| Change | Status |
|--------|--------|
| Drawbridge deck always lies across the moat; the raised-bridge drawing is hidden | Mockup only |
| Rooms connect through school-style doors and house-style luxury stairs along the bottom of the room (no buttons above the room view; the tabs above stay) | Mockup only |
| Jester row appears in the castle popup list under the room, next to the queen; clicking it opens his room | ✅ D-367; the map still never shows him |
| Jester performs next to the queen when she is in the castle, otherwise next to a random other castle NPC (deterministic per cycle); idle phase in the staff room | ✅ D-367 |
| Clicking the queen's block ("Koningin … klik om te volgen") opens her room; the block is the first cell of the people grid | Follows D-347 |
| Castle staff in the mockup: 3 chefs, 4 guards, 3 servants, 2 prisoners behind vertical bars, 1 rat. Visual only in v1 | ✅ D-368 |
| Treasury: heap of coins plus 20 loose coins; chests look like chests; 2 base chests plus 1 per full 10.000 coins earned by the queen (render capped at 15; the actual count is shown). The 12.500 balance is demo data | ✅ D-368/D-468 |
| Balcony shows the castle facade and turns to night with the day/night clock | Mockup only |
| Jester sleeps in the staff sleeping quarters while the queen sleeps, 22:00–07:00; 8 beds there: 4 guards, 3 servants, jester | ✅ D-367/D-438 |

## Verification

| Check | Result |
|-------|--------|
| `swiftc -typecheck`, macOS 14 target, new model + SwiftUI files | ✅ no errors |
| Pure assertions (reachability, bridge sequence, jester determinism) | ✅ pass |
| XCTest file | ⚠️ added, not run: no `Package.swift` and no XCTest in Command Line Tools |
| Running window / visual check | ⚠️ not done: run the built `.app` once the app target exists (no Xcode, D-400) |

## Sources

- Designer requirements, 2026-12-07.
- [`../04-front-end-developer.md`](../04-front-end-developer.md): map/overlay shell, tracker strip, no game logic in views.
- [`queen.md`](queen.md): D-195 no staff in v1; D-90/D-93 queen behaviour and strictness.
- [`world-map-layout.md`](world-map-layout.md): map presentation and open placement rules.
