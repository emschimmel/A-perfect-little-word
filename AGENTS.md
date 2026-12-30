# AGENTS.md

Instructions for AI coding agents working in this repository. Read this first and
follow it for every task. It applies to the whole directory.

## What this project is

A macOS game written in Swift/SwiftUI: an autonomous village simulation. Workers
gather wood, iron and stone, process materials, learn skills, live in houses with
shared budgets, have children, and buy food. A queen spends money from the main
building. One in-game day lasts 5 real minutes. Version 1 is autonomous, with a
map, tables, pause/speed controls, optional renaming and queen-strictness setting.
SQLite persistence stores local game state across launches. Other
editing controls in the HTML mockup are for demonstration; they do not establish
player-controlled simulation rules.

**Current status: implementation in progress.** The repository has SwiftPM packages
for `GameCore/` (simulation engine, contract v48), `Persistence/` (local SQLite3)
and `App/` (SwiftUI app with a SceneKit map), plus `scripts/build-app.sh`. The
HTML mockup remains a browser reference/demo and does not persist edits. Risk
levels follow D-417–D-425 (`roles/specs/risk-level.md`); thematic building names
follow D-426. Current verification status is in `roles/shared/v1-build-plan.md`.

## Development machine and private repository

The project is developed on two Macs and shared through a **private git remote**
(decision D-26). A Linux LAN host may additionally run the web frontend (D-908).

| Machine | Role | Current setup |
|---------|------|---------------|
| Planning / designer Mac | Design and review; not involved in building or verification (D-469) | Command Line Tools only; no Xcode |
| Front-end Mac (daughter, this Mac) | Development, building and verification for the **macOS app** | Command Line Tools only, **no Xcode (by decision)**; the app is built with SwiftPM and a build script |
| Linux LAN server (web host) | Runs/updates the **web frontend** only (D-908). Not used for macOS app development. | Git + OpenCode + Swift toolchain + Node/npm/nginx as needed; uses `scripts/server-sync-web-frontend*.sh` |

The app supports macOS **14 or newer** (D-27). The runtime remains local-only,
with opt-in local-network multiplayer as a proposed exception in
[`roles/specs/multiplayer.md`](roles/specs/multiplayer.md) (D-764) and an
opt-in local-network web frontend alongside the macOS app (D-908). There is no
internet matchmaking or cloud storage. Git is only for moving source code.
Saves and databases stay local to each machine and are never committed.

## Read in this order

1. [`first-draft.md`](first-draft.md) — the original request. Do not edit it.
2. [`README.md`](README.md) — setup and daily git workflow for both machines.
3. [`roles/README.md`](roles/README.md) — team roles, ownership map, workflow.
4. The role brief for the area you are changing, e.g.
   [`01-game-designer.md`](roles/01-game-designer.md) for rules,
   [`02-simulation-developer.md`](roles/02-simulation-developer.md) for logic,
   [`03-persistence-developer.md`](roles/03-persistence-developer.md) for storage,
   [`04-front-end-developer.md`](roles/04-front-end-developer.md) for UI.
5. [`roles/shared/data-contract.md`](roles/shared/data-contract.md) — the only
   interface between simulation and UI.
6. [`roles/shared/glossary.md`](roles/shared/glossary.md) — vocabulary.
7. [`roles/shared/ui-feasibility.md`](roles/shared/ui-feasibility.md) — what the
   UI can and cannot do on macOS 14+.

The [gameplay spec index](roles/specs/README.md) includes separate specifications
for [travel and distances](roles/specs/travel-distances.md), gathering/discovery,
cats/mice and balance. Travel speed, routes and reachability are decided (D-392); do not infer them
from the mockup. Open implementation choices are recorded in the designer
brief; new rules need a new decision.

Precedence when documents disagree:

1. The decision log in `roles/01-game-designer.md` (for game rules).
2. `roles/shared/data-contract.md` (for the shape of UI data).
3. `first-draft.md` (original intent).
4. Everything else.

## Reusable AI agents

