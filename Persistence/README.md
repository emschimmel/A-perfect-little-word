# Persistence

Each local game is stored in its own folder under
`~/Library/Application Support/A Perfect Little World/games/<game-id>/`:
`game.sqlite` and its `backups/` directory. Saves and backups are local and must
not be committed or synchronized. Inspect a save after quitting the app with `sqlite3 game.sqlite ".tables"`.

Schema v3 retains v1/v2 saves and adds complete lightweight game-selection metadata.
The v2-to-v3 migration preserves saved worlds and initializes summary fields from
available v2 metadata/save state. The serialized world remains in the existing
`world_json` blob; it is not decoded when listing games. `GameStore.events(matching:)` accepts a plain
`EventQuery` (type, severity, subject ID, page size and cursor) and returns an
`EventPage` newest first. The `StoredEvent` API contains day/minute, type,
severity, optional display text, subject IDs and opaque structured-facts JSON;
Persistence imports no GameCore types. `GameStore.save(_:summary:now:)` accepts `GameSummaryData` on each save so village
name, population, season and game-over status stay in sync with day and
last-played time. The compatibility overload `save(_:now:)` keeps existing
summary fields and updates only day/time; App should migrate to the summary overload. `saveGameOver(_:summary:now:)` writes the terminal save and a
pinned `game-over-*.sqlite` backup that completed-day rotation never removes.
`GameStore.createGame(in:name:now:)`, `listGames(in:)` and
`deleteGame(id:from:)` manage isolated game folders. Each listed `GameSummary`
provides `villageName` (also available as `name` for compatibility), `day`,
`population`, `season`, `lastPlayedAt` and `isGameOver`. `recoverCorruptGame(in:now:)`
quarantines a damaged primary save and reports whether the newest valid backup
was restored.

Run the Swift Testing suite from the repository root with the documented
Command Line Tools framework flags:

```sh
swift test --package-path Persistence \
  -Xswiftc -F -Xswiftc /Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -F -Xlinker /Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -rpath -Xlinker /Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -rpath -Xlinker /Library/Developer/CommandLineTools/Library/Developer/usr/lib
```
