# v1 build plan (commands and steps)

Goal: build the real macOS v1 from the decided specs (through D-434).
`mockups/dorp-kaart-voorbeeld.html` stays untouched and working: it is the
front-end's visual reference. Never edit it as part of these steps unless a
design decision changes. Do not commit unless the user asks; never push to a
public remote (AGENTS.md rule 1).

Each step lists a goal, a command to run or give to an AI, and an exit check.

## Next build goal: markets and queen

Bring the market and queen features to a build-complete state before moving on
to unrelated v1 work. Existing decisions remain authoritative; review existing
implementation before replacing it and ask about genuinely undecided rules.

- [ ] Audit the market and queen decisions against the engine, persistence,
  contract, app and QA scenarios; identify existing coverage and remaining gaps.
- [ ] Complete market construction, stalls, seller presence, worker-first
  trading, pricing, reservations, physical delivery and market closure
  according to the decisions, including multiple markets and sold-out seller
  departure and recalculated closing (D-465–D-467).
  The implementation covers sold-out departure, retained proceeds,
  empty stalls and recalculated closing. Queen market travel is persisted and
  uses current closing times; complete edge-case and visual verification remains.
- [ ] Implement the queen's persisted daily schedule, actual room and journey,
  sequential market itinerary, shopping and return with purchases; handle
  non-market visits and market priority (D-435–D-445/D-454–D-461/D-463/D-464).
- [ ] Complete the decided castle court, bridge, jester and mood behaviour,
  and queen strictness and food-wage behaviour where still missing.
  Queen market crossings trigger the saved 60-minute bridge timer; animated
  opening/closing transitions and other crossings are not yet integrated.
- [ ] Connect actual queen location and activity to the map and relevant
  interiors and navigation. Where the current contract is insufficient, agree
  and version its changes before implementation.
- [ ] Add regression coverage for timing boundaries, multiple markets,
  interruptions, inventory and money conservation, save/reload and seeded
  determinism; update and execute relevant QA scenarios, including T-170,
  T-171 and T-174.

Exit: all applicable decided market and queen behaviour is implemented and
wired end-to-end, required package checks pass, and relevant real-window
behaviour is checked on this Mac. Record any genuinely blocked decisions or
unchecked behaviour explicitly rather than calling it complete. The second-Mac
check remains deferred until the rest of the work is finished.

## Status (2026-12-08, evening)

Estimate of the whole v1 build: **about 91% done**. Weights are my own rough
split by effort, not a measurement. Latest full runs: `GameCore` 184,
`Persistence` 21, `App` 77 tests. The App release executable builds; the
existing app bundle was not overwritten. The 100-day soaks include seeds 1,
12, 42 and 1337; starvation deaths remain possible under D-430/D-431.

| Step | Weight | Done | Status |
|------|-------:|-----:|--------|
| Design and specs (through D-434) | 10% | 100% | ✅ decisions recorded; some implementation details remain open |
| 0, 1, 5 Prerequisites, packages, `.app` build script | 5% | 100% | ✅ done |
| 2, 3 Rules and engine (`GameCore`) | 35% | 98% | 🔶 contract v15, animal routes, queen market travel and daily detail tracking; starvation remains possible |
| 4 Persistence (SQLite3) | 15% | 92% | 🔶 schema v3, summaries, pinned game-over backup, completed-day rotation and recovery tests |
| 6 Front-end (3D map, tables, popups, castle) | 25% | 95% | 🔶 interiors, animal routes and detail tables; visual and navigation checks remain |
| 7 Connect, QA and balance | 10% | 45% | 🔶 soaks, QA rounds, risk log; real-window checks open; second-Mac check deferred until completion |
| **Total** | 100% | **about 91%** | |

Done since the last update: decisions D-407…D-434 (risk levels, food and
market rules, answers to all open design questions, 4 days of starter food,
last market never collapses, 10 market stalls with 4 priority places); contract
v8…v14 (risk, route interpolation, explicit castle, animals, multiple markets,
and daily detail data); thematic building names (Dutch/English); smooth walking;
persistence schema v3 (game summaries, pinned game-over backup, completed-day
rotation, migrations and relaunch tests); event history and subscriptions; game
selection, language and strictness settings; house, school, castle, market,
playground, garden and workplace interiors; detail tables; animals on the 3D map.

