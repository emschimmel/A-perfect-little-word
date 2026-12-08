# v1 build plan (commands and steps)

Goal: build the real macOS v1 from the decided specs (all decided up to D-433).
`mockups/dorp-kaart-voorbeeld.html` stays untouched and working: it is the
front-end's visual reference. Never edit it as part of these steps unless a
design decision changes. Do not commit unless the user asks; never push to a
public remote (AGENTS.md rule 1).

Each step lists a goal, a command to run or give to an AI, and an exit check.

## Status (2026-12-08, evening)

Estimate of the whole v1 build: **about 91% done**. Weights are my own rough
split by effort, not a measurement. Tests (all run by me): `GameCore` 178,
`Persistence` 11, `App` 46.
100-day soaks on seeds 1, 12, 42 and 1337: no invariant failures; deaths by
starvation are still possible (D-430/D-431: seed 12 loses a resident on day 67).

| Step | Weight | Done | Status |
|------|-------:|-----:|--------|
| Design and specs (all decided, D-426) | 10% | 100% | ✅ done |
| 0, 1, 5 Prerequisites, packages, `.app` build script | 5% | 100% | ✅ done |
| 2, 3 Rules and engine (`GameCore`) | 35% | 98% | 🔶 contract v12, animals, markets with 10 stalls, risk levels done; extra markets have no own view; deaths still possible (D-430) |
| 4 Persistence (SQLite3) | 15% | 92% | 🔶 schema v3, game summaries, pinned game-over backup, relaunch test |
| 6 Front-end (3D map, tables, popups, castle) | 25% | 95% | 🔶 interiors, market popup, animals, detail tables; no popup seen in a real window |
| 7 Connect, QA and balance | 10% | 45% | 🔶 soaks, QA rounds, risk log; real-window and second-Mac checks open |
| **Total** | 100% | **about 91%** | |

Done since the last update: decisions D-407…D-433 (risk levels, food and
market rules, answers to all open design questions, 4 days of starter food,
last market never collapses, 10 market stalls with 4 priority places); contract
v8…v12 (risk, route interpolation, explicit castle, animals with routes, market
stalls); thematic building names (Dutch/English); smooth walking; persistence
schema v3 (game summaries, pinned game-over backup, v2→v3 migration, relaunch
test); event history and subscriptions; game selection, language and strictness
settings; house, school, castle, market, playground and garden popups; table
and detail parity; animals in the 3D map; `AGENTS.md`, `README.md` and the agent
files updated.

Open items that decide the next percentage points:

- Engine: the snapshot describes only the first market (several markets would
  need contract v13 and a rule for spreading sellers); a resident can still
  starve in a newly formed third house (seed 12, day 67, undiagnosed); animal
  house-side weight and arrival time at the market are `TODO(design)`; queen
  rescue mechanics follow D-419/D-420 only roughly.
- Persistence: world is still one JSON blob; the five-backup rotation and crash
  recovery are tested in the package, not by a real crash.
- Front-end: no popup or walking animation has been seen by me in a real window
  (screenshots fail); snapshot gaps: house cat names/count, animal
  details, workplace inventory/production, adult age, worker earnings, upgrade
  progress, playground occupants, exact room/bed positions.
- QA: tests T-01…T-164 mostly not run by hand; no second-Mac check; balance is
  soak-tested only; OpenCode and Copilot recognising the agent files is untested.
- Commit: nothing here is committed yet; the user commits.

## 0. Prerequisites (user actions) — ✅ done

No Xcode (D-400). Only the Command Line Tools are needed.

| Need | Why | Check |
|------|-----|-------|
| Command Line Tools | Swift 6, SwiftPM, codesign | `swift --version` |
| Confirm the git remote is **private** | AGENTS.md rule 1 | `gh repo view --json isPrivate` |
| App name **A Perfect Little World**, bundle id `local.aperfectlittleworld` | Info.plist values; a bundle id is only a unique label, a local one is fine | decided (D-400) |

## 1. Baseline check (no Xcode needed) — ✅ done

```sh
cd GameCore && swift build
D=/Library/Developer/CommandLineTools; F=$D/Library/Developer/Frameworks; L=$D/Library/Developer/usr/lib
swift test -Xswiftc -F -Xswiftc $F -Xlinker -F -Xlinker $F -Xlinker -rpath -Xlinker $F -Xlinker -rpath -Xlinker $L
```
Exit: build ok, contract tests pass (plain `swift test` fails without these flags on Command Line Tools).

## 2. Balance and rules in code (simulation developer, `GameCore`) — 🔶 mostly done

Done: `Balance.swift`, `SeededRandom.swift` (SplitMix64), `WorldCalendar.swift` (seasons, weather, temperature, slip chance, D-402), `WorkRules.swift`. Still to do: remaining balance numbers (some are `TODO(design)`), tuning after playtests.

AI prompt: "Read AGENTS.md, roles/02-simulation-developer.md, roles/specs/README.md
and the decision log. In `GameCore/Sources/GameCore` add `Balance.swift` with
every number from the decisions (no magic numbers elsewhere), a seeded RNG
(`SplitMix64`, state saved), and `Calendar.swift` (day, 24 h clock, seasons per
D-345/D-390, weather per D-390). Add Swift Testing tests per spec. No SwiftUI, no
SQLite, no file I/O."
Exit: `swift test` passes; every constant cites a D-number.

