---
name: GameCore Action State Machine
description: Use when implementing or fixing visitor/resident action flows in GameCore (gathering, crafting, divine orders, resident instructions). Applies the existing guard/order/error/save-pattern used by work and visitor systems.
---

# GameCore action state machine

## Use for
- `GameCore/Sources/GameCore/Visitors/*`
- `GameCore/Sources/GameCore/Work/*Divine*`, `Resident*Instruction*`
- Similar minute/action progress flows

## Read first
- `roles/02-simulation-developer.md`
- Relevant spec/decision (`roles/specs/walk-around.md`, `jobs-assignment-ai.md`, etc.)
- Representative patterns:
  - `GameCore/Sources/GameCore/Visitors/VisitorGathering.swift`
  - `GameCore/Sources/GameCore/Visitors/VisitorCrafting.swift`
  - `GameCore/Sources/GameCore/Work/ResidentWorkInstructionAPI.swift`
  - `GameCore/Sources/GameCore/Work/DivineGatheringWork.swift`

## House style
- **Preview vs execute:** preview/plan APIs must not mutate world state. Execute/mutation APIs apply state changes explicitly.
- Use typed result/error enums; return clear failures instead of crashing.
- Guard order: game-over/simulation-failed or invalid state first, then action-specific preconditions.
- Keep deterministic ordering: sort resident/target IDs where iteration affects outcomes.
- Protect invariants: never negative inventory/resources, never overflow IDs/counters; keep save-compatible optional fields.
- For long-running actions keep explicit state (`start`, `progress`, `cancel`, `complete/settle`) and preserve partial-work/settlement rules exactly as decided.
- When instruction interrupts existing work, restore reservations/carried state according to spec.

## Testing pattern
- Add tests under matching `GameCore/Tests/GameCoreTests/<Domain>/`.
- Assert state before/after, no mutation on preview, and deterministic replay (encode/decode world or JSON round-trip) where relevant.
- Cover failure cases (missing target, no materials, invalid state, deadline/capacity).

## Avoid
- UI-driven rules or engine calls from App code.
- Implicit "best guess" fallback when a rule is undecided.