Open items that decide the next percentage points:

- Decisions D-435–D-461 refine queen travel, meals and castle activities, the
  jester's mood effect, workplace capacity and risk-related purchasing. They
  are documented, but have not all been implemented or verified in the engine
  or app. Queen breakfast is allocated at 07:00, and the existing first-market
  schedule cannot depart before 07:30 (D-439/D-443). Contract v15 adds the
  persisted multi-market journey and outdoor location. Castle-room schedules
  now include meals, sleep and seeded room changes; non-market visits remain
  unimplemented.
- Engine: starvation remains possible. D-431's risk-calibration log diagnoses
  the earlier seed-12 death; later deaths and queen rescue mechanics still need
  playtesting. Stale design questions covered by D-427 have been marked with
  their decisions. Remaining `TODO(design)` entries need review; separate
  `TODO(implementation)` entries identify decided but incomplete behavior.
- Persistence: world is still one JSON blob; the five-backup rotation and crash
  recovery are tested in the package, not by a real crash.
- Front-end: house and school popups were opened using accessibility clicks, but
  visual appearance, castle and walking still need a real-window check. Some
  old-save history remains unavailable until tracked; exact room/bed positions,
  castle occupancy and playground occupants need further integration. The
  queen's activity button opens a supplied house, school, market or workplace
  target after the castle closes. The queen's actual market journey supplies
  the market target and outdoor map position. Castle navigation uses the
  scheduled room; non-market visits remain unimplemented. Popup transitions
  and map following need visual verification.
- QA: tests T-01…T-164 mostly not run by hand; balance is soak-tested only;
  OpenCode and Copilot recognising the agent files is untested. The second-Mac
  check is deferred until the work is finished.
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

Done: `Balance.swift`, `SeededRandom.swift` (SplitMix64), `WorldCalendar.swift` (seasons, weather, temperature, slip chance, D-402), `WorkRules.swift`. The risk-level balance is fixed for v1 (D-462); other `TODO(design)` choices still need review and playtests verify the agreed behavior.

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

Done (contract now v14): seeded starter world with roads and village square
(D-406), clock, weather, meals, starvation, job assignment, grid travel and
routes, gathering, hunting, production, market with automatic first market
(D-404/D-405), queen shopping, population (births, orphans, adoption), cats,
mice and chickens (partly), funded builder projects, road-frontage building,
upgrades, tool crafting/trading, house vacancy collapse.
Open: queen job overrides, tool-demand priority, need-based workplace
construction and capacity, child acceleration selection, and chicken foraging
edge cases. Remaining `TODO(design)` entries include housing-priority
calibration, animal-route weighting and some assignment and purchasing details;
do not confuse these with decided `TODO(implementation)` items.

## 4. Persistence — 🔶 in progress (wired to the app)

Done: `Persistence/` uses system SQLite3, schema v3, exact saves, completed-day
backups, pinned game-over backups, corrupt-file recovery, event history, game
summaries and multi-game selection. The world is stored as a JSON blob;
normalization and a real-crash recovery check remain open.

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
persistent event history and subscriptions, smooth route animation, rename and
colour pickers, load/autosave/new game, and building interiors.
Open: visual verification, D-347 navigation, and remaining snapshot-dependent
occupancy and historical detail data.

## 7. Connect and verify — 🔶 soaks only

```sh
swift test --package-path GameCore
swift test --package-path Persistence
swift test --package-path App   # same rpath flags as step 1
```
Then run the applicable QA brief (`roles/05-qa-playtester.md`: T-01…T-164,
30-day soak twice). Defer the copied-save check on the second Mac until the
work is finished. Report what could not be verified.

## Working rules for every AI session

- Read AGENTS.md first; stop and ask on a missing rule (add a `❓`).
- A contract change means: bump `schemaVersion`, update `WorldSnapshot.swift`,
  `MockWorldSnapshot.swift`, `data-contract.md` and `ui-feasibility.md`.
- Do not claim a test passes unless it ran.