## 3. Engine model and day loop — 🔶 in progress

AI prompt: "Implement `World` (internal state) and `GameEngine.advance(minutes:)`
following the event order in D-397 and the specs: meals, travel on the grid
(D-392), gathering (D-393), jobs (D-387), production (D-396), market (D-388),
population (D-389), queen (D-398), school (D-394), chickens (D-395), cats and
mice, collapse rules. Produce `WorldSnapshot` (contract v5) via
`World.snapshot()`. Work spec by spec; one spec per pull request or commit."
Exit: 30 in-game days run without crash, negative resources or impossible
states (QA brief); same seed gives the same snapshot.

Done (contract now v7): seeded starter world with roads and village square
(D-406), clock, weather, meals, starvation, job assignment, grid travel and
routes, gathering, hunting, production, market with automatic first market
(D-404/D-405), queen shopping, population (births, orphans, adoption), cats,
mice and chickens (partly), funded builder projects, road-frontage building,
upgrades, tool crafting/trading, house vacancy collapse.
Open: remaining queen job overrides, tool allocation at the workplace,
chicken foraging groups. Several choices are marked
`TODO(design)` in code (reserve size, task durations, tie-breaks, priorities).

## 4. Persistence — 🔶 in progress (wired to the app)

Started: `Persistence/` package (system SQLite3 wrapper, `GameStore` with schema version, exact save, five backups, corrupt-file quarantine; 4 tests pass). The world is stored as a JSON blob until the engine exists; normalized tables, event history and multi-game selection are still to do.

```sh
mkdir -p Persistence && cd Persistence && swift package init --type library --name Persistence
```
AI prompt: "Read roles/03-persistence-developer.md and D-210–D-217. Implement the
SQLite save/load of `World` (system SQLite3, no third-party package; ask first if
one is wanted), migrations, five backups, exact save on switching and quit,
crash recovery, event history paging for `events(matching:)`. Never edit a save
in place."
Exit: round-trip test (save, load, compare snapshots); corrupt-file test.

## 5. App package and `.app` build script — ✅ done

AI prompt: "Add an `App/` Swift package (executable target `APerfectLittleWorld`,
SwiftUI, macOS 14, depends on local `GameCore` and `Persistence`) with a minimal
window showing `MockWorldSnapshot.make()`. Create `scripts/build-app.sh` that:
runs `swift build -c release --package-path App`, creates
`build/A Perfect Little World.app/Contents/{MacOS,Resources}`, copies the
executable, writes `Info.plist` (CFBundleName `A Perfect Little World`,
CFBundleIdentifier `local.aperfectlittleworld`, CFBundlePackageType `APPL`,
LSMinimumSystemVersion `14.0`, NSHighResolutionCapable), and runs
`codesign --force --sign - <app>`. No App Store, no notarisation."

```sh
scripts/build-app.sh && open "build/A Perfect Little World.app"
```
Exit: an empty window opens. Spike-verified: this works with Command Line Tools
only. First run of an unsigned-by-Apple app may need right-click > Open once.

## 6. Front-end (follow the mockup) — 🔶 in progress

AI prompt: "Read roles/04-front-end-developer.md, roles/shared/ui-feasibility.md
and open mockups/dorp-kaart-voorbeeld.html in a browser as the visual reference.
Create `MockGameController` returning `MockWorldSnapshot.make()`, then build the
3D village map (`roles/specs/map-3d.md`, SceneKit), the four tables, castle popup, building popups, clock with
temperature, settings (language Dutch/English, event subscriptions) and
notifications. The UI reads `WorldSnapshot` only; no game rules in views."
Exit: app runs on mock data; screenshots compared side by side with the mockup.
No SwiftUI Previews: run the `.app` to check.

Done: SceneKit 3D map (fixed oblique camera, pan/zoom, selection, roads and
square, seasons, day/night, three visual styles D-403), eight navigable castle
rooms, settings sheet, engine-driven snapshots (`--mock` for the mock), the four
tables, clock with temperature, pause/speed, entity details, follow mode,
session event log, route animation per cell.
Rename and colour pickers and load/autosave/new game are done.
Open: persistent event history and subscriptions,
language and strictness settings, smooth walking, interiors of other buildings,
detail parity with the mockup.

## 7. Connect and verify — 🔶 soaks only

```sh
swift test --package-path GameCore
swift test --package-path Persistence
swift test --package-path App   # same rpath flags as step 1
```
Then run the QA brief (`roles/05-qa-playtester.md`: T-01…T-164, 30-day soak
twice, copied-save check on both Macs). Report what could not be verified.

## Working rules for every AI session

- Read AGENTS.md first; stop and ask on a missing rule (add a `❓`).
- A contract change means: bump `schemaVersion`, update `WorldSnapshot.swift`,
  `MockWorldSnapshot.swift`, `data-contract.md` and `ui-feasibility.md`.
- Do not claim a test passes unless it ran.