The six project agents in `.github/agents/` are `engine-developer`,
`frontend-3d-developer`, `persistence-developer`, `qa-playtester`, `spec-keeper`
and `code-reviewer`. For the Mac using OpenCode, run `scripts/sync-agents.sh` to
generate `.opencode/agents/`. Design decisions belong to the designer and the
decision log; sub-agents must not invent or silently decide game rules.

## Hard rules

1. **Git is private (D-26).** The source lives in a private remote; never make it
   public and never publish a build. Before pushing, confirm the remote is
   private; if it is public, stop and ask. Never commit saves, backups, secrets,
   build output, or personal Xcode state. Do not commit or push unless the user
   asks; when asked, make one focused commit and do not force-push or rewrite
   history. **Exception (Linux server web-sync only):** when
   `scripts/server-sync-web-frontend.sh` / `server-sync-web-frontend-daily.sh`
   runs on the Linux LAN host in server mode (`APLW_FRONTEND_ROLE=server`), it
   may create a local commit containing only the resulting `WebClient/` and/or
   `WebServer/` sync changes. It must never push, never rewrite history, and
   never commit `App/`, saves, secrets, or unrelated files. The draft's original
   "do not commit" line is superseded by D-26 — leave the draft itself unchanged.
2. **Do not edit `first-draft.md`.** It is the original request, kept as a
   historical record. Add clarifications to the role briefs and decision log
   instead.
3. **Do not invent game rules or balance numbers.** If a rule or number is
   missing, add a `❓`/decision to `roles/01-game-designer.md` and report it in
   your response. In code, use an explicit `TODO(design)` placeholder rather than
   a silent guess.
4. **Respect role boundaries.** Rules and numbers belong to the designer; the
   simulation owns game logic; persistence owns the database; the front-end owns
   SwiftUI; QA owns tests. Do not put game logic in the UI, and do not let
   `GameCore` import SwiftUI or SQLite.
5. **No internet or cloud runtime.** Runtime-network exceptions are local-only
   and opt-in: proposed local-network multiplayer in
   [`roles/specs/multiplayer.md`](roles/specs/multiplayer.md) (D-764), and a
   local-network web frontend alongside the preserved macOS app (D-908). No
   analytics, telemetry, third-party APIs, internet matchmaking or cloud saves.
   Do not implement these modes until their open rules are decided.
6. **Never store secrets.** No API keys, tokens, credentials, certificates, or
   `.env` files in the repo.
7. **Do not install Xcode, add package dependencies, or change the deployment
   target without asking.** Xcode will not be installed (user decision
   2026-12-07); build with SwiftPM and Command Line Tools only. SQLite is
   the system `SQLite3` library, not a package. The app never goes to the
   App Store and is never notarised; it is ad-hoc signed and run locally.
8. **Do not delete or overwrite user work**, including saves, screenshots, or
   uncommitted edits. If something looks stale or unfamiliar, inspect it first
   and ask.
9. **Ask before scope changes.** New screens, new building types, new resources,
   or changes to the data contract need a decision, not a drive-by edit.

## Environment facts

| Item | Value |
|------|-------|
| Planning Mac | macOS 26.6.2, arm64, Swift 6.3.3 |
| Front-end Mac | macOS 14 or newer, Command Line Tools only |
| macOS SDK here | 26.5 (Command Line Tools) |
| Xcode | **not used** — only `/Library/Developer/CommandLineTools` |
| App name | A Perfect Little World (bundle id `local.aperfectlittleworld`, local only) |
| Deployment target | macOS 14 or newer (verified against the API level) |
| Version control | private git remote (D-26), never public |
| Save location | per machine, under `~/Library/Application Support/A Perfect Little World/`; separate local games (D-210) |

Consequences:

- `swift build` produces the executable and `scripts/build-app.sh` wraps it in
  `A Perfect Little World.app` (Info.plist, ad-hoc `codesign --sign -`). Open it
  with `open`. This was verified with a spike: a SwiftUI window opens without
  Xcode. Do not attempt to install Xcode. **The agent must not run
  `scripts/build-app.sh`, create/replace an `.app` bundle, or launch the app
  unless the user explicitly asks it to.** The user builds and tests the app
  themselves; do not make a substitute release bundle in `build/`, a temporary
  directory, or the session folder.
