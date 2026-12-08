import Foundation
import Testing
import GameCore
import Persistence
@testable import APerfectLittleWorld

@Suite(.serialized) struct PersistenceIntegrationTests {
    private func root() -> URL {
        URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("App/.integration-\(UUID().uuidString)")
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
        let backups = try FileManager.default.contentsOfDirectory(atPath: folder.appendingPathComponent("backups").path)
        #expect(backups.count >= 1)
        first.togglePause(); restored.togglePause()
        first.advanceElapsed(4); restored.advanceElapsed(4)
        #expect(first.snapshot.dayProgress == restored.snapshot.dayProgress)
        #expect(first.snapshot.workers == restored.snapshot.workers)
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
        first.advanceElapsed(620)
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
        first.advanceElapsed(300)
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
        #expect(terminal.saveGame())
        #expect(try FileManager.default.contentsOfDirectory(atPath: backupFolder.path).filter { $0.hasPrefix("game-over-") }.count == 1)
        let reloaded = EngineController(saveRoot: dir)
        #expect(reloaded.snapshot.isGameOver && reloaded.saveGame())
        #expect(try FileManager.default.contentsOfDirectory(atPath: backupFolder.path).filter { $0.hasPrefix("game-over-") }.count == 1)
    }

    @MainActor @Test func autosaveEachDayAndSeparateNewGame() throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let controller = EngineController(seed: 123, saveRoot: dir)
        let firstFolder = try #require(try GameStore.latestGameFolder(in: dir))
        controller.advanceElapsed(600)
        let firstStore = try GameStore(folder: firstFolder)
        #expect(try firstStore.load().day == 3)
        let backups = try FileManager.default.contentsOfDirectory(atPath: firstFolder.appendingPathComponent("backups").path)
        #expect(backups.count == 2)
        controller.advanceElapsed(10)
        #expect(controller.newGame(seed: 555))
        #expect(controller.snapshot.day == 1)
        let secondFolder = try #require(try GameStore.latestGameFolder(in: dir))
        #expect(firstFolder != secondFolder)
        #expect(try firstStore.load().minuteOfDay == 48)
        let restored = EngineController(saveRoot: dir)
        #expect(restored.snapshot.day == 1)
        #expect(restored.persistenceError == nil)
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
        #expect(Int((controller.snapshot.dayProgress * 1440).rounded()) == 48)
        #expect(controller.openGame(id: second))
        #expect(Int((controller.snapshot.dayProgress * 1440).rounded()) == 96)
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
        controller.advanceElapsed(10)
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
        controller.advanceElapsed(300)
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
        #expect(first.snapshot.schemaVersion == 12)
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
        #expect(restored.snapshot.schemaVersion == 12)
        #expect(restored.snapshot.animals == expected)
        first.advanceElapsed(5); restored.advanceElapsed(5)
        #expect(first.snapshot.animals == restored.snapshot.animals)
        #expect(first.snapshot.workers == restored.snapshot.workers)
    }

}
