---
name: App SceneKit Presentation
description: Use when changing SwiftUI/SceneKit map or Walk Around presentation in App. Keeps rendering snapshot-driven, deterministic to snapshot state, and free of simulation rules.
---

# App SceneKit presentation

## Use for
- `App/Sources/APerfectLittleWorld/Features/Map/**`
- `App/Sources/APerfectLittleWorld/Features/WalkAround/**`
- SceneKit node builders/controllers, camera/interaction presentation

## Read first
- `AGENTS.md` (App boundary, no Xcode, no invented rules)
- `roles/04-front-end-developer.md`
- `roles/shared/ui-feasibility.md`
- `roles/shared/data-contract.md`
- Representative code:
  - `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkCraftingPresentation.swift`
  - `App/Sources/APerfectLittleWorld/Features/WalkAround/WalkSceneFingerprint.swift`
  - `App/Sources/APerfectLittleWorld/Features/Map/SceneBuilder.swift`

## House style
- **Snapshot only:** UI reads `WorldSnapshot` / controller state; never query SQLite and never own game rules.
- Keep simulation meaning in GameCore. UI may format/filter/sort/animate presentation.
- Use `@MainActor final` controllers for SceneKit node ownership where appropriate.
- Reconcile/update nodes from snapshot; remove stale nodes; keep stable identifiers.
- Use fingerprints/caches to avoid unnecessary rebuilds, but refresh when relevant snapshot state changes.
- Propagate pause/appearance/visual style consistently.
- Keep SceneKit work compatible with Command Line Tools macOS 14 target (no Xcode-only assets/features).

## Verification
- Run `swift build --package-path App` / `swift test --package-path App` when appropriate.
- Do **not** build/open the `.app` unless the user explicitly asks.
- Report visual checks as unverified unless the user validated them in the running app.

## Avoid
- Duplicating game-rule calculations in view code.
- Hidden side effects that mutate simulation state from rendering.