- No SwiftUI Previews, no asset catalogs and no Interface Builder; use code,
  and put images in the bundle through the build script.
- Tests use Swift Testing with the extra flags from the README.
- Visual checks (screenshots compared with the mockup) are done by running the
  `.app` on the development Mac (D-469).

## Multi-machine workflow

1. The remote is the shared source of truth. Pull before starting work and push
   after a focused change. Use short-lived branches for anything larger than a
   typo fix.
2. If no remote is configured yet, **do not invent a URL**. Ask the designer for
   the private repository URL; `README.md` contains the setup commands.
3. Never commit:
   - all game saves and SQLite sidecars, `game.corrupt-*`, `backups/`
   - `DerivedData/`, `build/`, `.build/`, `.swiftpm/`
   - `xcuserdata/`, `*.xcuserstate`, `.DS_Store`
   - secrets, certificates, `.env`
   There is currently no repository `.gitignore`; check staged files explicitly
   and add appropriate ignore rules when the task calls for them.
4. Saves are per machine and are not synced by git. To reproduce a bug, copy the
   save file manually (with the app closed) and say which machine it came from.
5. A change is not done until it builds on the development Mac. Do not require
   a build or verification on the second Mac (D-469).
6. Configure git identity separately on each Mac; do not set global identity on
   someone else's account.

## Server web-frontend sync (Linux host, autonomous)

This is the only exception to the normal "Mac owns frontend" workflow: the Linux
LAN server may update the **web** frontend to follow Mac-frontend changes.

- **Ownership boundary:** this Mac remains the source of truth for the macOS app
  (`App/`). The server must never modify `App/` and must never change macOS
  behavior.
- **Allowed server-side edit scope:** `WebClient/` and, only when strictly
  required for the same web frontend contract/API/session behavior, `WebServer/`.
  Do not touch `GameCore/` or `Persistence/` unless explicitly requested for a
  concrete web-contract bug.
- **UI parity manifest:** `roles/shared/ui-parity-manifest.md` is the single
  parity spec (source = `App/`). When Mac UI changes, update the manifest in the
  same change. Server web-sync must read it before web UI changes and update
  affected `web_status`/notes/`test_id` rows after web UI changes.
- **Autonomous mode:** when running `scripts/server-sync-web-frontend.sh` or the
  daily wrapper on the server (`APLW_FRONTEND_ROLE=server`), work end-to-end
  without asking the user for validation. Do not pause for confirmation. Make the
  smallest safe assumption when something is ambiguous, record it briefly in the
  final report/output, and continue.
- **No rule invention:** never invent game rules or balance numbers. If a change
  depends on an undecided rule, keep web behavior neutral/compatible and report
  the missing decision.
- **Verification:** run the smallest relevant checks that exist (WebClient
  build/lint/tests; WebServer build only when touched). If a check cannot run,
  report it explicitly.
- **Git:** the sync script may auto-commit only the resulting `WebClient/` and/or
  `WebServer/` changes on the server. Never push, never rewrite history, never
  commit `App/` or unrelated files.
- **Daily automation:** use `scripts/server-sync-web-frontend-daily.sh` from
  cron/systemd on the Linux host. Configure OpenCode on that host with
  non-interactive permissions/autonomous execution so the run does not block on
  approval prompts. Use a server-only global OpenCode config on that Linux host
  (example: `scripts/opencode-server-config.example.jsonc` copied to
  `~/.config/opencode/opencode.jsonc`), not on this Mac.

## Architecture

The app, engine and persistence are SwiftPM packages. Keep this separation as
work continues:

