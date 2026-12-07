# Castle and court (proposal)

Status: `Proposed`, partly confirmed 2026-12-07 by D-343, D-344, D-346 and
D-347. Remaining open items keep their `❓`. Confirmation owner:
[`../01-game-designer.md`](../01-game-designer.md).

## Requirement map

| ID | Requirement | Technical form | Layer |
|----|-------------|----------------|-------|
| C-01 | Castle on a hill outside the village, visible on first load | Fixed map anchor `castleHill`; drawn from `CastleView`. No build action in v1; link to main-building state ❓ | Presentation |
| C-02 | Moat with swimming crocodiles around the hill | Cosmetic moat ring; crocodile count supplied by `CastleView.moatCrocodileCount`; `CastleMoatRule` makes them dangerous only when a character swims in the moat/water (D-343). No land, bridge or bank danger | Presentation + engine rule |
| C-03 | Drawbridge opens/closes automatically when a character enters or leaves | Automatic in v1; a future available guard controls it instead. `DrawbridgeController` opens for 60 in-game minutes per trigger, resets while open, reverses while closing, and is passable only when open (D-344). Animation duration/angle remain presentation | Shared state + presentation |
| C-04 | Road from the drawbridge to the village | Cosmetic path segment between `castleHill` bridge exit and village paths. Travel-time effect ❓ | Presentation |
| C-05 | Ground floor: throne room, luxury kitchen, luxury dining hall | `CastleRoomID.throneRoom`, `.kitchen`, `.diningHall`; luxury styling is UI-owned | Presentation |
| C-06 | Balcony above the throne room, overlooking the villagers | `.balcony` at `CastleLevel.balcony`; view direction is cosmetic | Presentation |
| C-07 | Dungeon below the throne room | `.dungeon` at `CastleLevel.dungeon` | Presentation |
| C-08 | Right tower: treasury | `.treasury`, `CastleArea.rightTower` | Presentation |
| C-09 | Left tower: bedroom | `.bedroom`, `CastleArea.leftTower` | Presentation |
| C-10 | Staff room: weapon/cloak room for palace guards plus very small sleeping nooks for guards and servants | `.staffQuarters`, `CastleArea.staffWing`. Guards/servants present in v1 ❓ (D-195 gives the queen no staff) | Presentation until decided |
| C-11 | All rooms reachable through the popup via luxury stairs or doors | Undirected `CastleLayout` graph; every room reachable from `.throneRoom`; both doors and stairs navigate | Presentation |
| C-12 | Court jester is not playable and not controllable | No `WorkerView`, `WorkerKind`, `WorkerActivity`, assignment, needs or death. No map body and no table row | Presentation |
| C-13 | Jester visible only in the bottom overview panel (location tracker) | `JesterTrackerRow` in the status/location strip; no other placement | Presentation |
| C-14 | Jester performs random funny animations (handstand, juggling, playing with food) to make the queen laugh | 15 in-game minutes of animation followed by 30 in-game minutes idle (D-346); `JesterSchedule`; deterministic from supplied seed + cycle index. Effect on queen mood/laughter ❓ | Presentation until decided |
| C-15 | Queen popup's current activity is clickable | `QueenActivityNavigation`: outdoors → close popup and centre the camera on the queen; indoors → open the target building popup and show the queen inside (D-347). Target data source ❓ | Front-end + shared target data ❓ |

## Classification

| Item | Owner now | Blocked on designer |
|------|-----------|---------------------|
| Castle silhouette, moat, crocodiles, bridge rendering, road | Front-end | Crocodiles as gatherable/hunt target; guard-controlled bridge replacement |
| Bridge open/timer/trigger logic | Engine + shared state | Only guard availability and presentation animation timing remain open |
| Room drawings, luxury decoration, popup navigation | Front-end | Whether rooms have gameplay effects or capacity |
| Queen's current room and activity target | Simulation, via proposed contract | Whether this replaces the mockup-only demo clock |
| Jester animation and tracker row | Front-end | Seed source, queen reaction; animation/idle durations are fixed |
| Guards and servants | Nobody in v1 | Whether D-195 is changed |

## Room layout

| Room | Level | Area | Entry from throne room |
|------|-------|------|------------------------|
| Troonzaal | `ground` | `keep` | Start room |
| Keuken | `ground` | `keep` | Door |
| Eetzaal | `ground` | `keep` | Door via kitchen |
| Balkon | `balcony` | `keep` | Luxury stair |
| Kerker | `dungeon` | `keep` | Luxury stair |
| Schatkamer | `ground` | `rightTower` | Luxury stair into right tower |
| Slaapkamer | `ground` | `leftTower` | Luxury stair into left tower |
| Wapen-/kleedkamer en slaapvertrekken | `ground` | `staffWing` | Door |

Luxury is a presentation token set (gold trim, velvet, chandeliers, tapestries,
carpet). No costs, levels or capacities are implied.

## Navigation graph

| From | To | Kind | UI label |
|------|----|------|----------|
| `throneRoom` | `kitchen` | `door` | Deur naar de keuken |
| `kitchen` | `diningHall` | `door` | Deur naar de eetzaal |
| `throneRoom` | `balcony` | `stair` | Luxe trap naar het balkon |
| `throneRoom` | `dungeon` | `stair` | Luxe trap naar de kerker |
| `throneRoom` | `treasury` | `stair` | Trap naar de rechter toren |
| `throneRoom` | `bedroom` | `stair` | Trap naar de linker toren |
| `throneRoom` | `staffQuarters` | `door` | Deur naar de personeelsruimte |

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
infer the target from a label. The source of the queen's current activity in the
snapshot remains open (Q-C08).

