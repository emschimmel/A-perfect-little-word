# Building customization

Status: `Decided` by D-365 and D-376 (2026-12-07); all Q-BC questions are
closed. Appearance fields were added in contract v5; implementation status
must be checked separately from the decided requirements.
Source: designer requirements. Confirmation owner:
[`../01-game-designer.md`](../01-game-designer.md).

## Requirement map

| ID | Requirement | Technical form | Layer |
|----|-------------|----------------|-------|
| BC-01 | All map buildings are customizable via the popup opened by clicking the building door | Reuse the existing door action; appearance controls live in that popup. Combined popup, controls in the header (D-376) | Presentation + player action (D-376) |
| BC-02 | Wall and, when present, roof colour pickers | Appearance is supplied in the snapshot; edits go through the controller. No game-rule effect | Presentation + per-game state |
| BC-03 | Icon-based layout selection | Standard layout plus five alternatives for each building type (D-366) | Presentation |
| BC-04 | Five alternative visual skins per house | Houses only; other buildings get colour + layout (D-376) | Presentation |
| BC-05 | Customization is local and per game | Stored in that game's save under D-210. Saved immediately on change (D-376) | Persistence |

## Scope

| Building on map | Wall/roof colour | Layout | House skins |
|-----------------|------------------|--------|-------------|
| House | Both | Standard + 5 | 5 alternatives |
| Main building, school, workplace, farm, chicken coop | Both when roofed | Standard + 5 | No |
| Market | Wall only; no roof | Standard + 5 | No |

Skin labels and icon names are presentation choices (D-376). No building
level, capacity, price or production changes.

## Data model

The current `BuildingAppearance` type lives in
[`WorldSnapshot.swift`](../../GameCore/Sources/GameCore/WorldSnapshot.swift):
wall and optional roof colours are hex strings and the layout has an index.
No SwiftUI or SQLite type crosses the boundary. The requirement for layout
and skin editing is not proof that all those controls are implemented.

## Popup composition

| Element | Behaviour |
|---------|-----------|
| Trigger | Building door click only; must not start a map drag or edit a building name |
| Header | Building name (existing editable-name field where present) + existing title/status |
| Color | Wall and, if roofed, roof picker; edits go through the controller |
| Layout and skin | Layout menu for each building; an additional skin menu for houses |
| Interior | Existing room drawing/list stays visible in the same overlay |
| Close | X, Escape and backdrop, as in the other place overlays |

The view never mutates the snapshot. It calls injected closures that belong to
the controller; a missing field is a request to the simulation role, not a view
computation.

## Contract and implementation

Appearance fields were added in v5 (D-399); their current shape is in
[`data-contract.md`](../shared/data-contract.md) and `WorldSnapshot.swift`.
The engine exposes `setBuildingAppearance` for colours. Decision D-366/D-376
also requires layout and house-skin editing. The app now offers and immediately
saves layout indices 0–5 for every building, with corresponding map variants.
House layouts have distinct half-timbered, stone, woodland, flower and country
details; workplace variants add details matching their profession, while market
choices remain open-air arrangements. Contract v16 adds an independent
`houseSkinIndex` for houses, with a fallback to the legacy house layout look in
older saves. Real-window visual verification remains open.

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
| T-BC03 | House skin menu | Icon menu shows the default and five alternatives |
| T-BC04 | Non-house building | Layout menu is present; house-skin menu is absent (D-366/D-376) |
| T-BC05 | Save/reload and game switch | Customization returns exactly for the same local game (D-210) |
| T-BC06 | Overlay close | X, Escape and backdrop still close the overlay |
| T-BC07 | Contract boundary | Current snapshot and mock compile; no new `BuildingType` case is needed |
| T-BC08 | Determinism | Appearance stays associated with the same building ID after any edit |

## Verification

| Check | Result |
|-------|--------|
| `swiftc -typecheck`, macOS 14 target, model + SwiftUI files | ✅ no errors |
| Pure assertions (five skins, ordered updates) | ✅ pass |
| Original prototype test | Historical evidence only; current package test status is in the build plan |
| Running window / visual check | Not established by the original prototype; see the build plan |

## Sources

- Designer requirements, 2026-12-07.
- [`../04-front-end-developer.md`](../04-front-end-developer.md): door-triggered overlays, editable names, no game logic in views.
- [`../01-game-designer.md`](../01-game-designer.md): D-21 player agency, D-210/D-211 local saves.
- [`WorldSnapshot.swift`](../../GameCore/Sources/GameCore/WorldSnapshot.swift) and
  [`PlayerEdits.swift`](../../GameCore/Sources/GameCore/PlayerEdits.swift).
- [`castle-court.md`](castle-court.md): castle popup shares the same door-action rule.

## Mockup additions 2026-12-07

These requests were first shown in the mockup. The statuses below distinguish
presentation examples from features since decided in D-366/D-376.

| Change | Status |
|--------|--------|
| Popup header holds name, wall colour (brick icon), roof colour (roof icon, only when the building has a roof), map-layout dropdown and, for houses, the skin select, side by side | Mockup only |
| Market has no roof: no roof marker on the map and no roof colour picker | Follows the designer's remark |
| Map-layout dropdown per building type with the standard layout plus 5 alternatives, each with a small icon. Types: roofed buildings (house, school, offices, workshops, coop), main building, market, farm | ✅ Decided in D-366; layout field added in v5 |
| Layout extras are additions to the standard drawing; the door stays clickable and they follow wall/roof colour | Mockup only |
