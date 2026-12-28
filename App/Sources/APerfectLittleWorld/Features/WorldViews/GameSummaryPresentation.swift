import Foundation
import Persistence

@MainActor
enum GameSummaryPresentation {
    static func overview(_ game: GameSummary, preferences: Preferences) -> String {
        let locale = EventPresentation.locale(preferences)
        let day = game.day.formatted(.number.locale(locale))
        let population = game.population.formatted(.number.locale(locale))
        let season = game.season.isEmpty ? "0" : preferences.text(game.season)
        let status = preferences.text(game.isGameOver ? "games.status.finished" : "games.status.inProgress")
        let difficulty = preferences.text("difficulty.\(game.difficulty)")
        let difficultyLabel = difficulty == "difficulty.\(game.difficulty)" ? game.difficulty.capitalized : difficulty
        return "\(preferences.text("games.summary.day")) \(day) · \(preferences.text("games.summary.population")): \(population) · \(season) · \(status) · \(preferences.text("games.summary.difficulty")): \(difficultyLabel)"
    }

    static func dates(_ game: GameSummary, preferences: Preferences) -> String {
        let format = Date.FormatStyle(date: .abbreviated, time: .shortened).locale(EventPresentation.locale(preferences))
        func display(_ date: Date) -> String { date == .distantPast ? "0" : date.formatted(format) }
        return "\(preferences.text("games.summary.created")): \(display(game.createdAt)) · \(preferences.text("games.summary.lastPlayed")): \(display(game.lastPlayedAt))"
    }
}