## State machines

### Drawbridge

The v1 bridge is automatic. A future available guard replaces the automatic
trigger; the guard UI and assignment rules are not part of v1 (Q-C05).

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
  angle are presentation details; no player bridge control appears in v1.
- Travel still follows [`travel-distances.md`](travel-distances.md).

### Jester

`JesterAnimation.next(seed:tick:)` maps a supplied seed and cycle index to
`.handstand`, `.juggling` or `.playingWithFood`. One animation runs for 15
in-game minutes, followed by 30 in-game minutes idle (D-346). The tracker stays
visible during idle and shows the idle phase; the jester is never placed on the
map. No wall-clock randomness and no engine state mutation. If the queen must
react, the rule and a saved seed need a designer decision first (Q-C06/Q-C07).

## UI shape

| View | File | Responsibility |
|------|------|----------------|
| `CastleHillView` | `AIGame/Castle/CastleViews.swift` | Hill, moat, crocodiles, drawbridge, road to village |
| `CastleInteriorPopup` | same | Existing place-overlay shell; starts at `throneRoom`; doors/stairs change room; X, Escape and backdrop close. Appearance controls are proposed in [`building-customization.md`](building-customization.md) |
| `QueenActivityButton` | same | Clickable queen activity; calls back with `QueenActivityNavigation` for the controller to close/centre or open the target building |
| `JesterTrackerRow` | same | Bottom overview/location tracker only; no tap target, no drag, no selection |

`GameCore/Sources/GameCore/CastleScene.swift` holds the pure data types and the
reachability check. It imports no SwiftUI and no SQLite.

## Proposed contract delta — not applied

Contract v2 stays unchanged. A future agreed revision would add:

```swift
public var castle: CastleView?      // nil until the scene data exists
public var jester: JesterView?      // nil = no tracker row
```

Requires: designer decision, `schemaVersion` bump, mock data update, feasibility
re-check, and QA scenarios below. No view may read SQLite or invent these values.

## Open (`TODO(design)`)

| ID | Question |
|----|----------|
| ✅ Q-C01 | Answered by D-343: crocodiles are dangerous only when a character swims in the moat/water. Whether they are otherwise gatherable remains open under D-89. |
| ✅ Q-C02 | Answered by D-344: automatic in v1, guard-controlled later; 60 in-game minutes per trigger, timer reset while open, reverse while closing. Animation duration/angle remains presentation. |
| ❓ Q-C03 | Is the castle always present, or tied to main-building existence/level? |
| ❓ Q-C04 | Does the road change travel distance or reachability? |
| ❓ Q-C05 | Are guards/servants visual only? D-195 says the queen has no staff in v1; a guard-controlled bridge is future only. |
| ❓ Q-C06 | Does jester entertainment affect queen mood/laughter or any simulation value? |
| 🟡 Q-C07 | Duration answered by D-346 (15 minutes animation, 30 idle). Seed source and saved-cycle behaviour remain open. |
| 🟡 Q-C08 | Click behaviour answered by D-347. Whether the queen's current room/activity is simulated data or still mockup-only presentation remains open. |
| ❓ Q-C09 | Do the new rooms need snapshot fields (occupants, contents, luxury level)? |

## Acceptance scenarios

| ID | Scenario | Expected result |
|----|----------|-----------------|
| T-C01 | Fresh load | Castle hill, moat, bridge and road are visible before any interaction |
| T-C02 | Crossing in either direction | Bridge opens automatically, stays open 60 in-game minutes, and shows no player control |
| T-C03 | Crocodiles | Swimming in the moat is the only danger; land, bank and bridge remain safe |
| T-C04 | Popup navigation | Every one of the eight rooms is reachable from the throne room by doors/stairs only |
| T-C05 | Overlay close | X, Escape and backdrop close the popup; door clicks do not start a map drag |
| T-C06 | Jester placement | Row appears only in the bottom tracker; no map body, worker row or selection |
| T-C07 | Jester cadence | Animation lasts 15 in-game minutes, then idle for 30; the tracker stays visible |
| T-C08 | Jester determinism | Same seed + cycle index always gives the same animation; no snapshot is mutated |
| T-C09 | Bridge timer edges | Re-trigger while open resets to 60; trigger while opening keeps opening; trigger while closing reverses |
| T-C10 | Queen activity click, outdoors | Popup closes and the camera centres on the queen; no movement starts |
| T-C11 | Queen activity click, indoors | Target building popup opens at the correct room and shows the queen inside |
| T-C12 | Contract boundary | v2 snapshot and mock still compile unchanged; no new `BuildingType` case |

## Verification

| Check | Result |
|-------|--------|
| `swiftc -typecheck`, macOS 14 target, new model + SwiftUI files | ✅ no errors; the preliminary `VillageData.swift` still has pre-existing errors and was excluded |
| Pure assertions (reachability, bridge sequence, jester determinism) | ✅ pass |
| XCTest file | ⚠️ added, not run: no `Package.swift` and no XCTest in Command Line Tools |
| Running window / visual check | ⚠️ not done: Xcode not installed on either Mac |

## Sources

- Designer requirements, 2026-12-07.
- [`../04-front-end-developer.md`](../04-front-end-developer.md): map/overlay shell, tracker strip, no game logic in views.
- [`queen.md`](queen.md): D-195 no staff in v1; D-90/D-93 queen behaviour and strictness.
- [`world-map-layout.md`](world-map-layout.md): map presentation and open placement rules.
- [`travel-distances.md`](travel-distances.md): shared travel rules remain open.