```
ai-game/
├── AGENTS.md
├── README.md                    # setup + git workflow for both Macs
├── .gitignore
├── first-draft.md
├── roles/
├── GameCore/                    # Swift package: model, rules, engine, snapshots
│   ├── Sources/GameCore/        # Simulation, Population, Buildings, Economy,
│   │                            # Work, Farms, Visitors
│   └── Tests/GameCoreTests/     # Mirrors the source domain folders
├── Persistence/                 # Swift package: SQLite3 flat-file save/load, migrations
├── App/                         # SwiftPM package; one SwiftUI executable target
│   ├── Sources/APerfectLittleWorld/
│   │   ├── Application/         # App composition, controller, preferences, resources
│   │   ├── Features/
│   │   │   ├── Map/
│   │   │   ├── Telephone/
│   │   │   ├── WalkAround/
│   │   │   └── WorldViews/
│   │   └── Resources/
│   └── Tests/APerfectLittleWorldTests/
└── scripts/build-app.sh         # builds and signs A Perfect Little World.app
```

These are source folders within their existing SwiftPM targets, not separate
modules or Swift packages. Keep cross-domain types internal to the same module
unless a real package boundary is needed.

Data flow, one direction only:

```
GameEngine.advanceDay()
      ├──→ WorldSnapshot → SwiftUI view through GameController
      └──→ completed World → SQLite through persistence
```

- `GameCore` is pure Swift: no SwiftUI, no SQLite, no file I/O.
- Regelwaarden leven in `GameCore/Sources/GameCore/WorldEngine/Balance.swift` en zijn centraal configureerbaar via gesplitste YAML-bestanden in `Shared/Sources/Shared/Resources/rules/` (één bestand per domein, geladen bij app-start). Voeg instelbare waarden toe in het juiste domein-configbestand (en wire ze) in plaats van ze in code te verstoppen; behoud de D-log betekenis.
- App/start presets live in `Shared/Sources/Shared/Resources/game-config.yml` (`global` + `difficulties`).
- `scripts/start-values.md` is the balance-debug/test config source for `scripts/balance-debug.sh` (keep it); keep its start parameters aligned with the YAML start presets when they change.
- Randomness is seeded and the seed is saved; same state + same seed must produce
  the same next snapshot.
- IDs are `Int64`, allocated once, never reused.
- The database file lives under the current user's Application Support, with
  backups beside it. Never edit a user's save in place; copy it first.

## Build and test

GameCore and Persistence have Swift Testing suites. App regression tests live
under `App/Tests/APerfectLittleWorldTests/` and mirror their source groups under
`Application/` and `Features/<area>/`; they remain in the existing App test
target. Add and retain focused automated tests for decided behavior while
implementing a feature, even before interactive validation. Give them permanent,
descriptive names and update them if validation changes the agreed behavior.
Keep tests fast and focused: they must not be added to the app build or delay
feature development. Run the smallest relevant selection; keep lengthy soak
tests opt-in rather than part of ordinary builds or test runs. Automated tests
do not replace the user's interactive validation. With only the Command Line
Tools, `swift test` needs extra
framework/rpath flags (see README). Build and test commands:

```sh
swift test --package-path GameCore
swift test --package-path Persistence
swift test --package-path App
```

Package builds and tests may be run for code verification. Building, replacing,
or opening the packaged `.app` is user-controlled and requires an explicit
request; report when app-level interactive validation remains for the user.

The HTML mockup can be opened locally in a browser. The UI feasibility report
also records this Swift typecheck pattern:

```sh
SDK=$(xcrun --sdk macosx --show-sdk-path)
swiftc -typecheck -parse-as-library \
  -sdk "$SDK" -target arm64-apple-macosx14.0 <file>.swift
```

Do not claim tests pass unless you actually ran them. If a command cannot run on
the current machine, say so.

## Coding conventions

- Swift, macOS-only, SwiftUI for the app, SQLite for persistence.
- No third-party dependencies without approval; prefer system frameworks.
- UI reads `WorldSnapshot`; it never queries SQLite and never calls
  `advanceDay()`.
- Snapshots are immutable value types with stable array ordering (see the
  contract). Views never mutate them.
- Formatting, sorting and filtering are allowed in the UI. Capacity formulas,
  prices, starvation, wages, and eligibility are rules and belong to the engine.
