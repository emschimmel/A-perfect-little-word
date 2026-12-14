import Foundation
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
        #expect(preferences.visitorName == "Alex")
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
}
