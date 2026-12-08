import Testing
import Foundation
@testable import Persistence

@Suite struct GameStoreTests {
    func tmp() -> URL {
        URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Persistence/.store-test-\(UUID().uuidString)")
    }
    let sample = SavedGame(day: 42, minuteOfDay: 615, rngSeed: UInt64.max, rngState: 99,
                           isPaused: true, speed: 2, worldJSON: Data("{\"a\":1}".utf8))
    let summary = GameSummaryData(villageName: "Test village", population: 4, season: "summer")

    @Test func roundTrip() throws {
        let dir = tmp(); defer { try? FileManager.default.removeItem(at: dir) }
        let store = try GameStore(folder: dir)
        #expect(throws: StoreError.self) { try store.load() }
        try store.save(sample, summary: summary)
        try store.save(sample, summary: summary)
        #expect(try store.load() == sample)
        #expect(try GameStore(folder: dir).load() == sample)   // reopen
    }

    @Test func backupsKeepNewestFive() throws {
        let dir = tmp(); defer { try? FileManager.default.removeItem(at: dir) }
        let store = try GameStore(folder: dir)
        try store.save(sample, summary: summary)
        for i in 0..<7 { try store.makeBackup(now: Date(timeIntervalSince1970: Double(1_000 + i))) }
        let n = try FileManager.default.contentsOfDirectory(atPath: dir.appendingPathComponent("backups").path).count
        #expect(n == 5)
        let backup = try #require(store.latestBackup())
        let copy = tmp(); defer { try? FileManager.default.removeItem(at: copy) }
        try FileManager.default.createDirectory(at: copy, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: backup, to: copy.appendingPathComponent("game.sqlite"))
        #expect(try GameStore(folder: copy).load() == sample)
    }

    @Test func corruptFileIsReportedAndQuarantined() throws {
        let dir = tmp(); defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data("this is not a database at all, definitely not".utf8).write(to: dir.appendingPathComponent("game.sqlite"))
        #expect(throws: StoreError.self) { try GameStore(folder: dir) }
        try GameStore.quarantineCorrupt(folder: dir)
        let names = try FileManager.default.contentsOfDirectory(atPath: dir.path)
        #expect(names.contains { $0.hasPrefix("game.corrupt-") })
        let fresh = try GameStore(folder: dir)
        #expect(throws: StoreError.self) { try fresh.load() }
    }

    @Test func newerSchemaIsRefused() throws {
        let dir = tmp(); defer { try? FileManager.default.removeItem(at: dir) }
        _ = try GameStore(folder: dir)
        let db = try SQLiteDatabase(path: dir.appendingPathComponent("game.sqlite").path)
        try db.execute("UPDATE schema_version SET version = 99")
        #expect(throws: StoreError.self) { try GameStore(folder: dir) }
    }

    @Test func v1SaveMigratesAndRemainsLoadable() throws {
        let dir = tmp(); defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let database = try SQLiteDatabase(path: dir.appendingPathComponent("game.sqlite").path)
        try database.execute("CREATE TABLE schema_version(version INTEGER NOT NULL)")
        try database.execute("INSERT INTO schema_version(version) VALUES (1)")
        try database.execute("""
        CREATE TABLE game(id INTEGER PRIMARY KEY CHECK(id = 1), day INTEGER NOT NULL,
          minute_of_day INTEGER NOT NULL, rng_seed INTEGER NOT NULL, rng_state INTEGER NOT NULL,
          is_paused INTEGER NOT NULL, speed REAL NOT NULL, world_json BLOB NOT NULL, saved_at TEXT NOT NULL)
        """)
        try database.execute("INSERT INTO game VALUES (1, 8, 120, 10, 11, 0, 1, X'7B7D', '2026-01-01T00:00:00.000000Z')")
        let migrated = try GameStore(folder: dir)
        let loaded = try migrated.load()
        #expect(loaded.day == 8)
        #expect(loaded.minuteOfDay == 120)
        #expect(loaded.pendingMinutes == 0)
        #expect(try database.query("SELECT version FROM schema_version").first?.first == .int(3))
        #expect(try migrated.events().events.isEmpty)
    }

