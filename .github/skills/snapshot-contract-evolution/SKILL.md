---
name: Snapshot Contract Evolution
description: Use when changing the engine-to-UI snapshot/data contract. Ensures schemaVersion, docs, mock data, decode compatibility, and tests are updated together.
---

# Snapshot contract evolution

## Use for
- Changes to `WorldSnapshot` / snapshot models
- New fields needed by App UI
- Contract semantics or compatibility changes

## Read first
- `roles/shared/data-contract.md` (authoritative interface)
- `roles/shared/ui-feasibility.md`
- `AGENTS.md` (contract-change rule)
- `GameCore/Sources/GameCore/Simulation/WorldSnapshot.swift`
- `GameCore/Sources/GameCore/Simulation/MockWorldSnapshot.swift`
- `GameCore/Tests/GameCoreTests/Simulation/ContractTests.swift`

## House style
- Bump `schemaVersion` when the contract changes.
- Update together: Swift snapshot types, mock snapshot, contract tests, `roles/shared/data-contract.md`, and `roles/shared/ui-feasibility.md`.
- Keep snapshots immutable, value-typed, display-ready; stable array ordering.
- Preserve backward decode compatibility where possible (optional/new fields with safe defaults).
- UI may format/filter/sort/display; simulation rules stay in GameCore.
- Only expose data the UI needs; prefer explicit enums/IDs over UI-inferred magic.

## Checklist
1. Confirm the rule/data is decided; if not, record `TODO(design)`.
2. Add field(s) with clear names and deterministic population in GameCore.
3. Update mock snapshot to realistic values.
4. Update/extend contract tests for version and encode/decode behavior.
5. Report the schema bump and any App consumer impact.

## Avoid
- Letting App compute rule-owned values that belong in the engine.
- Breaking old snapshot decode without an explicit migration/compat decision.
