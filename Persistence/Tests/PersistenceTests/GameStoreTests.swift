import Testing
import Foundation
@testable import Persistence

@Suite struct GameStoreTests {
    func tmp() -> URL {
        URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Persistence/.store-test-\(UUID().uuidString)")
    }
    let sample = SavedGame(day: 42, minuteOfDay: 615, rngSeed: UInt64.max, rngState: 99,
                           isPaused: true, speed: 2, worldJSON: Data("{\"a\":1}".utf8))

    @Test func roundTrip() throws {
        let dir = tmp(); defer { try? FileManager.default.removeItem(at: dir) }
        let store = try GameStore(folder: dir)
        #expect(throws: StoreError.self) { try store.load() }
        try store.save(sample)
        try store.save(sample)
        #expect(try store.load() == sample)
        #expect(try GameStore(folder: dir).load() == sample)   // reopen
    }

    @Test func backupsKeepNewestFive() throws {
        let dir = tmp(); defer { try? FileManager.default.removeItem(at: dir) }
        let store = try GameStore(folder: dir)
        try store.save(sample)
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
        #expect(try database.query("SELECT version FROM schema_version").first?.first == .int(2))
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
        try store.save(sample, now: date.addingTimeInterval(20))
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
            try store.save(sample)
            try store.makeBackup(now: Date(timeIntervalSince1970: 1_000))
            try store.save(SavedGame(day: 99, minuteOfDay: 1, rngSeed: 1, rngState: 2,
                                     isPaused: false, speed: 1, worldJSON: Data("new".utf8)))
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

}
