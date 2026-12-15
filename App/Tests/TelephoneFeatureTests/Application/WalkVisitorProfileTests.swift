import Foundation
import GameCore
import Persistence
import Testing
@testable import APerfectLittleWorld

struct WalkVisitorProfileTests {
    @MainActor
    private func isolatedPreferences() throws -> (Preferences, String) {
        let suite = "WalkVisitorProfileTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        return (Preferences(defaults: defaults), suite)
    }

    @MainActor @Test
    func appearanceChoicesHaveDutchAndEnglishLabels() {
        #expect(Preferences.VisitorSex.allCases.map(\.rawValue) == ["female", "male"])
        #expect(Preferences.VisitorSkin.allCases.map(\.rawValue) == ["light", "medium", "dark"])
        #expect(Preferences.VisitorHair.allCases.map(\.rawValue) == ["blond", "brown", "black", "red", "grey"])
        #expect(Preferences.VisitorClothes.allCases.map(\.rawValue) == ["blue", "green", "red", "purple", "brown"])

        #expect(Preferences.VisitorSex.allCases.map { $0.label(.nl) } == ["Vrouw", "Man"])
        #expect(Preferences.VisitorSex.allCases.map { $0.label(.en) } == ["Female", "Male"])
        #expect(Preferences.VisitorSkin.allCases.map { $0.label(.nl) } == ["Licht", "Midden", "Donker"])
        #expect(Preferences.VisitorSkin.allCases.map { $0.label(.en) } == ["Light", "Medium", "Dark"])
        #expect(Preferences.VisitorHair.allCases.map { $0.label(.nl) } == ["Blond", "Bruin", "Zwart", "Rood", "Grijs"])
        #expect(Preferences.VisitorHair.allCases.map { $0.label(.en) } == ["Blonde", "Brown", "Black", "Red", "Grey"])
        #expect(Preferences.VisitorClothes.allCases.map { $0.label(.nl) } == ["Blauw", "Groen", "Rood", "Paars", "Bruin"])
        #expect(Preferences.VisitorClothes.allCases.map { $0.label(.en) } == ["Blue", "Green", "Red", "Purple", "Brown"])
    }

    @MainActor @Test
    func generalSoundSettingPersistsAcrossRelaunchAndNewGames() throws {
        let suite = "WalkVisitorProfileTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let preferences = Preferences(defaults: defaults)
        #expect(preferences.soundsEnabled)
        preferences.soundsEnabled = false

        let restored = Preferences(defaults: defaults)
        #expect(!restored.soundsEnabled)
        restored.resetGameSettings()
        #expect(!restored.soundsEnabled)
    }

    @MainActor @Test
    func everyAppearanceChoicePersistsInTheSelectedGame() throws {
        let token = UUID().uuidString
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("visitor-choices-\(token)")
        let suite = "WalkVisitorProfileTests.\(token)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: root)
        }

        let controller = EngineController(seed: 2468, saveRoot: root, preferences: Preferences(defaults: defaults))
        let gameID = try #require(controller.activeGameID)
        let folder = root.appendingPathComponent(gameID)
        let restored = Preferences(defaults: defaults)
        func checkSavedChoice() throws {
            let saved = try GameStore(folder: folder).visitorProfile()
            #expect(saved == controller.preferences.visitorProfile)
            restored.applyVisitorProfile(saved, gameID: gameID)
            #expect(restored.visitorProfile == controller.preferences.visitorProfile)
        }

