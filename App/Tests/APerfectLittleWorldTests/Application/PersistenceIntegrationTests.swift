import Foundation
import AppKit
import Testing
import GameCore
import Persistence
import Shared
@testable import APerfectLittleWorld

@Suite(.serialized) struct PersistenceIntegrationTests {
    private func root() -> URL {
        URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("App/.integration-\(UUID().uuidString)")
    }

    @MainActor @Test func newGameKeepsChosenNameAndDifficultyAcrossReload() throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let controller = EngineController(seed: 123, saveRoot: dir)
        let oldID = try #require(controller.activeGameID)
        let oldName = try #require(controller.snapshot.villageName)
        let config = try GameConfig.loadBundled()
        var created: [(id: String, name: String, difficulty: String)] = []
        for difficulty in ["laag", "middel", "hoog"] {
            let suggestion = try #require(controller.suggestedNewGame())
            let chosenName = difficulty == "middel" ? "Eigen Dorp 2" : suggestion.name
            #expect(controller.createGame(seed: suggestion.seed, difficulty: difficulty, villageName: chosenName))
            let id = try #require(controller.activeGameID)
            #expect(controller.snapshot.villageName == chosenName)
            #expect(controller.snapshot.houses.count == config.resolvedDifficulty(difficulty).startHouses)
            #expect(controller.games.first(where: { $0.id == id })?.difficulty == difficulty)
            created.append((id, chosenName, difficulty))
        }
        for game in created {
            #expect(controller.openGame(id: game.id))
            #expect(controller.snapshot.villageName == game.name)
            #expect(controller.games.first(where: { $0.id == game.id })?.difficulty == game.difficulty)
        }
        #expect(controller.openGame(id: oldID))
        #expect(controller.snapshot.villageName == oldName)
    }

    @MainActor @Test func invalidNewGameNameDoesNotReplaceCurrentGame() throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let controller = EngineController(seed: 123, saveRoot: dir)
        let oldID = try #require(controller.activeGameID)
        let oldGames = controller.games
        #expect(!controller.createGame(seed: 555, difficulty: "hoog", villageName: "  "))
        #expect(controller.selectionError != nil)
        #expect(controller.activeGameID == oldID)
        #expect(controller.games == oldGames)
        #expect(!controller.createGame(seed: 555, difficulty: "hoog",
                                      villageName: String(repeating: "x", count: Balance.nameMaximumLength + 1)))
        #expect(controller.activeGameID == oldID)
        #expect(controller.games == oldGames)
    }

    @MainActor @Test func fairStallNamesSurviveRelaunch() throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let first = EngineController(seed: 123, saveRoot: dir)
        #expect(first.renameFairStall("Poffertjes", side: .west) == .success)
        #expect(first.renameFairStall("  ", side: .east) == .emptyName)
        let restored = EngineController(seed: 999, saveRoot: dir)
        #expect(restored.snapshot.fair?.stallNames?[.west] == "Poffertjes")
        #expect(restored.snapshot.fair?.stallNames?[.east] == nil)
    }

    @MainActor @Test func fairAdmissionPriceAndSouvenirNameSurviveRelaunch() throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let first = EngineController(seed: 123, saveRoot: dir)
        #expect(first.setFairAdmissionPrice(250) == .success)
        #expect(first.setFairAdmissionPrice(-1) == .invalidPrice)
        #expect(first.setFairAdmissionPrice(1001) == .invalidPrice)
        #expect(first.renameFairSouvenirStall("Gifts") == .success)
        #expect(first.renameFairSouvenirStall("  ") == .emptyName)
        #expect(first.renameFairSouvenirStall(String(repeating: "x", count: 21)) == .nameTooLong)
        let restored = EngineController(seed: 999, saveRoot: dir)
        #expect(restored.snapshot.fair?.admissionPrice == 250)
        #expect(restored.snapshot.fair?.souvenirStallName == "Gifts")
    }

    @MainActor @Test func roundTripPauseAndExactWorld() throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let first = EngineController(seed: 123, saveRoot: dir)
        #expect(first.persistenceError == nil)
        first.advanceElapsed(75.37)
        first.setSpeed(2)
        first.togglePause()
        let expected = first.snapshot
        let folder = try #require(try GameStore.latestGameFolder(in: dir))
        let before = try GameStore(folder: folder).load()
        #expect(before.isPaused && before.speed == 2)
        #expect(before.minuteOfDay == Int((expected.dayProgress * 1440).rounded()))
        #expect(before.pendingMinutes > 0)
        let restored = EngineController(seed: 999, saveRoot: dir)
        #expect(restored.persistenceError == nil)
        #expect(restored.snapshot.dayProgress == expected.dayProgress)
        #expect(restored.snapshot.isPaused && restored.snapshot.speed == 2)
        #expect(restored.notification == nil)
        let after = try GameStore(folder: folder).load()
        #expect(before == after)
        #expect(!FileManager.default.fileExists(atPath: folder.appendingPathComponent("backups").path))
        first.togglePause(); restored.togglePause()
        first.advanceElapsed(4); restored.advanceElapsed(4)
        #expect(first.snapshot.dayProgress == restored.snapshot.dayProgress)
        #expect(first.snapshot.workers == restored.snapshot.workers)
    }

    @MainActor @Test func quitSavesExactStateAndRefusesWhenSaveFails() throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let controller = EngineController(seed: 123, saveRoot: dir)
        controller.advanceElapsed(12.37)
        controller.setSpeed(2)
        let expected = controller.snapshot
        let delegate = AppDelegate()
        delegate.controller = controller
        #expect(delegate.applicationShouldTerminate(NSApplication.shared) == .terminateNow)
        let restored = EngineController(seed: 999, saveRoot: dir)
        #expect(restored.snapshot.dayProgress == expected.dayProgress)
        #expect(restored.snapshot.speed == expected.speed)
        #expect(restored.snapshot.workers == expected.workers)

        let folder = dir.appendingPathComponent(try #require(controller.activeGameID))
        let backups = folder.appendingPathComponent("backups")
        try Data("blocked".utf8).write(to: backups)
        controller.advanceElapsed(Balance.realSecondsPerDay)
        #expect(controller.persistenceError != nil)
        #expect(delegate.applicationShouldTerminate(NSApplication.shared) == .terminateCancel)
        #expect(controller.persistenceError != nil)
    }

    @MainActor @Test func relaunchPreservesPlayedSnapshotRisksAndNames() throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let first = EngineController(seed: 123, saveRoot: dir)
        let house = try #require(first.snapshot.houses.first)
        let worker = try #require(first.snapshot.workers.first)
        #expect(first.setGeneralRisk(5))
        #expect(first.setHouseholdRisk(houseID: house.id, 3))
        #expect(first.rename(id: house.id, name: "Garden House", isWorker: false) == .success)
        #expect(first.rename(id: worker.id, name: "Robin", isWorker: true) == .success)
        first.advanceElapsed(2 * Balance.realSecondsPerDay + 20)
        #expect(first.snapshot.day >= 3)
        #expect(first.failure == nil && first.persistenceError == nil)
        #expect(first.saveGame())
        let expected = first.snapshot
        let folder = try #require(try GameStore.latestGameFolder(in: dir))
        #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent("game.sqlite").path))
        let restored = EngineController(seed: 999, saveRoot: dir)
        #expect(restored.persistenceError == nil && restored.selectionError == nil)
        #expect(restored.snapshot.generalRiskLevel == 5)
        #expect(restored.snapshot.houses.first { $0.id == house.id }?.riskLevel == 3)
        #expect(restored.snapshot.houses.first { $0.id == house.id }?.name == "Garden House")
        #expect(restored.snapshot.workers.first { $0.id == worker.id }?.name == "Robin")
        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
        #expect(try encoder.encode(restored.snapshot) == encoder.encode(expected))
    }

    @MainActor @Test func saveRefreshesSummaryAndPinsGameOver() throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let first = EngineController(seed: 123, saveRoot: dir)
        first.advanceElapsed(Balance.realSecondsPerDay)
        #expect(first.saveGame())
        let id = try #require(first.activeGameID)
        let summary = try #require(GameStore.listGames(in: dir).first { $0.id == id })
        #expect(summary.day == first.snapshot.day)
        #expect(summary.population == first.snapshot.workers.filter { !$0.isDead }.count)
        #expect(summary.season == first.snapshot.season.season.rawValue)
        #expect(!summary.isGameOver)
        let folder = dir.appendingPathComponent(id)
        let store = try GameStore(folder: folder)
        var saved = try store.load()
        var object = try #require(JSONSerialization.jsonObject(with: saved.worldJSON) as? [String: Any])
        #expect(summary.villageName == (object["villageName"] as? String))
        object["gameOver"] = true
        saved.worldJSON = try JSONSerialization.data(withJSONObject: object)
        try store.save(saved)
        let terminal = EngineController(saveRoot: dir)
        #expect(terminal.snapshot.isGameOver)
        #expect(terminal.saveGame())
        let updated = try #require(GameStore.listGames(in: dir).first { $0.id == id })
        #expect(updated.isGameOver)
        let backupFolder = folder.appendingPathComponent("backups")
        let pinned = try FileManager.default.contentsOfDirectory(atPath: backupFolder.path).filter { $0.hasPrefix("game-over-") }
        #expect(pinned.count == 1)
        let pinnedDB = try SQLiteDatabase(path: backupFolder.appendingPathComponent(try #require(pinned.first)).path, readOnly: true, immutable: true)
        guard case .blob(let pinnedWorld)? = try pinnedDB.query("SELECT world_json FROM game WHERE id = 1").first?.first else {
            throw StoreError.corrupt("Missing pinned world")
        }
        let currentWorld = try GameStore(folder: folder).load().worldJSON
        let pinnedJSON = try #require(JSONSerialization.jsonObject(with: pinnedWorld) as? NSDictionary)
        let currentJSON = try #require(JSONSerialization.jsonObject(with: currentWorld) as? NSDictionary)
        #expect(pinnedJSON.isEqual(currentJSON))
        #expect(try pinnedDB.query("SELECT is_game_over FROM game_metadata WHERE id = 1").first?.first == .int(1))
        #expect(terminal.saveGame())
        #expect(try FileManager.default.contentsOfDirectory(atPath: backupFolder.path).filter { $0.hasPrefix("game-over-") }.count == 1)
        let reloaded = EngineController(saveRoot: dir)
        #expect(reloaded.snapshot.isGameOver && reloaded.saveGame())
        #expect(try FileManager.default.contentsOfDirectory(atPath: backupFolder.path).filter { $0.hasPrefix("game-over-") }.count == 1)
    }

    @MainActor @Test func legacyGameIsIndexedFromSavedWorldWithoutChangingLastPlayed() throws {
        let root = root(); defer { try? FileManager.default.removeItem(at: root) }
        let controller = EngineController(seed: 123, saveRoot: root)
        let currentID = try #require(controller.activeGameID)
        let current = try GameStore(folder: root.appendingPathComponent(currentID)).load()
        let object = try #require(JSONSerialization.jsonObject(with: current.worldJSON) as? [String: Any])
        let name = try #require(object["villageName"] as? String)
        let folder = root.appendingPathComponent("legacy")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let db = try SQLiteDatabase(path: folder.appendingPathComponent("game.sqlite").path)
        try db.execute("CREATE TABLE schema_version(version INTEGER NOT NULL)")
        try db.execute("INSERT INTO schema_version VALUES (2)")
        try db.execute("""
        CREATE TABLE game(id INTEGER PRIMARY KEY, day INTEGER NOT NULL, minute_of_day INTEGER NOT NULL,
          rng_seed INTEGER NOT NULL, rng_state INTEGER NOT NULL, is_paused INTEGER NOT NULL, speed REAL NOT NULL,
          world_json BLOB NOT NULL, saved_at TEXT NOT NULL, pending_minutes REAL NOT NULL)
        """)
        try db.execute("INSERT INTO game VALUES (1, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                       [.int(Int64(current.day)), .int(Int64(current.minuteOfDay)), .int(Int64(bitPattern: current.rngSeed)),
                        .int(Int64(bitPattern: current.rngState)), .int(current.isPaused ? 1 : 0), .real(current.speed),
                        .blob(current.worldJSON), .text("2026-01-02T03:04:05.000000Z"), .real(current.pendingMinutes)])
        try db.execute("""
        CREATE TABLE game_metadata(id INTEGER PRIMARY KEY, game_id TEXT NOT NULL, name TEXT NOT NULL,
          created_at TEXT NOT NULL, last_played_at TEXT NOT NULL)
        """)
        try db.execute("INSERT INTO game_metadata VALUES (1, 'legacy', 'Outdated', '2026-01-01T00:00:00.000000Z', '2026-01-02T03:04:05.000000Z')")
        controller.refreshGames()
        let entry = try #require(controller.games.first { $0.id == "legacy" })
        #expect(entry.villageName == name)
        #expect(entry.day == current.day)
        #expect(entry.population == controller.snapshot.workers.filter { !$0.isDead }.count)
        #expect(entry.season == controller.snapshot.season.season.rawValue)
        #expect(entry.lastPlayedAt == ISO8601DateFormatter().date(from: "2026-01-02T03:04:05Z"))
        #expect(try GameStore(folder: folder).load() == current)
    }

    @MainActor @Test func staleSummaryAndWrongPinnedBackupAreRepairedOnRelaunch() throws {
        let root = root(); defer { try? FileManager.default.removeItem(at: root) }
        let controller = EngineController(seed: 123, saveRoot: root)
        let id = try #require(controller.activeGameID)
        let folder = root.appendingPathComponent(id)
        let store = try GameStore(folder: folder)
        var saved = try store.load()
        let oldTime = Date(timeIntervalSince1970: 1_234_567)
        let stale = GameSummaryData(villageName: "Wrong", population: 99, season: "winter")
        try store.saveGameOver(saved, summary: stale, now: oldTime)
        var object = try #require(JSONSerialization.jsonObject(with: saved.worldJSON) as? [String: Any])
        let actualName = try #require(object["villageName"] as? String)
        object["gameOver"] = true
        saved.worldJSON = try JSONSerialization.data(withJSONObject: object)
        try store.save(saved, summary: stale, now: oldTime)
        let reopened = EngineController(seed: 999, saveRoot: root)
        #expect(reopened.snapshot.isGameOver)
        #expect(reopened.selectionError == nil && reopened.persistenceError == nil)
        let entry = try #require(reopened.games.first { $0.id == id })
        #expect(entry.villageName == actualName && entry.isGameOver)
        #expect(entry.population == reopened.snapshot.workers.filter { !$0.isDead }.count)
        #expect(entry.season == reopened.snapshot.season.season.rawValue)
        #expect(entry.lastPlayedAt == oldTime)
        let details = GameSummaryData(villageName: actualName, population: entry.population, season: entry.season, isGameOver: true)
        #expect(try store.hasGameOverBackup(for: saved, summary: details))
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.appendingPathComponent("backups").path)
            .filter { $0.hasPrefix("game-over-") }.count == 2)
    }

    @MainActor @Test func autosaveEachDayAndSeparateNewGame() throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let controller = EngineController(seed: 123, saveRoot: dir)
        let firstFolder = try #require(try GameStore.latestGameFolder(in: dir))
        controller.advanceElapsed(2 * Balance.realSecondsPerDay)
        let firstStore = try GameStore(folder: firstFolder)
        #expect(try firstStore.load().day == 3)
        let backups = try FileManager.default.contentsOfDirectory(atPath: firstFolder.appendingPathComponent("backups").path)
        #expect(backups.count == 2)
        let backupDays = try backups.map { name -> Int64 in
            let db = try SQLiteDatabase(path: firstFolder.appendingPathComponent("backups").appendingPathComponent(name).path,
                                        readOnly: true, immutable: true)
            guard case .int(let day)? = try db.query("SELECT day FROM game WHERE id = 1").first?.first else {
                throw StoreError.corrupt("Missing day in completed-day backup")
            }
            return day
        }.sorted()
        #expect(backupDays == [2, 3])
        for _ in 0..<7 { #expect(controller.saveGame()) }
        #expect(Set(try FileManager.default.contentsOfDirectory(atPath: firstFolder.appendingPathComponent("backups").path)) == Set(backups))
        controller.advanceElapsed(10)
        controller.beginGameSelection()
        let minute = Int((controller.snapshot.dayProgress * 1440).rounded())
        #expect(controller.newGame(seed: 555))
        #expect(controller.snapshot.day == 1)
        let secondFolder = try #require(try GameStore.latestGameFolder(in: dir))
        #expect(firstFolder != secondFolder)
        #expect(try firstStore.load().minuteOfDay == minute)
        let restored = EngineController(saveRoot: dir)
        #expect(restored.snapshot.day == 1)
        #expect(restored.persistenceError == nil)
    }

    @MainActor @Test func completedDayBackupFailureIsReportedAndRetried() throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let controller = EngineController(seed: 123, saveRoot: dir)
        let id = try #require(controller.activeGameID)
        let folder = dir.appendingPathComponent(id)
        let backups = folder.appendingPathComponent("backups")
        try Data("blocked".utf8).write(to: backups)
        controller.advanceElapsed(Balance.realSecondsPerDay)
        #expect(controller.persistenceError != nil)
        let saved = try GameStore(folder: folder).load()
        #expect(saved.day == 2)
        try FileManager.default.removeItem(at: backups)
        #expect(controller.saveGame())
        #expect(controller.persistenceError == nil)
        let names = try FileManager.default.contentsOfDirectory(atPath: backups.path)
        #expect(names.count == 1)
        let backup = try SQLiteDatabase(path: backups.appendingPathComponent(try #require(names.first)).path,
                                        readOnly: true, immutable: true)
        #expect(try backup.query("SELECT day FROM game WHERE id = 1").first?.first == .int(2))
    }

    @MainActor @Test func corruptSaveIsNotReplaced() throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let folder = dir.appendingPathComponent("bad")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let db = folder.appendingPathComponent("game.sqlite")
        let bytes = Data("invalid database contents".utf8)
        try bytes.write(to: db)
        let controller = EngineController(saveRoot: dir)
        #expect(controller.selectionError != nil)
        #expect(controller.activeGameID == nil)
        #expect(try Data(contentsOf: db) == bytes)
    }
    @MainActor @Test func switchingSavesExactlyAndKeepsGamesSeparate() throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let controller = EngineController(seed: 123, saveRoot: dir)
        let first = try #require(controller.activeGameID)
        controller.advanceElapsed(10)
        #expect(controller.newGame(seed: 555))
        let second = try #require(controller.activeGameID)
        #expect(first != second)
        controller.advanceElapsed(20)
        #expect(controller.openGame(id: first))
        #expect(Int((controller.snapshot.dayProgress * 1440).rounded()) == 16)
        #expect(controller.openGame(id: second))
        #expect(Int((controller.snapshot.dayProgress * 1440).rounded()) == 32)
        #expect(controller.deleteGame(id: first))
        #expect(controller.games.map(\.id) == [second])
    }

    @MainActor @Test func eventPagingMigratesAndReconcilesUncommittedRecords() throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let controller = EngineController(seed: 123, saveRoot: dir)
        let id = try #require(controller.activeGameID)
        let store = try GameStore(folder: dir.appendingPathComponent(id))
        var saved = try store.load()
        var object = try #require(JSONSerialization.jsonObject(with: saved.worldJSON) as? [String: Any])
        let template = try #require(MockWorldSnapshot.make().newEvents.first)
        var expected: [GameEventView] = []
        for index in 1...125 {
            var event = template; event.id = Int64(10000 + index); event.day = 1; event.minuteOfDay = index
            expected.append(event)
        }
        object["events"] = try JSONSerialization.jsonObject(with: JSONEncoder().encode(expected))
        saved.worldJSON = try JSONSerialization.data(withJSONObject: object)
        try store.save(saved)
        var orphan = template; orphan.id = expected[0].id; orphan.minuteOfDay = 999
        _ = try store.append(event: StoredEvent(day: 1, minuteOfDay: 999, type: orphan.kind.rawValue,
                                                 severity: orphan.defaultSeverity.rawValue, facts: JSONEncoder().encode(orphan)))
        let restored = EngineController(seed: 9, saveRoot: dir)
        #expect(restored.selectionError == nil)
        #expect((49...50).contains(restored.events.count) && restored.hasMoreEvents)
        while restored.hasMoreEvents { restored.loadMoreEvents() }
        #expect(restored.events.count == 125)
        #expect(Set(restored.events.map(\.id)).count == 125)
        #expect(!restored.events.contains(orphan))
        #expect(restored.notifications.isEmpty)
    }

    @MainActor @Test func recoverCopyKeepsOriginalAndPriorActiveGame() throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let controller = EngineController(seed: 123, saveRoot: dir)
        let damaged = try #require(controller.activeGameID)
        controller.advanceElapsed(Balance.realSecondsPerDay)
        #expect(controller.saveGame())
        #expect(controller.newGame(seed: 555))
        let active = try #require(controller.activeGameID)
        let path = dir.appendingPathComponent(damaged).appendingPathComponent("game.sqlite")
        let bytes = Data("invalid database contents".utf8)
        try bytes.write(to: path)
        #expect(!controller.openGame(id: damaged))
        #expect(controller.activeGameID == active)
        #expect(controller.selectionError != nil)
        #expect(controller.recoverGame(id: damaged))
        #expect(controller.activeGameID != damaged && controller.activeGameID != active)
        #expect(try Data(contentsOf: path) == bytes)
    }

    @MainActor @Test func emittedEventsArePersistedImmediatelyAndNotReplayed() throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let controller = EngineController(seed: 123, saveRoot: dir)
        controller.advanceElapsed(Balance.realSecondsPerDay)
        let id = try #require(controller.activeGameID)
        let store = try GameStore(folder: dir.appendingPathComponent(id))
        let page = try store.events(matching: Persistence.EventQuery(pageSize: 200))
        #expect(!controller.events.isEmpty)
        #expect(page.events.count == controller.events.count)
        controller.ingest(controller.snapshot.newEvents)
        #expect(try store.events(matching: Persistence.EventQuery(pageSize: 200)).events.count == page.events.count)
        #expect(controller.saveGame())
        let restored = EngineController(seed: 1, saveRoot: dir)
        #expect(restored.events.count == controller.events.count)
        #expect(restored.notifications.isEmpty)
    }

    @MainActor @Test func v11AnimalsAndWorldRoundTripAndContinue() throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let first = EngineController(seed: 123, saveRoot: dir)
        #expect(first.snapshot.schemaVersion == 99)
        #expect(first.snapshot.houses.allSatisfy { house in
            house.inventory.first { $0.resource == .food }?.amount == 80
        })
        first.advanceElapsed(75.37)
        #expect(first.saveGame())
        let expected = first.snapshot.animals
        #expect(expected.contains { $0.kind == .cat })
        let id = try #require(first.activeGameID)
        let store = try GameStore(folder: dir.appendingPathComponent(id))
        let saved = try store.load()
        let world = try JSONDecoder().decode(World.self, from: saved.worldJSON)
        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
        let original = try JSONSerialization.jsonObject(with: saved.worldJSON) as? NSDictionary
        let roundTrip = try JSONSerialization.jsonObject(with: encoder.encode(world)) as? NSDictionary
        #expect(original == roundTrip)
        let restored = EngineController(seed: 999, saveRoot: dir)
        #expect(restored.snapshot.schemaVersion == 99)
        #expect(restored.snapshot.animals == expected)
        first.advanceElapsed(5); restored.advanceElapsed(5)
        #expect(first.snapshot.animals == restored.snapshot.animals)
        #expect(first.snapshot.workers == restored.snapshot.workers)
    }

}
