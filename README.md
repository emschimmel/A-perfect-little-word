# AI Game

An autonomous village simulation for macOS, written in Swift/SwiftUI. Workers
gather materials, learn skills, live in houses with shared budgets, and trade; a
queen spends money from the main building. One in-game day lasts 5 real minutes.
Version 1 is a watch-it-sim built around four tables.

**Status: design phase.** There is no Xcode project or Swift source yet. The
original request is [first-draft.md](first-draft.md); the work is split by role in
[roles/](roles/). AI agents must read [AGENTS.md](AGENTS.md) first.

## Requirements

- **Two Macs**, both on macOS 14 or newer (decision D-27).
- **Xcode** on each Mac that builds or runs the app. It is not installed on either
  Mac yet. Install it from the App Store, launch it once, and accept its terms.
- **Command Line Tools** (`xcode-select --install`) for `swift test`; already
  present on the planning Mac.
- A **private** git remote for sharing source (decision D-26). Never make it
  public. Before the first push, confirm the remote's visibility is private; if
  it shows Public, stop and ask.

## Documents

| File | Purpose |
|------|---------|
| [first-draft.md](first-draft.md) | Original request; do not edit |
| [roles/README.md](roles/README.md) | Team roles, ownership, workflow |
| [roles/01-game-designer.md](roles/01-game-designer.md) | Rules, open decisions, balance |
| [roles/02-simulation-developer.md](roles/02-simulation-developer.md) | Game logic and autonomy |
| [roles/03-persistence-developer.md](roles/03-persistence-developer.md) | SQLite save/load |
| [roles/04-front-end-developer.md](roles/04-front-end-developer.md) | SwiftUI screens |
| [roles/05-qa-playtester.md](roles/05-qa-playtester.md) | Tests and bug reports |
| [roles/shared/data-contract.md](roles/shared/data-contract.md) | Engine ↔ UI interface |
| [roles/shared/glossary.md](roles/shared/glossary.md) | Vocabulary |
| [roles/shared/ui-feasibility.md](roles/shared/ui-feasibility.md) | What the UI can do |
| [AGENTS.md](AGENTS.md) | Rules for AI coding agents |

## First-time setup on a Mac

1. Install Xcode from the App Store and launch it once. Confirm the active
   developer directory points at Xcode:

   ```sh
   xcode-select -p          # should print /Applications/Xcode.app/Contents/Developer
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

3. Once the Xcode project exists, open `AIGame.xcodeproj` and run the `AIGame`
   scheme. Pure logic can be tested without Xcode:

   ```sh
   swift test --package-path GameCore
   ```

## Daily workflow (two Macs)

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

`.gitignore` covers these, but keep them in mind:

- Saves and databases: `game.sqlite*`, `game.corrupt-*.sqlite`, `backups/`
- Build output: `DerivedData/`, `build/`, `.build/`, `.swiftpm/`
- Personal Xcode state: `xcuserdata/`, `*.xcuserstate`
- Secrets: `.env`, certificates, provisioning profiles
- `.DS_Store`

Saves are **per machine** and are not synced by git. To reproduce a bug, close
the app, copy the save file manually, and note which Mac it came from.

## Version 1 scope

- Autonomous simulation; the player watches, pauses, and changes speed.
- Four tables: workers, houses, other buildings, main building.
- SQLite persistence across launches.
- No map, no complex graphics, no runtime network access.

All game rules and open questions live in
[roles/01-game-designer.md](roles/01-game-designer.md). Do not implement a rule
that is not decided there; add a decision request instead.
