import Foundation
import Testing
import GameCore
@testable import APerfectLittleWorld

@Suite(.serialized) struct ControllerSaveTimeTests {
    private func root() -> URL {
        URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".controller-test-\(UUID().uuidString)")
    }

    @MainActor @Test func selectionFreezesAndRestoresEachGamesClock() throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let controller = EngineController(seed: 123, saveRoot: dir)
        let first = try #require(controller.activeGameID)
        controller.setSpeed(2)
        controller.advanceElapsed(3.2)
        controller.beginGameSelection()
        let frozen = controller.snapshot.dayProgress
        controller.advanceElapsed(100)
        #expect(controller.snapshot.dayProgress == frozen)
        #expect(!controller.snapshot.isPaused && controller.snapshot.speed == 2)
        #expect(controller.newGame(seed: 555))
        let second = try #require(controller.activeGameID)
        #expect(!controller.snapshot.isPaused && controller.snapshot.speed == 1)
        controller.advanceElapsed(100)
        #expect(controller.snapshot.dayProgress == 0)
        #expect(controller.openGame(id: first))
        #expect(controller.snapshot.dayProgress == frozen)
        #expect(!controller.snapshot.isPaused && controller.snapshot.speed == 2)
        controller.endGameSelection()
        controller.advanceElapsed(1)
        #expect(controller.snapshot.dayProgress > frozen)
        controller.togglePause()
        controller.beginGameSelection()
        #expect(controller.openGame(id: second))
        #expect(controller.openGame(id: first))
        #expect(controller.snapshot.isPaused && controller.snapshot.speed == 2)
        controller.endGameSelection()
        let paused = controller.snapshot.dayProgress
        controller.advanceElapsed(10)
        #expect(controller.snapshot.dayProgress == paused)
    }

    @MainActor @Test func confirmationSuspensionIsIndependentOfSelection() {
        let controller = EngineController(seed: 123)
        controller.setSpeed(5)
        controller.beginGameSelection()
        controller.beginGameConfirmation()
        controller.endGameConfirmation()
        controller.advanceElapsed(10)
        #expect(controller.snapshot.dayProgress == 0)
        controller.beginGameConfirmation()
        controller.endGameSelection()
        controller.advanceElapsed(10)
        #expect(controller.snapshot.dayProgress == 0)
        controller.endGameConfirmation()
        controller.advanceElapsed(1)
        #expect(controller.snapshot.dayProgress > 0 && controller.snapshot.speed == 5)
    }

    @MainActor @Test func moodUpdatePreservesPublishedClockState() throws {
        let controller = EngineController(seed: 123)
        let residentID = try #require(controller.snapshot.workers.first?.id)
        controller.setSpeed(5)
        controller.togglePause()
        controller.registerMoodBoost(personID: residentID)
        #expect(controller.snapshot.isPaused && controller.snapshot.speed == 5)
        controller.togglePause()
        controller.registerMoodBoost(personID: residentID)
        #expect(!controller.snapshot.isPaused && controller.snapshot.speed == 5)
    }

    @MainActor @Test func failedSwitchAndActiveDeletionDoNotRunClock() throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let controller = EngineController(seed: 123, saveRoot: dir)
        let active = try #require(controller.activeGameID)
        controller.setSpeed(2)
        controller.advanceElapsed(5)
        let folder = dir.appendingPathComponent("broken")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("corrupt".utf8).write(to: folder.appendingPathComponent("game.sqlite"))
        controller.refreshGames()
        controller.beginGameSelection()
        let before = controller.snapshot.dayProgress
        #expect(!controller.openGame(id: "broken"))
        #expect(controller.activeGameID == active)
        controller.advanceElapsed(50)
        #expect(controller.snapshot.dayProgress == before && controller.snapshot.speed == 2)
        controller.endGameSelection()
        controller.advanceElapsed(1)
        #expect(controller.snapshot.dayProgress > before)
        controller.beginGameSelection()
        #expect(controller.deleteGame(id: active))
        #expect(controller.activeGameID == nil)
        controller.endGameSelection()
        let after = controller.snapshot.dayProgress
        controller.advanceElapsed(10)
        #expect(controller.snapshot.dayProgress == after)
    }

    @MainActor @Test func listReflectsSuccessfulSavesCreationAndDeletion() throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let controller = EngineController(seed: 123, saveRoot: dir)
        let first = try #require(controller.activeGameID)
        controller.advanceElapsed(301)
        #expect(controller.saveGame())
        #expect(controller.games.first(where: { $0.id == first })?.day == controller.snapshot.day)
        #expect(controller.newGame(seed: 456))
        let second = try #require(controller.activeGameID)
        #expect(Set(controller.games.map(\.id)) == Set([first, second]))
        #expect(controller.deleteGame(id: first))
        #expect(controller.games.map(\.id) == [second])
    }

    @MainActor @Test func existingErrorsFollowLanguageChanges() throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let suite = "controller-language-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)
        preferences.language = .en
        let controller = EngineController(seed: 123, saveRoot: dir, preferences: preferences)
        let folder = dir.appendingPathComponent("broken")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("corrupt".utf8).write(to: folder.appendingPathComponent("game.sqlite"))
        controller.refreshGames()
        #expect(!controller.openGame(id: "broken"))
        let english = try #require(controller.selectionError)
        #expect(english.contains("Loading the game failed"))
        preferences.language = .nl
        let dutch = try #require(controller.selectionError)
        #expect(dutch.contains("Spel laden mislukt"))
        #expect(english != dutch)
        preferences.language = .en
        #expect(controller.selectionError == english)
    }
}
