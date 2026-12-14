# Persistence

Each local game is stored in its own folder under
`~/Library/Application Support/A Perfect Little World/games/<game-id>/`:
`game.sqlite` and its `backups/` directory. Saves and backups are local and must
not be committed or synchronized. Inspect a save after quitting the app with `sqlite3 game.sqlite ".tables"`.

Schema v4 retains v1/v2/v3 saves, adds complete lightweight game-selection
metadata and stores a separate visitor profile for each saved game. The v3-to-v4
migration supplies the new-game visitor defaults for legacy saves. Visitor
profile changes can be written with `saveVisitorProfile(_:)`, or atomically
alongside an exact world save with `save(_:summary:visitorProfile:now:)`.
The v2-to-v3 migration preserves saved worlds and initializes summary fields from
available v2 metadata/save state. The serialized simulation world remains in the
existing `world_json` blob; visitor inventory, active gathering progress and
active crafting product/progress/starting levels are passed through unchanged.
`GameStore.listGames` does not decode the world blob. The app rebuilds
incomplete or stale summaries from the saved world when refreshing its game list,
without changing creation or last-played times. A legacy schema is backed up
before migration; reopening a current schema does not create a migration backup.
`GameStore.events(matching:)` accepts a plain
`EventQuery` (type, severity, subject ID, page size and cursor) and returns an
`EventPage` newest first. The `StoredEvent` API contains day/minute, type,
severity, optional display text, subject IDs and opaque structured-facts JSON;
Persistence imports no GameCore types. `GameStore.save(_:summary:now:)` accepts `GameSummaryData` on each save so village
name, population, season and game-over status stay in sync with day and
last-played time. The compatibility overload `save(_:now:)` keeps existing
summary fields and updates only day/time; App should migrate to the summary overload. `saveGameOver(_:summary:now:)` writes the terminal save and a
pinned `game-over-*.sqlite` backup that completed-day rotation never removes.
On reopening an ended game, the app verifies that a pinned copy contains the
exact saved state and summary and creates one if necessary. A failed backup is
reported; the already committed terminal save remains available for retry.
Completed-day backups are taken after their corresponding autosave and rotate
among at most five copies. Exact saves update the primary database without
displacing them. Migration backups use a separate prefix and do not consume
completed-day slots; they remain eligible for recovery.
`GameStore.createGame(in:name:now:)`, `listGames(in:)` and
`deleteGame(id:from:)` manage isolated game folders. Each listed `GameSummary`
provides `villageName` (also available as `name` for compatibility), `day`,
`population`, `season`, `lastPlayedAt` and `isGameOver`. `recoverCorruptGame(in:now:)` quarantines a damaged save in the *recovery
folder* and restores its newest valid backup. Opening/loading a corrupt source
never mutates it; callers can copy the source backups into a new independent
game folder, recover there, then load the restored copy. SQLite transactions
provide save atomicity; an interrupted transaction is rolled back by SQLite,
and temporary/journal sidecars are not treated as committed save data.

Run the Swift Testing suite from the repository root with the documented
Command Line Tools framework flags:

```sh
swift test --package-path Persistence \
  -Xswiftc -F -Xswiftc /Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -F -Xlinker /Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -rpath -Xlinker /Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -rpath -Xlinker /Library/Developer/CommandLineTools/Library/Developer/usr/lib
```
