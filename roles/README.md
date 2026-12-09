# AI Game — Role Briefs

Source spec: [`../first-draft.md`](../first-draft.md) (kept unchanged).

This folder splits that single document into one brief per role, so several people
can work in parallel without stepping on each other. Every requirement in the
draft has an owner below — nothing was dropped.

## AI agent definitions

Reusable project agents live in `.github/agents/`: `engine-developer` (GameCore),
`frontend-3d-developer` (App), `persistence-developer` (Persistence),
`qa-playtester` (QA scenarios and soaks), `spec-keeper` (decisions and document
consistency) and `code-reviewer` (read-only review). Use them for features and
bug fixes; update them when rules change.

The other Mac uses OpenCode, which does not read `.github/agents/`. Edit only
those source agent files and run `scripts/sync-agents.sh`; it generates
`.opencode/agents/` (committed, as subagents; the reviewer is read-only). OpenCode
also reads `AGENTS.md` by itself. Ask the main agent, for example: "Use the
engine-developer subagent to ...". Design decisions belong to the designer and
decision log, not sub-agents; agents must not invent or silently resolve rules.

## The team

| # | Role | Owns | Brief |
|---|------|------|-------|
| 01 | **Game designer / product owner** | Rules, numbers, priorities, acceptance | [01-game-designer.md](01-game-designer.md) |
| 02 | **Simulation developer** | Swift game logic, autonomy, day loop, events | [02-simulation-developer.md](02-simulation-developer.md) |
| 03 | **Persistence developer** | SQLite schema, save/load, migrations | [03-persistence-developer.md](03-persistence-developer.md) |
| 04 | **Front-end developer** | SwiftUI window, map, tables, clock, controls | [04-front-end-developer.md](04-front-end-developer.md) |
| 05 | **QA / playtester** | Test scenarios, bug reports, long-run checks | [05-qa-playtester.md](05-qa-playtester.md) |

Shared documents:

- [specs/README.md](specs/README.md) — element specs, open questions and balance tables.
- [shared/v1-build-plan.md](shared/v1-build-plan.md) — step-by-step commands to build the real v1.
- [specs/travel-distances.md](specs/travel-distances.md) — shared travel and
  distance rules and unresolved movement dependencies.
- [shared/glossary.md](shared/glossary.md) — one name for each concept.
- [shared/data-contract.md](shared/data-contract.md) — the only agreed interface
  between the simulation and the UI.
- [shared/ui-feasibility.md](shared/ui-feasibility.md) — proof that the planned
  UI compiles on the planning Mac, plus the constraints that follow from it.

Roles 02 and 03 can be the same person on a small team; keep the two briefs
anyway so the work stays separated.

## The project in one paragraph

A macOS game written in Swift. It simulates a small village: workers gather
wood, iron and stone, process materials, learn skills at a school, live in houses
with shared budgets, have children, and buy food at markets. A queen lives in the
main building and injects money into the economy; gathering chests also provide
currency (D-84). One in-game day lasts 5 real
minutes. In version 1 the simulation is autonomous and the player watches the
map and tables, with pause/speed, optional renaming and queen strictness.
SQLite persistence stores local game state across launches. The HTML mockup's
additional edit controls are not decisions about finished-game actions.

The project is developed on **two Macs** (designer's and front-end developer's)
and shared through a **private git remote** (decision D-26). The game itself makes
no network calls, saves are local to each machine, and nothing is published
publicly. Building and verification use only the development Mac (D-469);
the app supports macOS 14 or newer (D-27).

## Ground rules for everyone

1. **The decision log in brief 01 is the source of truth for game rules.** It
   may clarify or supersede the historical draft; the data contract governs UI
   data shape. Resolve unexplained disagreements with the designer.
2. **One owner per decision.** Each role decides inside its own area; cross-area
   changes are requested, not made silently.
3. **The engine and the UI only talk through**
   [shared/data-contract.md](shared/data-contract.md). The UI reads snapshots; it
   never reads the database or computes game rules.
4. **Missing or ambiguous rule?** Add a `❓` line to brief 01 instead of inventing
   a rule. Check the complete decision log, including its open decisions.
5. **Names follow the glossary.** Use *house* for a residence and *workplace* for
   a job building. Never use "worker building" for both.
6. **Private git, local saves.** Source code is shared through a private remote
   (D-26); never make it public, and never commit a SQLite save, backup, secret,
   or `DerivedData`. The running game makes no network calls, and each Mac keeps
   its own save file.

## Requirement ownership map

| Draft lines | Section | Primary owner | Support |
|-------------|---------|---------------|---------|
| 1–16 | Vision and building roster | Designer | — |
| 18–35 | Skills and school rules | Designer | Simulation |
| 37–52 | Resource types and crafting inputs | Designer | Simulation |
| 54–61 | Money, wages, markets | Designer | Simulation |
| 63–66 | Housing, tax, death | Designer | Simulation |
| 68–77 | Starting workers, births, budgets | Designer | Simulation |
| 79–85 | Child workers | Designer | Simulation |
| 87–93 | The queen | Designer | Simulation |
| 95–116 | Starting buildings, levels, upgrades, collapse | Designer | Simulation |
| 118–120 | Time (5 minutes per day) | Simulation | Front-end |
| 122–150 | Tables and information to show | Front-end | Designer |
| 152–154 | SQLite persistence, autonomous v1 | Persistence | Simulation |

## How work flows

```
designer writes a rule / number (01)
        ↓
simulation implements it + unit tests (02) ──→ data contract updated (shared)
        ↓                                              ↓
persistence stores the new state (03)          front-end displays it (04)
        ↓                                              ↓
        └──────────────→ QA verifies both (05) ←───────┘
                               ↓
                    designer accepts or rejects
```

Front-end work does **not** wait for the simulation: build the screens against
mock snapshots first (see milestone M1 in brief 04).

## Current status

- The project has SwiftPM packages for the GameCore simulation engine, SQLite3
  persistence and the SwiftUI/SceneKit app. The engine↔UI contract is v14; risk
  levels follow D-417–D-425 and thematic building names follow D-426.
- The three packages currently declare 183 GameCore, 21 Persistence and 75 App
  tests. Neither Mac uses Xcode (D-400); build and test with SwiftPM and the
  Command Line Tools. See [shared/ui-feasibility.md](shared/ui-feasibility.md).
- **In progress:** implementation and playtesting continue; refer to the current
  specs and [shared/v1-build-plan.md](shared/v1-build-plan.md) for status.

## First-day checklist per role

- **Designer:** maintain decisions and specs; answer open rule questions and tune
  balance during playtests.
- **Simulation:** read 01 + 02 + the contract; use `engine-developer` for engine
  changes and tests.
- **Persistence:** read 03 + the contract; use `persistence-developer` for schema,
  save/load and migration changes.
- **Front-end:** read 04 + the contract; use `frontend-3d-developer` for App
  changes and verify with the build script.
- **QA:** read 05; use `qa-playtester` to extend scenarios and report test results.
