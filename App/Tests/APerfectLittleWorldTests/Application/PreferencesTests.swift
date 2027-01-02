import Foundation
import Testing
import GameCore
@testable import APerfectLittleWorld

struct PreferencesTests {
    @MainActor @Test func favoriteHorseIsExclusiveAndScopedToGame() throws {
        let suite = "aplw-horse-test-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)
        preferences.selectVisitorGame("first", isNewGame: true)
        preferences.toggleFavoriteHorse(12)
        #expect(preferences.favoriteHorseID == 12)
        preferences.toggleFavoriteHorse(13)
        #expect(preferences.favoriteHorseID == 13)
        preferences.selectVisitorGame("second", isNewGame: true)
        #expect(preferences.favoriteHorseID == nil)
        preferences.toggleFavoriteHorse(12)
        let restored = Preferences(defaults: defaults)
        restored.selectVisitorGame("first")
        #expect(restored.favoriteHorseID == 13)
        restored.toggleFavoriteHorse(13)
        #expect(restored.favoriteHorseID == nil)
        restored.selectVisitorGame("second")
        #expect(restored.favoriteHorseID == 12)
        restored.removeFavoriteHorse(forGameID: "second")
        #expect(restored.favoriteHorseID == nil)
        restored.selectVisitorGame("second")
        #expect(restored.favoriteHorseID == nil)
    }

    @MainActor @Test func subscriptionsQueueAndOverrides() throws {
        let suite = "aplw-test-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let prefs = Preferences(defaults: defaults)
        prefs.language = .en
        let controller = EngineController(seed: 42, preferences: prefs)
        while let notification = controller.notifications.first {
            controller.dismissNotification(id: notification.id)
        }
        let initialEventCount = controller.events.count
        let base = try #require(MockWorldSnapshot.make().newEvents.first)
        var batch: [GameEventView] = []
        for id in 100...104 {
            var event = base; event.id = Int64(id); event.kind = id < 103 ? .birth : .marketTrade
            batch.append(event)
        }
        controller.ingest(batch)
        #expect(controller.notifications.map(\.id) == [100, 101, 102, 103, 104])
        #expect(controller.events.count == initialEventCount + 5)
        controller.dismissNotification(id: 101)
        #expect(controller.notifications.map(\.id) == [100, 102, 103, 104])
        controller.setSubscribed(false, for: .birth)
        #expect(controller.notifications.map(\.id) == [103, 104])
        #expect(controller.events.count == initialEventCount + 5)
        prefs.setSeverity(.critical, for: .birth)
        #expect(prefs.severity(batch[0]) == .critical)
        let reloaded = Preferences(defaults: defaults)
        #expect(!reloaded.subscribed(.birth))
        #expect(reloaded.severity(batch[0]) == .critical)
        #expect(reloaded.text("birth") == "Birth")
        reloaded.language = .nl
        #expect(reloaded.text("birth") == "Geboorte")
        reloaded.resetGameSettings()
        #expect(reloaded.language == .nl && reloaded.subscribed(.birth))
        #expect(reloaded.severity(batch[0]) == .normal)
    }

    @MainActor @Test func queenStrictnessIsAppliedAndSaved() throws {
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("App/.strictness-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let controller = EngineController(seed: 42, saveRoot: root)
        #expect(controller.snapshot.queen.strictness == .friendly)
        controller.setQueenStrictness(.medium)
        #expect(controller.snapshot.queen.strictness == .medium)
        let restored = EngineController(seed: 42, saveRoot: root)
        #expect(restored.snapshot.queen.strictness == .medium)
    }
    @MainActor @Test func newGamesUseSelectedNameLanguageAndExistingGamesKeepNames() throws {
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("App/.language-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let suite = "aplw-language-test-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)
        preferences.language = .nl
        let freshDutch = EngineController(seed: 42, preferences: preferences)
        let dutchNames = freshDutch.snapshot.houses.map(\.name) + freshDutch.snapshot.buildings.compactMap(\.name)
        let dutch = EngineController(seed: 42, saveRoot: root, preferences: preferences)
        let savedNames = dutch.snapshot.houses.map(\.name) + dutch.snapshot.buildings.compactMap(\.name)
        #expect(!savedNames.isEmpty)
        #expect(savedNames == dutchNames)

        preferences.language = .en
        let freshEnglish = EngineController(seed: 42, preferences: preferences)
        let englishNames = freshEnglish.snapshot.houses.map(\.name) + freshEnglish.snapshot.buildings.compactMap(\.name)
        #expect(englishNames != dutchNames)
        let loaded = EngineController(seed: 999, saveRoot: root, preferences: preferences)
        #expect(loaded.snapshot.houses.map(\.name) + loaded.snapshot.buildings.compactMap(\.name) == savedNames)

        #expect(preferences.nameLanguage == .english)
        preferences.language = .nl
        #expect(preferences.nameLanguage == .dutch)
    }

}
