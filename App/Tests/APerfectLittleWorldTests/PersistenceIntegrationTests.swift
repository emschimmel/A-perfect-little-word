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

}