- Keep the day loop deterministic; avoid unordered dictionary iteration in logic.
- Keep game rules out of view code and out of database code.
- Follow the glossary: **house** = residence, **workplace** = job building. Never
  use "worker building" for both.
- Money is an integer number of coins; resources are integer amounts; never show
  negatives.
- Match the existing document style when editing briefs: short sections, tables,
  checkboxes, no marketing language.

## Workflow for a task

For every area of work, not only the front-end, maintain an exact, categorised
task list in `roles/shared/v1-build-plan.md`. Put a status icon at the start of
each task, following that plan's legend. For routine progress updates, change
only the `Tijd` value of an existing item. Do not rewrite task text, status
icons, notes, dependencies, or add/remove/reorder rows as progress. Change
those fields only when the user explicitly asks for a build-plan edit. State
separately what is implemented, verified, still open or blocked; do not imply
visual acceptance or a successful check that has not happened.

For every feature/request, also report an exact build-plan overview in chat as
a table with at least: item, status (done/partial/open/blocked), rough time
estimate, and a short note/dependency. After presenting it, immediately execute
the safe items estimated under 5 minutes (unless blocked by a missing design
decision or explicit user stop), then report what was completed. Once an item
is fully done, leave its build-plan row unchanged unless the user explicitly
asks to edit the plan.

1. Identify which role owns the change; read that brief, the contract, and the
   relevant decisions.
2. Check the complete decision log and open decisions before coding. If
   your task depends on a blocking decision, stop and ask.
3. Make the smallest change that satisfies the brief.
4. If the data contract changes, bump `schemaVersion`, update the mock data and
   the feasibility report, and tell the user.
5. Add or expand focused tests during implementation for decided behavior;
   retain them and adjust them when interactive validation warrants it. Have
   the user validate the feature in the running app. Update QA scenarios
   ([`05-qa-playtester.md`](roles/05-qa-playtester.md)) when behaviour changes.
6. Verify: run the build/tests you can actually run; state what you could not
   verify and why.
7. Report changed files, decisions made, and anything blocked. Commit only when
   the user asks.

## Quality bar

- Every implemented rule traces back to a decision or a draft line.
- The simulation runs 30 in-game days without a crash, negative resources, or
  impossible states (see QA brief).
- Normal quit and game switching save the exact current state; crash recovery
  restores the latest successful save, and game over saves immediately
  (D-152/D-211). Verify on the development Mac.
- All four required tables show every column from lines 125–150 of the draft.
- A new viewer can tell who is doing what and whether the village is healthy.

## Facts not to get wrong

- One development Mac for building and verification (D-469); private git remote
  (D-26); minimum macOS 14 (D-27). No internet or cloud runtime; proposed LAN
  multiplayer and the LAN web frontend (D-908) are opt-in local exceptions, and
  saves stay local to each machine.
- One day = 5 real minutes; pause stops time; speed only changes how fast days
  pass, not what happens in a day.
- Breakfast ends at 06:30 and residents must return home by the 18:00 evening
  meal (D-167/D-293). Shared travel, distances and reachability are
  in `roles/specs/travel-distances.md`; a standard house-width is unaffected
  by zoom or house upgrades (D-200).
- A child may learn multiple skills; a child's age is their highest skill
  level. As soon as any skill reaches level 10 the child becomes an adult, and
  only adults may work (adults may work at skill level 1, D-77/D-343). Every
  skill has a hard maximum level of 40 (D-73).
- Houses: level 1 holds 2 residents, max 6 resident slots at max house level; max house level 10 (D-46). Storage capacity for currency/resources is infinite (D-47).
- Gathering/crafting buildings and farms: max level 20 and 1–5 worker slots
  according to D-78; main building: no maximum.
- Starter village: 4 adults (2 male, 2 female), 2 houses, 1 main building, 1
  school, one wood/iron/stone gatherer office, one hunting office, all level 1.
  The draft's starting list contains no farm or market.
- School exists at start and never collapses from disuse; markets collapse after 2
  unused days (D-31) except the last remaining market (D-432); a market has at most 10 sale places. Trading requires a market (D-33).
