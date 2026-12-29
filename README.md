# AI Game

An autonomous village simulation for macOS, written in Swift/SwiftUI. Workers
gather materials, learn skills, live in houses with shared budgets, and trade; a
queen spends money from the main building. One in-game day lasts 15 real minutes at speed 1.
Version 1 is an autonomous simulation with a village map and tables.

**Status: implementation in progress.** The SwiftPM packages `GameCore/`,
`Persistence/` and `App/` contain the simulation engine, local SQLite3 persistence
and a SwiftUI/SceneKit app. The active engine↔UI contract is v60; risk levels
follow D-417–D-425 ([spec](roles/specs/risk-level.md)) and thematic building names follow
D-426. Current verification and outstanding work are in the
[build plan](roles/shared/v1-build-plan.md). The
[HTML mockup](mockups/dorp-kaart-voorbeeld.html) remains a browser reference/demo;
it does not persist edits. The original request is [first-draft.md](first-draft.md);
work is split by role in [roles/](roles/). AI agents must read [AGENTS.md](AGENTS.md)
first.

The mockup also demonstrates seasons and weather with a temperature
next to the clock, wall and roof colour pickers plus a map-layout dropdown (standard + 5
alternatives per building type) in each building popup, and a
castle popup with eight rooms. Castle staff, jester placement and treasury
chests are specified in [roles/specs/castle-court.md](roles/specs/castle-court.md);
the mockup is not evidence that every app requirement is implemented.

## Map controls

Drag the overview or scroll with two fingers to pan. Click the map first to use
the arrow keys for panning. Use the zoom slider, pinch, mouse wheel or
Control-scroll to zoom. Enable **Street view** for a lower, fixed-angle view:
drag horizontally or twist with two fingers to turn; Shift-drag, two-finger
scroll or the arrow keys pan instead. Turning preserves follow; panning stops
following a person. Reset restores the overview, position and zoom. Street view
uses the map camera and works while following; it is not an interior or a
separate screen. Camera controls do not change simulation positions or routes.