        for choice in Preferences.VisitorSex.allCases {
            controller.preferences.visitorSex = choice
            try checkSavedChoice()
        }
        for choice in Preferences.VisitorSkin.allCases {
            controller.preferences.visitorSkin = choice
            try checkSavedChoice()
        }
        for choice in Preferences.VisitorHair.allCases {
            controller.preferences.visitorHair = choice
            try checkSavedChoice()
        }
        for choice in Preferences.VisitorClothes.allCases {
            controller.preferences.visitorClothes = choice
            try checkSavedChoice()
        }
    }

    @MainActor @Test
    func profilesStayWithEachGameAndNewGamesResetToDefaults() throws {
        let (preferences, suite) = try isolatedPreferences()
        defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }

        preferences.selectVisitorGame("first", isNewGame: true)
        #expect(preferences.setVisitorName("Mia"))
        preferences.visitorSex = .male
        preferences.visitorSkin = .dark
        preferences.visitorHair = .red
        preferences.visitorClothes = .green

        preferences.selectVisitorGame("second", isNewGame: true)
        #expect(preferences.visitorName == Preferences.newGameVisitorProfile.name)
        #expect(preferences.visitorSex == .female)
        #expect(preferences.visitorSkin == .medium)
        #expect(preferences.visitorHair == .brown)
        #expect(preferences.visitorClothes == .blue)
        #expect(preferences.setVisitorName("Noor"))
        preferences.visitorHair = .black

        preferences.selectVisitorGame("first")
        #expect(preferences.visitorName == "Mia")
        #expect(preferences.visitorSex == .male)
        #expect(preferences.visitorSkin == .dark)
        #expect(preferences.visitorHair == .red)
        #expect(preferences.visitorClothes == .green)
        preferences.selectVisitorGame("second")
        #expect(preferences.visitorName == "Noor")
        #expect(preferences.visitorHair == .black)
    }

    @MainActor @Test
    func visitorNameUsesNonemptyTwentyCharacterLimit() throws {
        let (preferences, suite) = try isolatedPreferences()
        defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        preferences.selectVisitorGame("first", isNewGame: true)

        #expect(!preferences.setVisitorName(" \n "))
        #expect(!preferences.setVisitorName(String(repeating: "a", count: 21)))
        #expect(preferences.setVisitorName(String(repeating: "🙂", count: 20)))
        #expect(!preferences.setVisitorName(String(repeating: "🙂", count: 21)))
    }

    @MainActor @Test
    func legacyGlobalProfileMigratesToFirstSelectedSavedGame() throws {
        let suite = "WalkVisitorProfileTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("Robin", forKey: "visitorName")
        defaults.set("male", forKey: "visitorSex")
        defaults.set("dark", forKey: "visitorSkin")
        defaults.set("red", forKey: "visitorHair")
        defaults.set("green", forKey: "visitorClothes")

        let preferences = Preferences(defaults: defaults)
        preferences.selectVisitorGame("legacy")
        #expect(preferences.visitorName == "Robin")
        #expect(preferences.visitorSex == .male)
        #expect(preferences.visitorSkin == .dark)
        #expect(preferences.visitorHair == .red)
        #expect(preferences.visitorClothes == .green)

        preferences.selectVisitorGame("fresh", isNewGame: true)
        preferences.selectVisitorGame("legacy")
        #expect(preferences.visitorName == "Robin")
        #expect(preferences.visitorSex == .male)
        #expect(preferences.visitorSkin == .dark)
        #expect(preferences.visitorHair == .red)
        #expect(preferences.visitorClothes == .green)
    }

    @MainActor @Test
    func legacyPerGameProfileImportsIntoSQLiteWithoutDeletingDefaults() throws {
        let token = UUID().uuidString
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("visitor-profile-\(token)")
        let suite = "WalkVisitorProfileTests.\(token)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: root)
        }

        let initial = EngineController(seed: 2468, saveRoot: root, preferences: Preferences(defaults: defaults))
        let gameID = try #require(initial.activeGameID)
        defaults.removeObject(forKey: "visitorProfilePersistenceMigrated.\(gameID)")
        defaults.set("Mila", forKey: "visitorProfile.\(gameID).name")
        defaults.set("male", forKey: "visitorProfile.\(gameID).sex")
        defaults.set("dark", forKey: "visitorProfile.\(gameID).skin")
        defaults.set("red", forKey: "visitorProfile.\(gameID).hair")
        defaults.set("green", forKey: "visitorProfile.\(gameID).clothes")

        let reopened = EngineController(saveRoot: root, preferences: Preferences(defaults: defaults))
        #expect(reopened.activeGameID == gameID)
        #expect(reopened.preferences.visitorProfile == VisitorProfile(
            name: "Mila", sex: "male", skin: "dark", hair: "red", clothes: "green"))
        #expect(defaults.bool(forKey: "visitorProfilePersistenceMigrated.\(gameID)"))
        #expect(defaults.string(forKey: "visitorProfile.\(gameID).name") == "Mila")

        let savedProfile = try GameStore(folder: root.appendingPathComponent(gameID)).visitorProfile()
        #expect(savedProfile == reopened.preferences.visitorProfile)
    }

    @MainActor @Test
    func newGameDefaultsPersistAndProfilesReturnAfterGameSwitching() throws {
        let token = UUID().uuidString
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("visitor-switch-\(token)")
        let suite = "WalkVisitorProfileTests.\(token)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: root)
        }

        let controller = EngineController(seed: 2468, saveRoot: root, preferences: Preferences(defaults: defaults))
        let firstID = try #require(controller.activeGameID)
        let firstStore = try GameStore(folder: root.appendingPathComponent(firstID))
        #expect(try firstStore.visitorProfile() == Preferences.newGameVisitorProfile)
        #expect(controller.preferences.setVisitorName("Maya"))
        controller.preferences.visitorHair = .red
        #expect(controller.saveGame())

        #expect(controller.createGame(seed: 1357))
        let secondID = try #require(controller.activeGameID)
        #expect(secondID != firstID)
        #expect(controller.preferences.visitorProfile == Preferences.newGameVisitorProfile)
        #expect(try GameStore(folder: root.appendingPathComponent(secondID)).visitorProfile() ==
                Preferences.newGameVisitorProfile)
        #expect(controller.preferences.setVisitorName("Noor"))
        controller.preferences.visitorSkin = .dark
        #expect(controller.openGame(id: firstID))
        #expect(controller.preferences.visitorName == "Maya")
        #expect(controller.preferences.visitorHair == .red)
        #expect(controller.openGame(id: secondID))
        #expect(controller.preferences.visitorName == "Noor")
        #expect(controller.preferences.visitorSkin == .dark)
    }

    @MainActor @Test
    func failedVisitorProfileSaveIsPresentedByPreferences() throws {
        let (preferences, suite) = try isolatedPreferences()
        defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        preferences.onVisitorProfileChange = { _ in false }

        preferences.visitorSex = .male
        #expect(preferences.visitorProfileSaveError != nil)
    }
}