- Main building never collapses. A house collapses only when no workers live in it
  after 2 days with no one living in it (D-36). No house for 2 days → worker
  death; four consecutive missed meals → death regardless of money (D-165);
  the queen cannot die.
- A child normally needs an adult at home (D-37); D-104–D-106 specify a
  queen-directed transfer exception. An assigned adult prevents the separate
  one-day parentless death without adoption (D-334). Official adoption costs 100 coins paid to the queen and requires one
  day's food for all residents (D-45/D-109/D-110). See
  `roles/specs/population-lifecycle.md` for deadlines. No designated first teacher;
  appoint/volunteer when beneficial (D-38).
- Base rates: adult eats 10 food/day, child eats 5 food/day, queen eats 20
  food/day (D-39, D-43). At game start each starter house has food for 4 days for all
  its residents (2 adults = 80, D-429, superseding D-42) and the main
  building has 100 food (D-43). Gatherers get 20 resources/day (D-40); farm and
  crafting output use the per-worker D-76 formulas and D-342 main-building
  bonus, with 10 input per crafting
  worker when available.
- Names are randomly generated, optionally editable and at most 20
  user-perceived characters (D-58/D-64). Generated names contain no digits
  and are case-insensitively unique across named entities; player-chosen names
  may duplicate and contain digits or special characters but cannot be empty
  or whitespace-only (D-218–D-225).
- Chickens, coop capacity and eggs: see `roles/specs/chickens.md` and D-55/D-57.
  Mouse appearance and cat hunting: D-60/D-61. Each mouse seeks the nearest
  house with sufficient food, eats 5, or dies after two consecutive missed
  nights (D-178/D-179); worker hunting excludes chickens, cats, mice
  and farm animals, while fish are purely decorative (D-89).
- Gatherable objects start at four per kind; gathering uses two per worker/day
  and replenishment is specified in D-62. A worker's relevant skill affects
  discovery range (D-67), and actual gathering has a 1% skill-level-up roll at
  day's end (D-68). Resource-to-skill mapping is decided in D-71. Discovery
  and task choice are closed by D-393 and D-387. Crafting growth and
  automatic building upgrades are in D-72 and D-396. Do not implement guesses.
- Queen injects currency through purchases (D-44); gathering chests are another
  source (D-84). She buys only at markets, after workers, and is likely to buy
  remaining goods at day end (D-86). She has unlimited funds, no spending cap
  or shopping list, and wants to spend heavily regardless of her needs (D-91).
  See `roles/specs/crafted-goods.md` for crafted goods (D-79).
- School runs from daylight start to 14:15; playground play teaches nothing and
  is for school-age children after school. Children cannot buy at markets (D-87).
  Every child is school-age; assignment follows D-394.
- Version 1 is autonomous; optional naming and queen strictness are separate
  player settings (D-54/D-58). Strictness defaults to friendly; D-90 defines
  relative interventions. D-92 defines household child limits, relocation and
  extreme-strictness consequences; D-398 and D-389 settle triggers and birth-rule interactions.
- D-204–D-209 specify a complete local event history, language settings (all
  languages with translation files, D-909; not limited to Dutch/English),
  per-type severity and subscriptions, filters, and dismissible two-second
  side notifications. The current engine↔UI contract is v41; risk settings are
  represented in the snapshot under D-417–D-425, and generated thematic building
  names follow D-426.
- Seasons/weather are decided (20-day seasons starting in
  summer; temperature per season, 6-hour weather blocks, first at 03:00, nights
  10 °C colder; snow only in winter, heatwave only in summer, good weather
  always; slip chance 0% at 0 °C to 75% at −10 °C), per-building wall and roof
  colours, and a castle with eight rooms, staff, a jester and a treasury. See
  `roles/specs/seasons.md`, `building-customization.md` and `castle-court.md`.
  Castle staff, jester placement, chest rules and the map-layout dropdown are
  decided in D-366–D-375/D-468; the mockup does not prove app implementation.
- D-210–D-216 specify separate local games, exact saves on switching/normal
  quit, game selection and deletion, and reset of every setting except language
  when a new game starts.