Walk around is still under development. In game settings, an optional local
dialogue model can be enabled by selecting a trusted local `llama-completion`
executable and a GGUF model. Neither is included or downloaded by the game.
The adapter checks its resource limits and falls back to local example phrases
when the model cannot be used; currently it requires at least 8 GiB of physical
memory, so a 4 GB Mac uses the examples. Model output never performs game actions.
The [build plan](roles/shared/v1-build-plan.md#walk-around-feature-detailed-delivery-checklist)
tracks the remaining work and verification.

## Reusable AI agents

The six agents in `.github/agents/` cover engine, front end, persistence, QA,
specs and read-only review. On the Mac using OpenCode, run
`scripts/sync-agents.sh` to generate `.opencode/agents/`. Design decisions belong
to the designer, not sub-agents; agents must implement only decided rules.

## Server web-frontend sync (Linux host)

The macOS app (`App/`) is developed on the Mac. The Linux LAN server may only
update the web frontend (`WebClient/`, and `WebServer/` only when strictly
required for the same web contract/API/session change). It must never touch
`App/`.

Server-side scripts:

- `scripts/server-sync-web-frontend.sh` — pulls (`git pull --ff-only`), asks
  local OpenCode on the server to sync web frontend changes from pulled Mac
  frontend commits, checks that `App/` is untouched, then auto-commits only the
  resulting `WebClient/`/`WebServer/` changes (no push). It also instructs the
  run to use/update `roles/shared/ui-parity-manifest.md`.
- `scripts/server-sync-web-frontend-repeat.sh` — repeats the sync for large
  catch-ups until no web changes are produced.
- `scripts/server-sync-web-frontend-daily.sh` — cron-friendly wrapper with log
  + lock.

Manual run on the server:

```sh
APLW_FRONTEND_ROLE=server ./scripts/server-sync-web-frontend.sh
```

Daily cron example (server local time, 23:30):

```cron
30 23 * * * /pad/naar/A-perfect-little-word/scripts/server-sync-web-frontend-daily.sh
```

For unattended runs, configure OpenCode on the server to run autonomously (no
approval prompts blocking execution), and keep the server role scoped to web
frontend changes only. On the Linux server, install a server-only OpenCode
config (for example copy `scripts/opencode-server-config.example.jsonc` to
`~/.config/opencode/opencode.jsonc`) so tool permissions do not block/reject
automated runs. For OpenCode V1 use `"permission": "allow"` (or run with
`OPENCODE_RUN_ARGS="--auto"`); for V2 use the `permissions` array format shown
in the example file comments. If your OpenCode CLI needs explicit run flags, use
`OPENCODE_RUN_ARGS` or `OPENCODE_RUN_CMD` (see script `--help`).

To regenerate/run manifest-driven Playwright E2E after sync:
`APLW_RUN_WEB_E2E=1 APLW_WEB_BASE_URL=http://127.0.0.1:8700 APLW_FRONTEND_ROLE=server ./scripts/server-sync-web-frontend.sh --no-pull --current` (fixture is regenerated; tests run only when `APLW_RUN_WEB_E2E=1`).

## Requirements

- **One development Mac** for building and verification (D-469); the app
  supports macOS 14 or newer (D-27). The second Mac is not part of this process.
- **No Xcode** (decision 2026-12-07). Only the **Command Line Tools**
  (`xcode-select --install`) are needed: they build the Swift packages, run the
  tests and build the app with SwiftPM. UI language resources are bundled by
  SwiftPM from `App/Sources/APerfectLittleWorld/Resources`; Xcode is not needed
  to edit or build them. Add a language by creating
  `Resources/<locale>.lproj/Localizable.strings` and setting its
  `"language.name"` value to the language's native name. The app discovers the
  locale for Settings automatically; missing entries use English until
  translated. No Swift code change is needed to add a locale. The app is called
  **A Perfect Little World**, is for private use only, and never goes to the
  App Store.
- A **private** git remote for sharing source (decision D-26). Never make it
  public. Before the first push, confirm the remote's visibility is private; if
  it shows Public, stop and ask.

## Player descriptions

The [v1.0.0 overview](releases/v1.0.0/README.md) and
[player guide](releases/v1.0.0/Speluitleg.md) describe the intended game,
including horses, bus travel, restaurants and a seasonal feast. These features
are at different stages of development; the
[build plan](roles/shared/v1-build-plan.md) tracks implementation and validation.

## Documents

| File | Purpose |
|------|---------|
| [first-draft.md](first-draft.md) | Original request; do not edit |
| [roles/README.md](roles/README.md) | Team roles, ownership, workflow |
| [roles/01-game-designer.md](roles/01-game-designer.md) | Rules, open decisions, balance |
| [roles/specs/README.md](roles/specs/README.md) | Index of gameplay specifications |
| [roles/specs/chickens.md](roles/specs/chickens.md) | Coops, chickens, chicks and eggs |
| [roles/specs/crafted-goods.md](roles/specs/crafted-goods.md) | Crafted items, tools and open questions |
| [roles/specs/world-map-layout.md](roles/specs/world-map-layout.md) | Map, resources and discovery |
| [roles/specs/travel-distances.md](roles/specs/travel-distances.md) | Shared travel, distances and reachability |
| [roles/specs/gathering-discovery.md](roles/specs/gathering-discovery.md) | Gathering, resource discovery and open questions |
| [roles/specs/cats-and-mice.md](roles/specs/cats-and-mice.md) | Cat and mouse behavior |
| [roles/specs/balance.md](roles/specs/balance.md) | Confirmed values and open balance tables |
| [roles/02-simulation-developer.md](roles/02-simulation-developer.md) | Game logic and autonomy |
| [roles/03-persistence-developer.md](roles/03-persistence-developer.md) | SQLite save/load |
| [roles/04-front-end-developer.md](roles/04-front-end-developer.md) | SwiftUI screens |
| [roles/05-qa-playtester.md](roles/05-qa-playtester.md) | Tests and bug reports |
| [roles/shared/data-contract.md](roles/shared/data-contract.md) | Engine ↔ UI interface |
| [roles/shared/glossary.md](roles/shared/glossary.md) | Vocabulary |
| [roles/shared/ui-feasibility.md](roles/shared/ui-feasibility.md) | What the UI can do |
| [AGENTS.md](AGENTS.md) | Rules for AI coding agents |

## First-time setup on a Mac

1. Install the Command Line Tools if missing and check Swift:

   ```sh
   xcode-select --install   # skip if already installed
   swift --version
   ```

2. Clone the private repository:

   ```sh
   git clone <private-repo-url> ai-game
   cd ai-game
   ```

   The existing working copy already has `origin` configured. On a new Mac,
   clone that private repository; if you do not have the URL, ask the designer.
   Never point it at a public repository.

3. Build the SwiftPM app with `scripts/build-app.sh`; it creates or replaces
   `build/A Perfect Little World.app`, including its language and sound resources,
   which can be opened with `open`. The new bundle is staged and signed before
   replacing the existing app, so a failed build keeps the previous bundle.
   Its village icon is drawn locally by `scripts/draw-app-icon.swift` during the
   build; no Xcode asset catalog is needed.
   Tests are in GameCore, Persistence and App:

   ```sh
   swift test --package-path GameCore
   swift test --package-path Persistence
   ```

   With only the Command Line Tools, Swift Testing needs extra flags:

   ```sh
   D=/Library/Developer/CommandLineTools
   F=$D/Library/Developer/Frameworks; L=$D/Library/Developer/usr/lib
   swift test --package-path GameCore -Xswiftc -F -Xswiftc $F \
     -Xlinker -F -Xlinker $F -Xlinker -rpath -Xlinker $F -Xlinker -rpath -Xlinker $L
   swift test --package-path App -Xswiftc -F -Xswiftc $F \
     -Xlinker -F -Xlinker $F -Xlinker -rpath -Xlinker $F -Xlinker -rpath -Xlinker $L
   ```

## Daily workflow

```sh
git pull --rebase                 # start from the latest shared state
git switch -c feat/workers-table  # short-lived branch for real work
# ... edit ...
git add <files>
git commit -m "feat: add workers table"
git push -u origin feat/workers-table
```

Open a pull request (or merge locally after review), then delete the branch.
Keep `main` buildable. Pull again before starting the next task. Configure
`user.name` and `user.email` separately on each Mac.

## Never commit

There is currently no repository `.gitignore`; check staged files carefully and
never commit:

- Saves and databases for all game instances: `game.sqlite*`,
  `game.corrupt-*.sqlite`, `backups/`
- Build output: `DerivedData/`, `build/`, `.build/`, `.swiftpm/`, `*.app`
- Secrets: `.env`, certificates, provisioning profiles
- `.DS_Store`

Saves are **per machine** and are not synced by git. To reproduce a bug, close
the app, copy the save file manually, and note which Mac it came from.

## Version 1 scope

- Autonomous simulation; the player watches, pauses, changes speed, can rename
  entities and can adjust queen strictness (D-54/D-58).
- Village map and tables, including workers, houses, buildings and main building.
- SQLite persistence across launches.
- No runtime network access. The HTML mockup's add/remove controls do not by
  themselves define player actions in the finished game.

All game rules and open questions live in
[roles/01-game-designer.md](roles/01-game-designer.md). Do not implement a rule
that is not decided there; add a decision request instead.