    @Test func eventsAreFilteredPagedNewestFirstAndAppendOnly() throws {
        let dir = tmp(); defer { try? FileManager.default.removeItem(at: dir) }
        let store = try GameStore(folder: dir)
        let earlier = try store.append(event: StoredEvent(day: 1, minuteOfDay: 30, type: "birth", severity: "normal", text: "A", subjectIDs: [7]))
        _ = try store.append(event: StoredEvent(day: 1, minuteOfDay: 30, type: "death", severity: "critical", text: "B", subjectIDs: [7, 9]))
        _ = try store.append(event: StoredEvent(day: 2, minuteOfDay: 5, type: "birth", severity: "normal", text: "C", subjectIDs: [9]))
        let first = try store.events(matching: EventQuery(pageSize: 1))
        #expect(first.events.map(\.text) == ["C"])
        let second = try store.events(matching: EventQuery(pageSize: 1, cursor: first.nextCursor))
        #expect(second.events.map(\.text) == ["B"])
        let filtered = try store.events(matching: EventQuery(type: "birth", severity: "normal", subjectID: 7))
        #expect(filtered.events.map(\.id) == [earlier.id])
        #expect(filtered.events.first?.subjectIDs == [7])
        #expect(throws: (any Error).self) {
            try SQLiteDatabase(path: dir.appendingPathComponent("game.sqlite").path)
                .execute("UPDATE events SET text = 'changed' WHERE id = ?", [.int(earlier.id)])
        }
    }

    @Test func gameIndexCreatesListsAndDeletesOnlySelectedGame() throws {
        let root = tmp(); defer { try? FileManager.default.removeItem(at: root) }
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let first = try GameStore.createGame(in: root, name: "First", now: date)
        let second = try GameStore.createGame(in: root, name: "Second", now: date.addingTimeInterval(10))
        let folder = root.appendingPathComponent(first.id)
        let store = try GameStore(folder: folder)
        try store.save(sample, summary: GameSummaryData(villageName: "First", population: 4, season: "summer"),
                       now: date.addingTimeInterval(20))
        let listed = try GameStore.listGames(in: root)
        #expect(listed.map(\.id) == [first.id, second.id])
        #expect(listed.first?.name == "First")
        #expect(listed.first?.day == sample.day)
        #expect(listed.first?.lastPlayedAt == date.addingTimeInterval(20))
        try GameStore.deleteGame(id: first.id, from: root)
        #expect(!FileManager.default.fileExists(atPath: folder.path))
        #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent(second.id).path))
        #expect(try GameStore.listGames(in: root).map(\.id) == [second.id])
    }

    @Test func recoveryQuarantinesCorruptFileAndRestoresNewestBackup() throws {
        let dir = tmp(); defer { try? FileManager.default.removeItem(at: dir) }
        var newestBackup: URL?
        func prepare() throws {
            let store = try GameStore(folder: dir)
            try store.save(sample, summary: summary)
            try store.makeBackup(now: Date(timeIntervalSince1970: 1_000))
            try store.save(SavedGame(day: 99, minuteOfDay: 1, rngSeed: 1, rngState: 2,
                                     isPaused: false, speed: 1, worldJSON: Data("new".utf8)), summary: summary)
            newestBackup = try store.makeBackup(now: Date(timeIntervalSince1970: 2_000))
        }
        try prepare()
        try Data("corrupt primary".utf8).write(to: dir.appendingPathComponent("game.sqlite"))
        let recovered = try GameStore.recoverCorruptGame(in: dir, now: Date(timeIntervalSince1970: 3_000))
        #expect(recovered.didRestore)
        #expect(recovered.quarantinedURL != nil)
        #expect(recovered.restoredBackupURL == newestBackup)
        #expect(try GameStore(folder: dir).load().day == 99)
        let names = try FileManager.default.contentsOfDirectory(atPath: dir.path)
        #expect(names.contains { $0.hasPrefix("game.corrupt-") })
    }


    @Test func v2SaveMigratesToV3WithIndexedSummary() throws {
        let root = tmp(); defer { try? FileManager.default.removeItem(at: root) }
        let dir = root.appendingPathComponent("legacy-v2")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let database = try SQLiteDatabase(path: dir.appendingPathComponent("game.sqlite").path)
        try database.execute("CREATE TABLE schema_version(version INTEGER NOT NULL)")
        try database.execute("INSERT INTO schema_version(version) VALUES (2)")
        try database.execute("""
        CREATE TABLE game(id INTEGER PRIMARY KEY CHECK(id = 1), day INTEGER NOT NULL,
          minute_of_day INTEGER NOT NULL, rng_seed INTEGER NOT NULL, rng_state INTEGER NOT NULL,
          is_paused INTEGER NOT NULL, speed REAL NOT NULL, world_json BLOB NOT NULL,
          saved_at TEXT NOT NULL, pending_minutes REAL NOT NULL DEFAULT 0)
        """)
        try database.execute("INSERT INTO game VALUES (1, 12, 73, 4, 5, 0, 2, X'7B7D', '2026-01-02T03:04:05.000000Z', 0)")
        try database.execute("""
        CREATE TABLE game_metadata(id INTEGER PRIMARY KEY CHECK(id = 1), game_id TEXT NOT NULL,
          name TEXT NOT NULL, created_at TEXT NOT NULL, last_played_at TEXT NOT NULL)
        """)
        try database.execute("INSERT INTO game_metadata VALUES (1, 'legacy-v2', 'Old village', '2026-01-01T00:00:00.000000Z', '2026-01-01T00:00:00.000000Z')")

        let store = try GameStore(folder: dir)
        let loaded = try store.load()
        #expect(loaded.day == 12)
        #expect(loaded.minuteOfDay == 73)
        #expect(loaded.worldJSON == Data("{}".utf8))
        let index = try #require(GameStore.listGames(in: root).first)
        #expect(index.villageName == "Old village")
        #expect(index.day == 12)
        #expect(index.population == 0)
        #expect(index.season.isEmpty)
        #expect(!index.isGameOver)
        #expect(index.lastPlayedAt == ISO8601DateFormatter().date(from: "2026-01-02T03:04:05Z"))
        #expect(try database.query("SELECT version FROM schema_version").first?.first == .int(3))
    }

    @Test func gameOverSaveUpdatesSummaryAndPinnedBackupSurvivesRotation() throws {
        let root = tmp(); defer { try? FileManager.default.removeItem(at: root) }
        let game = try GameStore.createGame(in: root, name: "Village", now: Date(timeIntervalSince1970: 1_000))
        let store = try GameStore(folder: root.appendingPathComponent(game.id))
        let finalState = SavedGame(day: 7, minuteOfDay: 905, rngSeed: 17, rngState: 18,
                                   isPaused: true, speed: 5, worldJSON: Data("{\"complete\":true}".utf8))
        let finalTime = Date(timeIntervalSince1970: 2_000)
        let pinned = try store.saveGameOver(finalState,
            summary: GameSummaryData(villageName: "Autumn Vale", population: 0, season: "autumn"), now: finalTime)
        #expect(try store.load() == finalState)
        #expect(pinned.lastPathComponent.hasPrefix("game-over-"))
        for offset in 1...7 {
            try store.save(SavedGame(day: 7 + offset, minuteOfDay: 0, rngSeed: 17, rngState: 18,
                                     isPaused: true, speed: 1, worldJSON: Data("next".utf8)),
                           summary: GameSummaryData(villageName: "Autumn Vale", population: 0, season: "autumn", isGameOver: true),
                           now: finalTime.addingTimeInterval(Double(offset)))
            try store.makeBackup(now: finalTime.addingTimeInterval(Double(offset)))
        }
        #expect(FileManager.default.fileExists(atPath: pinned.path))
        let backups = try FileManager.default.contentsOfDirectory(atPath: store.backupsURL.path)
        #expect(backups.filter { $0.hasPrefix("game-") && !$0.hasPrefix("game-over-") }.count == GameStore.maxBackups)
        #expect(backups.filter { $0.hasPrefix("game-over-") }.count == 1)
        let summary = try #require(GameStore.listGames(in: root).first)
        #expect(summary.villageName == "Autumn Vale")
        #expect(summary.day == 14)
        #expect(summary.population == 0)
        #expect(summary.season == "autumn")
        #expect(summary.isGameOver)
        #expect(summary.lastPlayedAt == finalTime.addingTimeInterval(7))
        #expect(store.latestBackup()?.lastPathComponent.hasPrefix("game-") == true)
    }


    @Test func legacySaveOverloadPreservesExistingIndexMetadata() throws {
        let root = tmp(); defer { try? FileManager.default.removeItem(at: root) }
        let dir = root.appendingPathComponent("legacy")
        let store = try GameStore(folder: dir)
        try store.save(sample, summary: GameSummaryData(villageName: "Keep Me", population: 3,
                                                        season: "winter", isGameOver: true))
        let next = SavedGame(day: 43, minuteOfDay: 700, rngSeed: 20, rngState: 21,
                             isPaused: false, speed: 1, worldJSON: Data("legacy".utf8))
        try store.save(next, now: Date(timeIntervalSince1970: 2_500))
        let summary = try #require(GameStore.listGames(in: root).first)
        #expect(summary.villageName == "Keep Me")
        #expect(summary.population == 3)
        #expect(summary.season == "winter")
        #expect(summary.isGameOver)
        #expect(summary.day == 43)
    }

}
