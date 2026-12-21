import Testing
import Foundation
@testable import Persistence

@Suite struct GameStoreTests {
    func tmp() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("Persistence-store-test-\(UUID().uuidString)")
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

    @Test func summaryReadsPreserveTypeChecksAndTerminalFlagSemantics() throws {
        let dir = tmp(); defer { try? FileManager.default.removeItem(at: dir) }
        let store = try GameStore(folder: dir)
        try store.save(sample, summary: summary)
        try store.db.execute("UPDATE game_metadata SET is_game_over = 2 WHERE id = 1")
        do {
            try store.makeGameOverBackup()
            Issue.record("Only the exact terminal flag may be pinned.")
        } catch StoreError.corrupt(let message) {
            #expect(message == "Cannot pin a non-terminal game")
        }
        try store.save(sample)
        #expect(try store.db.scalar("SELECT is_game_over FROM game_metadata WHERE id = 1") == .int(1))

        try store.db.execute("UPDATE game_metadata SET population = 'invalid' WHERE id = 1")
        var changed = sample
        changed.day += 1
        do {
            try store.save(changed)
            Issue.record("A non-integer population must be rejected.")
        } catch StoreError.corrupt(let message) {
            #expect(message == "Missing game summary metadata")
        }
        do {
            try store.makeGameOverBackup()
            Issue.record("A non-integer population must not be pinned.")
        } catch StoreError.corrupt(let message) {
            #expect(message == "Cannot pin a non-terminal game")
        }
        #expect(try store.load() == sample)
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

    @Test func backupRotationOrdersSavesWithinSameMillisecond() throws {
        let dir = tmp(); defer { try? FileManager.default.removeItem(at: dir) }
        let store = try GameStore(folder: dir)
        var backups: [URL] = []
        for i in 0..<7 {
            var value = sample
            value.day = i + 1
            try store.save(value, summary: summary)
            backups.append(try store.makeBackup(now: Date(timeIntervalSince1970: 1_000 + Double(i) / 1_000_000)))
        }
        #expect(!FileManager.default.fileExists(atPath: backups[0].path))
        #expect(!FileManager.default.fileExists(atPath: backups[1].path))
        for backup in backups.dropFirst(2) { #expect(FileManager.default.fileExists(atPath: backup.path)) }
    }

    @Test func extractedHelpersKeepMetadataAndBackupConventionsConsistent() throws {
        let dir = tmp(); defer { try? FileManager.default.removeItem(at: dir) }
        let store = try GameStore(folder: dir)
        try store.save(sample, summary: summary)
        try store.append(event: StoredEvent(day: 1, minuteOfDay: 30, type: "test", severity: "info", text: "probe"))

        // Save and event metadata use the same parseable timestamp format.
        let savedAt = try #require(SQLiteRow.string(try store.db.scalar("SELECT saved_at FROM game WHERE id = 1")))
        let eventAt = try #require(SQLiteRow.string(try store.db.scalar("SELECT created_at FROM events ORDER BY id DESC LIMIT 1")))
        for stamp in [savedAt, eventAt] {
            #expect(stamp.contains("T") && stamp.hasSuffix("Z"))
            #expect(SaveTimestamp.date(from: stamp) != nil)
        }

        // Backup names are classified with the same prefixes used to create them.
        let now = Date(timeIntervalSince1970: 1_000.123456)
        let names = [GameStorePaths.BackupKind.completedDay, .gameOver, .migration].map {
            GameStorePaths.backupFileName(prefix: GameStorePaths.backupPrefix(for: $0), now: now)
        }
        #expect(GameStorePaths.isCompletedDayBackup(names[0]))
        #expect(!GameStorePaths.isCompletedDayBackup(names[1]))
        #expect(GameStorePaths.isGameOverBackup(names[1]))
        #expect(GameStorePaths.isRecoveryBackupCandidate(names[2]))

        // Typed accessors reject type mismatches rather than returning a coerced value.
        let row: [SQLValue] = [.int(7), .text("seven"), .blob(Data([7])), .real(7)]
        #expect(row.int64(at: 0) == 7)
        #expect(row.string(at: 1) == "seven")
        #expect(row.data(at: 2) == Data([7]))
        #expect(row.double(at: 3) == 7)
        #expect(row.int64(at: 1) == nil)
        #expect(SQLiteRow.int64(nil) == nil)
    }

    @Test func rejectedCompletedDayBackupDoesNotDisplaceValidCopies() throws {
        let dir = tmp(); defer { try? FileManager.default.removeItem(at: dir) }
        let store = try GameStore(folder: dir)
        try store.save(sample, summary: summary)
        for i in 0..<5 {
            try store.makeBackup(for: sample, summary: summary, now: Date(timeIntervalSince1970: Double(1_000 + i)))
        }
        let before = Set(try FileManager.default.contentsOfDirectory(atPath: store.backupsURL.path))
        var stale = sample
        stale.day += 1
        #expect(throws: StoreError.self) {
            try store.makeBackup(for: stale, summary: summary, now: Date(timeIntervalSince1970: 2_000))
        }
        #expect(Set(try FileManager.default.contentsOfDirectory(atPath: store.backupsURL.path)) == before)
    }

    @Test func corruptFileIsReportedAndPreserved() throws {
        let dir = tmp(); defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data("this is not a database at all, definitely not".utf8).write(to: dir.appendingPathComponent("game.sqlite"))
        #expect(throws: StoreError.self) { try GameStore(folder: dir) }
        #expect(try Data(contentsOf: dir.appendingPathComponent("game.sqlite")) == Data("this is not a database at all, definitely not".utf8))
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
        #expect(try database.query("SELECT version FROM schema_version").first?.first == .int(4))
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


    @Test func v2SaveMigratesToV4WithIndexedSummary() throws {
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

        let store = try GameStore(folder: dir, backupBeforeMigration: true)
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
        #expect(try database.query("SELECT version FROM schema_version").first?.first == .int(4))
        let backups = try FileManager.default.contentsOfDirectory(atPath: store.backupsURL.path)
        let migration = try #require(backups.first { $0.hasPrefix("migration-") })
        let beforeMigration = try SQLiteDatabase(path: store.backupsURL.appendingPathComponent(migration).path,
                                                 readOnly: true, immutable: true)
        #expect(try beforeMigration.query("SELECT version FROM schema_version").first?.first == .int(2))
        for i in 0..<7 { try store.makeBackup(now: Date(timeIntervalSince1970: Double(1_000 + i))) }
        #expect(FileManager.default.fileExists(atPath: store.backupsURL.appendingPathComponent(migration).path))
        #expect(try FileManager.default.contentsOfDirectory(atPath: store.backupsURL.path).filter { $0.hasPrefix("game-") }.count == 5)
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
        let pinnedDB = try SQLiteDatabase(path: pinned.path, readOnly: true, immutable: true)
        #expect(try pinnedDB.query("SELECT day, minute_of_day, rng_seed, rng_state, is_paused, speed, world_json FROM game WHERE id = 1").first ==
                [.int(7), .int(905), .int(17), .int(18), .int(1), .real(5), .blob(finalState.worldJSON)])
        #expect(try pinnedDB.query("SELECT village_name, day, population, season, is_game_over FROM game_metadata WHERE id = 1").first ==
                [.text("Autumn Vale"), .int(7), .int(0), .text("autumn"), .int(1)])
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

    @Test func summaryRebuildPreservesTimestampsAndRejectsStaleWorld() throws {
        let root = tmp(); defer { try? FileManager.default.removeItem(at: root) }
        let created = Date(timeIntervalSince1970: 1_000)
        let savedAt = Date(timeIntervalSince1970: 2_000)
        let game = try GameStore.createGame(in: root, name: "Old", now: created)
        let store = try GameStore(folder: root.appendingPathComponent(game.id))
        try store.save(sample, summary: summary, now: savedAt)
        let rebuilt = GameSummaryData(villageName: "Actual", population: 3, season: "winter", isGameOver: true)
        try store.refreshSummary(for: sample, summary: rebuilt)
        let entry = try #require(GameStore.listGames(in: root).first)
        #expect(entry.villageName == "Actual" && entry.population == 3 && entry.season == "winter" && entry.isGameOver)
        #expect(entry.createdAt == created && entry.lastPlayedAt == savedAt && entry.day == sample.day)
        var stale = sample
        stale.day += 1
        #expect(throws: StoreError.self) { try store.refreshSummary(for: stale, summary: summary) }
        #expect(try store.load() == sample)
        #expect(try GameStore.listGames(in: root).first == entry)
    }

    @Test func gameOverBackupFailureIsReportedAndCanBeRetried() throws {
        let root = tmp(); defer { try? FileManager.default.removeItem(at: root) }
        let game = try GameStore.createGame(in: root, name: "Village")
        let store = try GameStore(folder: root.appendingPathComponent(game.id))
        try store.save(sample, summary: summary)
        #expect(throws: StoreError.self) { try store.makeGameOverBackup() }
        try Data("blocks backup directory".utf8).write(to: store.backupsURL)
        #expect(throws: (any Error).self) { try store.saveGameOver(sample, summary: summary) }
        #expect(try store.load() == sample)
        #expect(try GameStore.listGames(in: root).first?.isGameOver == true)
        try FileManager.default.removeItem(at: store.backupsURL)
        let pinned = try store.saveGameOver(sample, summary: summary)
        #expect(FileManager.default.fileExists(atPath: pinned.path))
        var stale = sample
        stale.day += 1
        #expect(throws: StoreError.self) { try store.makeGameOverBackup(for: stale, summary: summary) }
        #expect(try FileManager.default.contentsOfDirectory(atPath: store.backupsURL.path)
            .filter { $0.hasPrefix("game-over-") }.count == 1)
    }

