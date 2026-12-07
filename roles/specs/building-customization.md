# Building customization

Status: `Decided` by D-365 and D-376 (2026-12-07); all Q-BC questions are
closed. Controller actions and the contract delta below are still not applied
and follow in the next data-contract revision (v2 stays unchanged until then).
Source: designer requirements. Confirmation owner:
[`../01-game-designer.md`](../01-game-designer.md).

## Requirement map

| ID | Requirement | Technical form | Layer |
|----|-------------|----------------|-------|
| BC-01 | All map buildings are customizable via the popup opened by clicking the building door | Reuse the existing door action; appearance controls live in that popup. Combined popup, controls in the header (D-376) | Presentation + player action (D-376) |
| BC-02 | Color picker changes the building color | `DisplayColor` in `BuildingAppearanceView`; SwiftUI `ColorPicker` sends a value through the controller. No engine rules | Presentation + saved preference |
| BC-03 | Icon-based selection menu for visual skins | `Menu` with icon `Label`s; value is `BuildingSkinID?` (`nil` = default) | Presentation |
| BC-04 | Five alternative visual skins per house | `BuildingSkinID.allCases.count == 5`; houses only; other buildings get colour + layout (D-376) | Presentation |
| BC-05 | Customization is local and per game | Stored in that game's save under D-210. Saved immediately on change (D-376) | Persistence |

## Scope

| Building on map | Color picker | Skin menu |
|-----------------|--------------|-----------|
| House | ✅ | ✅ five alternatives |
| Main building / castle | ✅ | ✅ Q-BC03 (D-376) |
| School | ✅ | ✅ Q-BC03 (D-376) |
| Workplace / office / craft hut | ✅ | ✅ Q-BC03 (D-376) |
| Market | ✅ | ✅ Q-BC03 (D-376) |
| Farm | ✅ | ✅ Q-BC03 (D-376) |
| Chicken coop | ✅ | ✅ Q-BC03 (D-376) |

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

## Contract delta — applied in v5 (D-399)

See `roles/shared/data-contract.md` v5 and `WorldSnapshot.swift`. The sketch below is the original proposal; it adds:

```swift
public var appearances: [BuildingAppearanceView] // sorted by buildingID
```

Requires: designer decision, `schemaVersion` bump, mock data update, controller
update, feasibility re-check, persistence store, and QA scenarios below.

## Closed questions

| ID | Question |
|----|----------|
| ✅ Q-BC01 (D-376) | Does D-21 need extending: are color and skin real player actions in v1? |
| ✅ Q-BC02 (D-376) | One combined door popup, or a separate "Uiterlijk" popup layer? |
| ✅ Q-BC03 (D-376) | Do non-house buildings get the five skins, or color only? |
| ✅ Q-BC04 (D-376) | What are the final five skin artworks, labels and icons? |
| ✅ Q-BC05 (D-376) | Any palette restrictions or accessibility contrast requirement? |
| ✅ Q-BC06 (D-376) | When must a change be saved: immediately, on day end, or on quit/switch (D-210/D-211)? |
| ✅ Q-BC07 (D-376) | Does the castle popup use the same controls as other buildings? |
| ✅ Q-BC08 (D-376) | Where does the default color/skin come from: engine, mock or static presentation fallback? |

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
| Running window / visual check | ⚠️ not done: run the built `.app` once the app target exists (no Xcode, D-400) |

## Sources

- Designer requirements, 2026-12-07.
- [`../04-front-end-developer.md`](../04-front-end-developer.md): door-triggered overlays, editable names, no game logic in views.
- [`../01-game-designer.md`](../01-game-designer.md): D-21 player agency, D-210/D-211 local saves.
- [`building-customization.swift`](../../GameCore/Sources/GameCore/BuildingCustomization.swift) and
  [`CastleViews.swift`](../../App/Sources/APerfectLittleWorld/Castle/CastleViews.swift).
- [`castle-court.md`](castle-court.md): castle popup shares the same door-action rule.

## Mockup additions 2026-12-07 (proposals, not decisions)

Shown only in `mockups/dorp-kaart-voorbeeld.html`; no engine, contract or
database change is implied.

| Change | Status |
|--------|--------|
| Popup header holds name, wall colour (brick icon), roof colour (roof icon, only when the building has a roof), map-layout dropdown and, for houses, the skin select, side by side | Mockup only |
| Market has no roof: no roof marker on the map and no roof colour picker | Follows the designer's remark |
| Map-layout dropdown per building type with the standard layout plus 5 alternatives, each with a small icon. Types: roofed buildings (house, school, offices, workshops, coop), main building, market, farm | ✅ D-366; needs a stored field and a contract change, scheduled with the persistence/contract work |
| Layout extras are additions to the standard drawing; the door stays clickable and they follow wall/roof colour | Mockup only |
