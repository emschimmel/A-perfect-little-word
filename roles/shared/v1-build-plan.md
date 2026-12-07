# v1 build plan (commands and steps)

Goal: build the real macOS v1 from the decided specs (all decided up to D-400).
`mockups/dorp-kaart-voorbeeld.html` stays untouched and working: it is the
front-end's visual reference. Never edit it as part of these steps unless a
design decision changes. Do not commit unless the user asks; never push to a
public remote (AGENTS.md rule 1).

Each step lists a goal, a command to run or give to an AI, and an exit check.

## 0. Prerequisites (user actions)

No Xcode (D-400). Only the Command Line Tools are needed.

| Need | Why | Check |
|------|-----|-------|
| Command Line Tools | Swift 6, SwiftPM, codesign | `swift --version` |
| Confirm the git remote is **private** | AGENTS.md rule 1 | `gh repo view --json isPrivate` |
| App name **A Perfect Little World**, bundle id `local.aperfectlittleworld` | Info.plist values; a bundle id is only a unique label, a local one is fine | decided (D-400) |

## 1. Baseline check (no Xcode needed)

```sh
cd GameCore && swift build
D=/Library/Developer/CommandLineTools; F=$D/Library/Developer/Frameworks; L=$D/Library/Developer/usr/lib
swift test -Xswiftc -F -Xswiftc $F -Xlinker -F -Xlinker $F -Xlinker -rpath -Xlinker $F -Xlinker -rpath -Xlinker $L
```
Exit: build ok, 3 contract tests pass (plain `swift test` fails without these flags on Command Line Tools).

## 2. Balance and rules in code (simulation developer, `GameCore`)

AI prompt: "Read AGENTS.md, roles/02-simulation-developer.md, roles/specs/README.md
and the decision log. In `GameCore/Sources/GameCore` add `Balance.swift` with
every number from the decisions (no magic numbers elsewhere), a seeded RNG
(`SplitMix64`, state saved), and `Calendar.swift` (day, 24 h clock, seasons per
D-345/D-390, weather per D-390). Add Swift Testing tests per spec. No SwiftUI, no
SQLite, no file I/O."
Exit: `swift test` passes; every constant cites a D-number.

## 3. Engine model and day loop

AI prompt: "Implement `World` (internal state) and `GameEngine.advance(minutes:)`
following the event order in D-397 and the specs: meals, travel on the grid
(D-392), gathering (D-393), jobs (D-387), production (D-396), market (D-388),
population (D-389), queen (D-398), school (D-394), chickens (D-395), cats and
mice, collapse rules. Produce `WorldSnapshot` (contract v5) via
`World.snapshot()`. Work spec by spec; one spec per pull request or commit."
Exit: 30 in-game days run without crash, negative resources or impossible
states (QA brief); same seed gives the same snapshot.

## 4. Persistence

```sh
mkdir -p Persistence && cd Persistence && swift package init --type library --name Persistence
```
AI prompt: "Read roles/03-persistence-developer.md and D-210–D-217. Implement the
SQLite save/load of `World` (system SQLite3, no third-party package; ask first if
one is wanted), migrations, five backups, exact save on switching and quit,
crash recovery, event history paging for `events(matching:)`. Never edit a save
in place."
Exit: round-trip test (save, load, compare snapshots); corrupt-file test.

## 5. App package and `.app` build script (AI)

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

## 6. Front-end (follow the mockup)

AI prompt: "Read roles/04-front-end-developer.md, roles/shared/ui-feasibility.md
and open mockups/dorp-kaart-voorbeeld.html in a browser as the visual reference.
Create `MockGameController` returning `MockWorldSnapshot.make()`, then build the
village map, the four tables, castle popup, building popups, clock with
temperature, settings (language Dutch/English, event subscriptions) and
notifications. The UI reads `WorldSnapshot` only; no game rules in views."
Exit: app runs on mock data; screenshots compared side by side with the mockup.
No SwiftUI Previews: run the `.app` to check.

## 7. Connect and verify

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