    @Test func legacyPinnedBackupIsRetainedButDoesNotStandInForCurrentTerminalState() throws {
        let root = tmp(); defer { try? FileManager.default.removeItem(at: root) }
        let game = try GameStore.createGame(in: root, name: "Village")
        let store = try GameStore(folder: root.appendingPathComponent(game.id))
        try store.save(sample, summary: summary)
        try FileManager.default.createDirectory(at: store.backupsURL, withIntermediateDirectories: true)
        let legacy = store.backupsURL.appendingPathComponent("game-over-old.sqlite")
        let db = try SQLiteDatabase(path: legacy.path)
        try db.execute("CREATE TABLE schema_version(version INTEGER NOT NULL)")
        try db.execute("INSERT INTO schema_version VALUES (2)")
        #expect(try !store.hasGameOverBackup(for: sample, summary: summary))
        let pinned = try store.saveGameOver(sample, summary: summary)
        #expect(try store.hasGameOverBackup(for: sample, summary: summary))
        #expect(FileManager.default.fileExists(atPath: legacy.path))
        #expect(FileManager.default.fileExists(atPath: pinned.path))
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


    @Test func truncatedDatabaseCanRestoreNewestBackupWithoutOverwritingOriginal() throws {
        let dir = tmp(); defer { try? FileManager.default.removeItem(at: dir) }
        func writeBackups() throws {
            let store = try GameStore(folder: dir)
            for day in 1...7 {
                let value = SavedGame(day: day, minuteOfDay: day * 10, rngSeed: 1, rngState: UInt64(day),
                                      isPaused: false, speed: 1, worldJSON: Data("day-\(day)".utf8))
                try store.save(value, summary: GameSummaryData(villageName: "Crash Test", population: day, season: "winter"),
                               now: Date(timeIntervalSince1970: Double(day * 100)))
                try store.makeBackup(now: Date(timeIntervalSince1970: Double(day * 100)))
            }
        }
        try writeBackups()
        let backupNames = try FileManager.default.contentsOfDirectory(atPath: dir.appendingPathComponent("backups").path)
        #expect(backupNames.filter { $0.hasPrefix("game-") }.count == GameStore.maxBackups)
        let main = dir.appendingPathComponent("game.sqlite")
        let bytes = try Data(contentsOf: main)
        try Data(bytes.prefix(32)).write(to: main)

        #expect(throws: StoreError.self) { try GameStore(folder: dir) }
        #expect(try Data(contentsOf: main) == Data(bytes.prefix(32)))
        let recoveryFolder = dir.appendingPathComponent("recovered", isDirectory: true)
        try FileManager.default.createDirectory(at: recoveryFolder, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: main, to: recoveryFolder.appendingPathComponent("game.sqlite"))
        try FileManager.default.copyItem(at: dir.appendingPathComponent("backups"),
                                         to: recoveryFolder.appendingPathComponent("backups"))
        let recovery = try GameStore.recoverCorruptGame(in: recoveryFolder)
        #expect(recovery.didRestore)
        let loaded = try GameStore(folder: recoveryFolder).load()
        #expect(loaded.day == 7)
        #expect(loaded.worldJSON == Data("day-7".utf8))
        #expect(try Data(contentsOf: main) == Data(bytes.prefix(32)))
        #expect(try FileManager.default.contentsOfDirectory(atPath: recoveryFolder.path).contains { $0.hasPrefix("game.corrupt-") })
    }

    @Test func leftoverCrashJournalAndTemporaryFileDoNotReplaceCommittedSave() throws {
        let dir = tmp(); defer { try? FileManager.default.removeItem(at: dir) }
        let committed = SavedGame(day: 21, minuteOfDay: 700, rngSeed: 11, rngState: 12,
                                  isPaused: true, speed: 2, worldJSON: Data("committed".utf8))
        func saveAndBackup() throws {
            let store = try GameStore(folder: dir)
            try store.save(committed, summary: GameSummaryData(villageName: "Crash Test", population: 2, season: "spring"))
            try store.makeBackup(now: Date(timeIntervalSince1970: 2_100))
        }
        try saveAndBackup()
        let primary = dir.appendingPathComponent("game.sqlite")
        let committedBytes = try Data(contentsOf: primary)
        try Data(committedBytes.prefix(32)).write(to: primary)
        try Data().write(to: dir.appendingPathComponent("game.sqlite-journal"))
        try Data("partial next save".utf8).write(to: dir.appendingPathComponent("game.sqlite.tmp"))
        #expect(throws: StoreError.self) { try GameStore(folder: dir) }
        let recoveryFolder = dir.appendingPathComponent("crash-recovery", isDirectory: true)
        try FileManager.default.createDirectory(at: recoveryFolder, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: primary, to: recoveryFolder.appendingPathComponent("game.sqlite"))
        try FileManager.default.copyItem(at: dir.appendingPathComponent("backups"),
                                         to: recoveryFolder.appendingPathComponent("backups"))
        try Data().write(to: recoveryFolder.appendingPathComponent("game.sqlite-journal"))
        try Data("partial next save".utf8).write(to: recoveryFolder.appendingPathComponent("game.sqlite.tmp"))
        let result = try GameStore.recoverCorruptGame(in: recoveryFolder)
        #expect(result.didRestore)
        #expect(try GameStore(folder: recoveryFolder).load() == committed)
        #expect(result.quarantinedURL?.lastPathComponent.hasPrefix("game.corrupt-") == true)
        #expect(!FileManager.default.fileExists(atPath: recoveryFolder.appendingPathComponent("game.sqlite-journal").path))
        #expect(FileManager.default.fileExists(atPath: recoveryFolder.appendingPathComponent("game.sqlite.tmp").path))
        #expect(try Data(contentsOf: primary) == Data(committedBytes.prefix(32)))
    }

    @Test func crashSnapshotKeepsUncheckpointedCommitAndDropsOpenTransaction() throws {
        let root = tmp(); defer { try? FileManager.default.removeItem(at: root) }
        let live = root.appendingPathComponent("live")
        let crashedRoot = root.appendingPathComponent("crashed")
        let crashed = crashedRoot.appendingPathComponent("live")
        let backedUp = SavedGame(day: 8, minuteOfDay: 10, rngSeed: 5, rngState: 8,
                                 isPaused: false, speed: 1, worldJSON: Data("backed-up".utf8))
        let committed = SavedGame(day: 9, minuteOfDay: 20, rngSeed: 5, rngState: 9,
                                  isPaused: false, speed: 2, worldJSON: Data("wal-only".utf8), pendingMinutes: 0.5)
        let store = try GameStore(folder: live)
        try store.save(backedUp, summary: GameSummaryData(villageName: "Crash", population: 3, season: "spring"))
        try store.makeBackup(for: backedUp, summary: GameSummaryData(villageName: "Crash", population: 3, season: "spring"))
        try store.save(committed, summary: GameSummaryData(villageName: "Crash", population: 2, season: "spring"))
        let wal = live.appendingPathComponent("game.sqlite-wal")
        #expect(((try? FileManager.default.attributesOfItem(atPath: wal.path)[.size] as? Int) ?? 0) > 0)
        try store.db.execute("BEGIN IMMEDIATE")
        try store.db.execute("UPDATE game SET day = 10, world_json = X'00' WHERE id = 1")
        try store.db.execute("UPDATE game_metadata SET day = 10, population = 99 WHERE id = 1")
        // Copy the files as they are on disk while the writer is mid-transaction, as after a process kill.
        try FileManager.default.createDirectory(at: crashed, withIntermediateDirectories: true)
        for name in try FileManager.default.contentsOfDirectory(atPath: live.path) {
            try FileManager.default.copyItem(at: live.appendingPathComponent(name), to: crashed.appendingPathComponent(name))
        }
        try store.db.execute("ROLLBACK")
        try Data("partial".utf8).write(to: crashed.appendingPathComponent("backups/.backup-\(UUID().uuidString)"))

        let reopened = try GameStore(folder: crashed)
        #expect(try reopened.load() == committed)
        let listed = try #require(GameStore.listGames(in: crashedRoot).first { $0.id == "live" })
        #expect(listed.day == 9)
        #expect(listed.population == 2)
        #expect(reopened.latestBackup()?.lastPathComponent.hasPrefix("game-") == true)
    }

    @Test func failedTransactionalSaveLeavesPreviousWorldAndIndexIntact() throws {
        let root = tmp(); defer { try? FileManager.default.removeItem(at: root) }
        let dir = root.appendingPathComponent("game")
        let store = try GameStore(folder: dir)
        let committed = SavedGame(day: 31, minuteOfDay: 100, rngSeed: 3, rngState: 4,
                                  isPaused: false, speed: 1, worldJSON: Data("previous".utf8))
        try store.save(committed, summary: GameSummaryData(villageName: "Stable", population: 5, season: "summer"))
        let rejected = SavedGame(day: 32, minuteOfDay: 200, rngSeed: 9, rngState: 10,
                                 isPaused: true, speed: 5, worldJSON: Data("must rollback".utf8))
        #expect(throws: StoreError.self) {
            try store.save(rejected, summary: GameSummaryData(villageName: "Broken", population: -1, season: "autumn"))
        }
        let reopened = try GameStore(folder: dir)
        #expect(try reopened.load() == committed)
        let summary = try #require(GameStore.listGames(in: root)
            .first(where: { $0.id == dir.lastPathComponent }))
        #expect(summary.villageName == "Stable")
        #expect(summary.population == 5)
        #expect(summary.day == 31)
    }

    @Test func worldJSONIsPreservedAsOpaqueCurrentContractPayload() throws {
        let dir = tmp(); defer { try? FileManager.default.removeItem(at: dir) }
        let currentPayload = Data("""
        {"contractVersion":12,"day":4,"newNestedField":{"future":true},"events":[],"optionalField":null}
        """.utf8)
        let game = SavedGame(day: 4, minuteOfDay: 55, rngSeed: 15, rngState: 16,
                             isPaused: false, speed: 1, worldJSON: currentPayload)
        let store = try GameStore(folder: dir)
        try store.save(game, summary: GameSummaryData(villageName: "JSON", population: 1, season: "summer"))
        #expect(try GameStore(folder: dir).load().worldJSON == currentPayload)
    }

    @Test func walkAroundProfileAndActiveVisitorStateSurviveSaveReloadAndBackup() throws {
        let root = tmp(); defer { try? FileManager.default.removeItem(at: root) }
        let first = try GameStore.createGame(in: root, name: "First")
        let second = try GameStore.createGame(in: root, name: "Second")
        let firstFolder = root.appendingPathComponent(first.id)
        let firstStore = try GameStore(folder: firstFolder)
        let secondStore = try GameStore(folder: root.appendingPathComponent(second.id))
        let profile = VisitorProfile(name: "Robin", sex: "male", skin: "dark", hair: "red", clothes: "green")
        let gatheringWorld = Data("""
        {
          "visitorInventory":[{"id":91,"kind":"wood"},{"id":92,"kind":"nails"}],
          "visitorAction":{"gathering":{"objectID":17,"kind":"tree","remainingMilliseconds":8400}}
        }
        """.utf8)
        let saved = SavedGame(day: 8, minuteOfDay: 435, rngSeed: 18, rngState: 29,
                              isPaused: true, speed: 5, worldJSON: gatheringWorld, pendingMinutes: 0.25)
        try firstStore.save(saved, summary: summary, visitorProfile: profile)

        let reopened = try GameStore(folder: firstFolder)
        #expect(try reopened.load() == saved)
        #expect(try reopened.visitorProfile() == profile)
        #expect(try secondStore.visitorProfile() == VisitorProfile.defaults)
        try secondStore.saveVisitorProfile(profile)
        #expect(try secondStore.visitorProfile() == profile)

        let craftingWorld = Data("""
        {
          "visitorInventory":[{"id":91,"kind":"wood"},{"id":92,"kind":"nails"}],
          "visitorAction":{"crafting":{"buildingID":4,"product":"woodDecoration",
            "buildingLevel":4,"castleLevel":6,"elapsedWorkMinutes":275,
            "producedQuantity":2,"reservedInputs":[{"id":93,"kind":"wood"}]}}
        }
        """.utf8)
        var craftingSave = saved
        craftingSave.minuteOfDay = 500
        craftingSave.worldJSON = craftingWorld
        try reopened.save(craftingSave, summary: summary, visitorProfile: profile)
        try reopened.makeBackup(for: craftingSave, summary: summary)
        #expect(try GameStore(folder: firstFolder).load() == craftingSave)

        let backup = try #require(reopened.latestBackup())
        let recoveredFolder = root.appendingPathComponent("recovered", isDirectory: true)
        try FileManager.default.createDirectory(at: recoveredFolder, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: backup, to: recoveredFolder.appendingPathComponent("game.sqlite"))
        let recovered = try GameStore(folder: recoveredFolder)
        #expect(try recovered.load() == craftingSave)
        #expect(try recovered.visitorProfile() == profile)
    }

    @Test func v3SaveMigratesToV4WithDefaultVisitorProfileWithoutChangingWorld() throws {
        let dir = tmp(); defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let database = try SQLiteDatabase(path: dir.appendingPathComponent("game.sqlite").path)
        try database.execute("CREATE TABLE schema_version(version INTEGER NOT NULL)")
        try database.execute("INSERT INTO schema_version(version) VALUES (3)")
        try database.execute("""
        CREATE TABLE game(id INTEGER PRIMARY KEY CHECK(id = 1), day INTEGER NOT NULL,
          minute_of_day INTEGER NOT NULL, rng_seed INTEGER NOT NULL, rng_state INTEGER NOT NULL,
          is_paused INTEGER NOT NULL, speed REAL NOT NULL, world_json BLOB NOT NULL,
          saved_at TEXT NOT NULL, pending_minutes REAL NOT NULL DEFAULT 0)
        """)
        let world = Data(#"{"visitorInventory":[],"visitorAction":{"gathering":{"remainingMilliseconds":3000}}}"#.utf8)
        try database.execute("INSERT INTO game VALUES (1, 5, 222, 11, 12, 0, 1, ?, '2026-01-03T00:00:00.000000Z', 0)",
                             [.blob(world)])
        try database.execute("""
        CREATE TABLE game_metadata(id INTEGER PRIMARY KEY CHECK(id = 1), game_id TEXT NOT NULL,
          name TEXT NOT NULL, village_name TEXT NOT NULL, day INTEGER NOT NULL, population INTEGER NOT NULL,
          season TEXT NOT NULL, is_game_over INTEGER NOT NULL, created_at TEXT NOT NULL, last_played_at TEXT NOT NULL)
        """)
        try database.execute("INSERT INTO game_metadata VALUES (1, 'legacy', 'Legacy', 'Legacy', 5, 4, 'summer', 0, '2026-01-01T00:00:00.000000Z', '2026-01-03T00:00:00.000000Z')")

        let store = try GameStore(folder: dir, backupBeforeMigration: true)
        #expect(try store.load().worldJSON == world)
        #expect(try store.visitorProfile() == VisitorProfile.defaults)
        #expect(try database.query("SELECT version FROM schema_version").first?.first == .int(4))
        let migration = try #require(try FileManager.default.contentsOfDirectory(atPath: store.backupsURL.path)
            .first { $0.hasPrefix("migration-") })
        let beforeMigration = try SQLiteDatabase(path: store.backupsURL.appendingPathComponent(migration).path,
                                                 readOnly: true, immutable: true)
        #expect(try beforeMigration.query("SELECT version FROM schema_version").first?.first == .int(3))
    }


    @Test func recoveryCopyLoadsNewestBackupWhenPrimarySaveIsMissing() throws {
        let dir = tmp(); defer { try? FileManager.default.removeItem(at: dir) }
        let store = try GameStore(folder: dir)
        let first = SavedGame(day: 1, minuteOfDay: 0, rngSeed: 1, rngState: 1,
                             isPaused: false, speed: 1, worldJSON: Data("first".utf8))
        let newest = SavedGame(day: 2, minuteOfDay: 99, rngSeed: 1, rngState: 2,
                              isPaused: false, speed: 1, worldJSON: Data("newest".utf8))
        try store.save(first, summary: GameSummaryData(villageName: "Fallback", population: 2, season: "spring"))
        try store.makeBackup(now: Date(timeIntervalSince1970: 1_000))
        try store.save(newest, summary: GameSummaryData(villageName: "Fallback", population: 1, season: "spring"))
        try store.makeBackup(now: Date(timeIntervalSince1970: 2_000))
        try store.db.execute("DELETE FROM game WHERE id = 1")
        #expect(throws: StoreError.self) { try store.load() }
        let recoveryFolder = dir.appendingPathComponent("recovered", isDirectory: true)
        try FileManager.default.createDirectory(at: recoveryFolder, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: dir.appendingPathComponent("game.sqlite"),
                                         to: recoveryFolder.appendingPathComponent("game.sqlite"))
        try FileManager.default.copyItem(at: dir.appendingPathComponent("backups"),
                                         to: recoveryFolder.appendingPathComponent("backups"))
        #expect(try GameStore.recoverCorruptGame(in: recoveryFolder).didRestore)
        #expect(try GameStore(folder: recoveryFolder).load() == newest)
        #expect(throws: StoreError.self) { try store.load() }
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("game.sqlite").path))
    }

    @Test func v48WorldPayloadRoundTripsFoodAndLifecycleStateUnchanged() throws {
        let dir = tmp(); defer { try? FileManager.default.removeItem(at: dir) }
        let store = try GameStore(folder: dir)

        // World is intentionally opaque to Persistence. These current Codable field names
        // exercise the v48 subtype inventories, their independent RNG, pregnancy, and
        // in-progress chicken state without coupling this package to GameCore.
        let worldJSON = Data(#"""
        {
          "foodCompositionRNG":{"state":123456789},
          "queenFood":100,
          "queenFoodInventory":{"amounts":[
            {"kind":"eggs","quantity":4},{"kind":"chickenLegs","quantity":6}
          ]},
          "people":[{"id":44,"pregnancyDueDay":43,"pregnancyBabySex":"female"}],
          "houses":[{"id":3,"food":24,"foodInventory":{"amounts":[
            {"kind":"eggs","quantity":4},{"kind":"chickenLegs","quantity":20}
          ]}}],
          "buildings":[{"id":8,"farmStock":7,"farmFoodInventory":{"amounts":[
            {"kind":"bread","quantity":7}
          ]}}],
          "coops":[{
            "buildingID":9,
            "animals":[
              {"id":81,"name":"Hen","kind":"hen","birthDay":20,"layRollThroughDay":42,"broodyNestBox":2},
              {"id":82,"name":"Chick","kind":"chick","motherID":81,"birthDay":40,"birthMinute":300}
            ],
            "eggs":[{"id":91,"motherID":81,"broodyHenID":81,"hatchDay":44}],
            "foodStock":6,
            "foodInventory":{"amounts":[{"kind":"chickenLegs","quantity":6}]},
            "layingPlans":[{"henID":81,"dueMinute":720,"visitStart":690,"nestBox":2}],
            "insideLayingGroups":[{"animalIDs":[81],"position":{"x":4,"y":5},"leaderID":81}]
          }]
        }
        """#.utf8)
        let saved = SavedGame(day: 42, minuteOfDay: 700, rngSeed: 11, rngState: 22,
                              isPaused: false, speed: 2, worldJSON: worldJSON)

        try store.save(saved, summary: summary)
        let reopened = try GameStore(folder: dir)
        let loaded = try reopened.load()
        #expect(loaded == saved)
        #expect(try reopened.db.query("SELECT version FROM schema_version").first?.first ==
                .int(Int64(GameStore.schemaVersion)))

        let payload = try #require(JSONSerialization.jsonObject(with: loaded.worldJSON) as? [String: Any])
        #expect((payload["foodCompositionRNG"] as? [String: Any])?["state"] as? Int == 123456789)
        let queenFood = try #require(payload["queenFoodInventory"] as? [String: Any])
        let queenAmounts = try #require(queenFood["amounts"] as? [[String: Any]])
        #expect(queenAmounts.map { $0["kind"] as? String } == ["eggs", "chickenLegs"])
        #expect(queenAmounts.map { $0["quantity"] as? Int } == [4, 6])

        let person = try #require((payload["people"] as? [[String: Any]])?.first)
        #expect(person["pregnancyDueDay"] as? Int == 43)
        #expect(person["pregnancyBabySex"] as? String == "female")
        let coop = try #require((payload["coops"] as? [[String: Any]])?.first)
        let egg = try #require((coop["eggs"] as? [[String: Any]])?.first)
        #expect(egg["hatchDay"] as? Int == 44)
        let layingPlan = try #require((coop["layingPlans"] as? [[String: Any]])?.first)
        #expect(layingPlan["visitStart"] as? Int == 690)
        #expect(layingPlan["nestBox"] as? Int == 2)
    }


}
