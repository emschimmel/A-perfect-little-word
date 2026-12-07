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
        #expect(controller.persistenceError != nil)
        #expect(!controller.saveForQuit())
        #expect(!controller.newGame())
        #expect(try Data(contentsOf: db) == bytes)
    }
}
