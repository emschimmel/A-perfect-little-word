# Building customization (proposed)

Status: `Proposed`. Source: designer requirements, 2026-12-07. Nothing here is a
confirmed rule; no D-xx is assigned. Confirmation owner:
[`../01-game-designer.md`](../01-game-designer.md).

## Requirement map

| ID | Requirement | Technical form | Layer |
|----|-------------|----------------|-------|
| BC-01 | All map buildings are customizable via the popup opened by clicking the building door | Reuse the existing door action; appearance controls live in that popup. Separate vs combined interior popup ❓ | Presentation + player action (D-21 ❓) |
| BC-02 | Color picker changes the building color | `DisplayColor` in `BuildingAppearanceView`; SwiftUI `ColorPicker` sends a value through the controller. No engine rules | Presentation + saved preference |
| BC-03 | Icon-based selection menu for visual skins | `Menu` with icon `Label`s; value is `BuildingSkinID?` (`nil` = default) | Presentation |
| BC-04 | Five alternative visual skins per house | `BuildingSkinID.allCases.count == 5`; applied to houses only until Q-BC03 is decided | Presentation |
| BC-05 | Customization is local and per game | Stored in that game's save under D-210. Exact save timing ❓ | Persistence |

## Scope

| Building on map | Color picker | Skin menu |
|-----------------|--------------|-----------|
| House | ✅ | ✅ five alternatives |
| Main building / castle | ✅ | ❓ Q-BC03 |
| School | ✅ | ❓ Q-BC03 |
| Workplace / office / craft hut | ✅ | ❓ Q-BC03 |
| Market | ✅ | ❓ Q-BC03 |
| Farm | ✅ | ❓ Q-BC03 |
| Chicken coop | ✅ | ❓ Q-BC03 |

Skin labels and icon names are presentation strings; final art mapping is
unconfirmed (Q-BC04). No building level, capacity, price or production changes.

## Data model

Pure types live in
[`GameCore/Sources/GameCore/BuildingCustomization.swift`](../../GameCore/Sources/GameCore/BuildingCustomization.swift):

```swift
public struct DisplayColor: Codable, Hashable, Sendable
public enum BuildingSkinID: String, Codable, Sendable, CaseIterable
public struct BuildingAppearanceView: Codable, Hashable, Sendable, Identifiable
public struct BuildingAppearanceStore: Hashable, Sendable
```

`DisplayColor` uses UInt8 RGBA components; SwiftUI converts to/from `Color` in
the view layer. No SwiftUI or SQLite type crosses the boundary. Entries are
sorted by building ID so the UI never jumps.

## Popup composition

| Element | Behaviour |
|---------|-----------|
| Trigger | Building door click only; must not start a map drag or edit a building name |
| Header | Building name (existing editable-name field where present) + existing title/status |
| Color | `ColorPicker` bound to local `Color` state; on change calls `setBuildingColor` |
| Skin | `Menu` with default + five icon-labelled alternatives; calls `setBuildingSkin` |
| Interior | Existing room drawing/list stays visible in the same overlay |
| Close | X, Escape and backdrop, as in the other place overlays |

The view never mutates the snapshot. It calls injected closures that belong to
the controller; a missing field is a request to the simulation role, not a view
computation.

## Proposed controller actions — not applied

```swift
func setBuildingColor(_ color: DisplayColor, for buildingID: Int64)
func setBuildingSkin(_ skin: BuildingSkinID?, for buildingID: Int64)
```

These are new player actions under D-21 and need a decision before being added
to `GameController`.

## Proposed contract delta — not applied

Contract v2 stays unchanged. A future agreed revision adds:

```swift
public var appearances: [BuildingAppearanceView] // sorted by buildingID
```

Requires: designer decision, `schemaVersion` bump, mock data update, controller
update, feasibility re-check, persistence store, and QA scenarios below.

## Open (`TODO(design)`)

| ID | Question |
|----|----------|
| ❓ Q-BC01 | Does D-21 need extending: are color and skin real player actions in v1? |
| ❓ Q-BC02 | One combined door popup, or a separate "Uiterlijk" popup layer? |
| ❓ Q-BC03 | Do non-house buildings get the five skins, or color only? |
| ❓ Q-BC04 | What are the final five skin artworks, labels and icons? |
| ❓ Q-BC05 | Any palette restrictions or accessibility contrast requirement? |
| ❓ Q-BC06 | When must a change be saved: immediately, on day end, or on quit/switch (D-210/D-211)? |
| ❓ Q-BC07 | Does the castle popup use the same controls as other buildings? |
| ❓ Q-BC08 | Where does the default color/skin come from: engine, mock or static presentation fallback? |

## Acceptance scenarios

| ID | Scenario | Expected result |
|----|----------|-----------------|
| T-BC01 | Door click on each map building | Popup opens with color picker; no name edit or map drag starts |
| T-BC02 | Color change | Building color updates from snapshot data only; no rule value changes |
| T-BC03 | House skin menu | Icon menu shows default + exactly five alternatives; selection is one of them or `nil` |
| T-BC04 | Non-house building | Skin menu hidden until Q-BC03 is decided |
| T-BC05 | Save/reload and game switch | Customization returns exactly for the same local game (D-210) |
| T-BC06 | Overlay close | X, Escape and backdrop still close the overlay |
| T-BC07 | Contract boundary | v2 snapshot and mock still compile; no new `BuildingType` case |
| T-BC08 | Determinism | Appearance array order is stable by building ID after any edit |

## Verification

| Check | Result |
|-------|--------|
| `swiftc -typecheck`, macOS 14 target, model + SwiftUI files | ✅ no errors |
| Pure assertions (five skins, ordered updates) | ✅ pass |
| XCTest file | ⚠️ added, not run: no `Package.swift` and no XCTest in Command Line Tools |
| Running window / visual check | ⚠️ not done: Xcode not installed on either Mac |

## Sources

- Designer requirements, 2026-12-07.
- [`../04-front-end-developer.md`](../04-front-end-developer.md): door-triggered overlays, editable names, no game logic in views.
- [`../01-game-designer.md`](../01-game-designer.md): D-21 player agency, D-210/D-211 local saves.
- [`building-customization.swift`](../../GameCore/Sources/GameCore/BuildingCustomization.swift) and
  [`CastleViews.swift`](../../AIGame/Castle/CastleViews.swift).
- [`castle-court.md`](castle-court.md): castle popup shares the same door-action rule.
