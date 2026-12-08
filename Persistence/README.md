# Persistence

Each local game is stored in its own folder under
`~/Library/Application Support/A Perfect Little World/games/<game-id>/`:
`game.sqlite` and its `backups/` directory. Saves and backups are local and must
not be committed or synchronized. Inspect a save after quitting the app with `sqlite3 game.sqlite ".tables"`.

Schema v2 retains v1 saves and adds immutable event history, event subjects,
and per-game index metadata. `GameStore.events(matching:)` accepts a plain
`EventQuery` (type, severity, subject ID, page size and cursor) and returns an
`EventPage` newest first. The `StoredEvent` API contains day/minute, type,
severity, optional display text, subject IDs and opaque structured-facts JSON;
Persistence imports no GameCore types. `GameStore.createGame(in:name:now:)`,
`listGames(in:)` and `deleteGame(id:from:)` manage isolated game folders.
`recoverCorruptGame(in:now:)` quarantines a damaged primary save and reports
whether the newest valid backup was restored.

Run the Swift Testing suite from the repository root with the documented
Command Line Tools framework flags:

```sh
swift test --package-path Persistence \
  -Xswiftc -F -Xswiftc /Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -F -Xlinker /Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -rpath -Xlinker /Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -rpath -Xlinker /Library/Developer/CommandLineTools/Library/Developer/usr/lib
```
