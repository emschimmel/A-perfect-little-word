---
name: GameCore Rule Traceability
description: Use when adding or changing GameCore simulation rules, balance numbers, or gameplay behavior. Keeps changes tied to designer decisions/specs, deterministic, and inside GameCore boundaries.
---

# GameCore rule traceability

## Use for
- New or changed rules in `GameCore/Sources/GameCore/**`
- Balance/constants, production, timing, eligibility, AI/work selection

## Read first
- `AGENTS.md` (role boundaries, no invented rules)
- `roles/02-simulation-developer.md`
- Relevant decision(s) in `roles/01-game-designer.md` and spec in `roles/specs/*.md`
- `roles/shared/glossary.md` when naming is involved

## House style
- **No invented rules or numbers.** If missing/unclear, add `TODO(design)` and report; do not guess.
- Put tunable numbers in `GameCore/Sources/GameCore/Simulation/Balance.swift` with D-number comments.
- Keep `GameCore` pure Swift: no SwiftUI, no SQLite, no file/network I/O.
- Keep simulation deterministic: seeded randomness only, stable ordering (sort IDs when needed), no unordered dictionary iteration affecting outcomes.
- Use integer coins/resources; never produce negative values. Clamp/guard explicitly.
- Respect glossary terms (house = residence, workplace = job building).
- Keep IDs stable (`Int64`, allocated once, never reused).

## Implementation checklist
1. Find the owning D-number/spec; note exact rule being implemented.
2. Change the smallest GameCore surface (model/state/engine/system) that fits existing structure.
3. Wire into the day/engine flow where existing similar rules run; preserve event ordering decisions.
4. Add/update and retain focused GameCore tests for decided behavior during implementation; mirror source domain folders under `GameCore/Tests/GameCoreTests/`. Interactive validation remains separate.
5. If the rule needs UI data, stop and update the data contract via the `snapshot-contract-evolution` skill.

## Avoid
- Game logic in App/Persistence.
- Silent fallback values for undecided rules.
- Changing `first-draft.md`.
