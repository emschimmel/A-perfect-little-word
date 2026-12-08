import Foundation
import Testing
import GameCore
import Persistence
@testable import APerfectLittleWorld

struct EventsAndGameSummaryTests {
    @MainActor @Test func filtersAreIndependentAndOverridesApplyImmediately() throws {
        let suite = "events-filter-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)
        preferences.language = .en
        let base = try #require(MockWorldSnapshot.make().newEvents.first)
        var a = base; a.id = 1; a.kind = .birth; a.day = 1; a.minuteOfDay = 60
        var b = a; b.id = 2; b.kind = .marketTrade
        var c = a; c.id = 3; c.day = 2
        let events = [a, b, c]
        #expect(EventPresentation.filtered(events, kind: "", severity: "", preferences: preferences).map(\.id) == [3, 2, 1])
        #expect(EventPresentation.filtered(events, kind: "birth", severity: "normal", preferences: preferences).map(\.id) == [3, 1])
        #expect(EventPresentation.filtered(events, kind: "birth", severity: "low", preferences: preferences).isEmpty)
        preferences.setSeverity(.critical, for: .birth)
        #expect(EventPresentation.filtered(events, kind: "birth", severity: "critical", preferences: preferences).map(\.id) == [3, 1])
        preferences.setSubscribed(false, for: .birth)
        #expect(EventPresentation.filtered(events, kind: "birth", severity: "critical", preferences: preferences).count == 2)
        preferences.setSeverity(nil, for: .birth)
        #expect(preferences.severity(a) == .normal)
    }

    @MainActor @Test func factsTranslateWithoutAlteringNamesAndShowNumbers() throws {
        let suite = "event-text-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)
        var event = try #require(MockWorldSnapshot.make().newEvents.first)
        event.facts = try JSONDecoder().decode([EventFact].self, from: Data("""
        [{"key":"subject","text":"queen","entityID":1},{"key":"action","text":"hatched"},{"key":"house","text":"Huis Zon","number":3,"entityID":2},{"key":"buyer","text":"queen"}]
        """.utf8))
        preferences.language = .en
        let en = EventPresentation.summary(event, preferences: preferences)
        #expect(en.contains("Person: queen"))
        #expect(en.contains("Action: Hatched"))
        #expect(en.contains("House: Huis Zon · 3"))
        #expect(en.contains("Buyer: Queen"))
        preferences.language = .nl
        let nl = EventPresentation.summary(event, preferences: preferences)
        #expect(nl.contains("Persoon: queen"))
        #expect(nl.contains("Actie: Uitgekomen"))
        #expect(nl.contains("Huis: Huis Zon · 3"))
        #expect(nl.contains("Koper: Koningin"))
    }

    @MainActor @Test func gameSummaryIncludesLocalizedSavedState() throws {
        let suite = "summary-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)
        let game = GameSummary(id: "1", name: "Dorp", createdAt: Date(timeIntervalSince1970: 0), lastPlayedAt: Date(timeIntervalSince1970: 1000), day: 3, population: 12, season: "summer", isGameOver: true)
        preferences.language = .en
        let en = GameSummaryPresentation.overview(game, preferences: preferences)
        #expect(en.contains("Day 3") && en.contains("Population: 12") && en.contains("Summer") && en.contains("Game over"))
        #expect(GameSummaryPresentation.dates(game, preferences: preferences).contains("Created:"))
        preferences.language = .nl
        let nl = GameSummaryPresentation.overview(game, preferences: preferences)
        #expect(nl.contains("Dag 3") && nl.contains("Inwoners: 12") && nl.contains("Zomer") && nl.contains("Spel afgelopen"))
        #expect(GameSummaryPresentation.dates(game, preferences: preferences).contains("Laatst gespeeld:"))
    }

    @Test func durationMatchesAnyMarketByBuildingID() throws {
        var snapshot = MockWorldSnapshot.make()
        var building = try #require(snapshot.buildings.first)
        building.type = .market
        building.hasWorkedToday = nil
        building.consecutiveIdleDays = nil
        building.consecutiveActiveDays = nil
        let data = Data("""
        {"id":99,"buildingID":\(building.id),"prices":[],"workerIDs":[],"isOpen":false,"unusedDays":2,"stalls":[]}
        """.utf8)
        snapshot.markets = [try JSONDecoder().decode(MarketView.self, from: data)]
        #expect(DetailPresentation.duration(building, in: snapshot) == .idle(2))
        var other = try #require(snapshot.buildings.first)
        other.id += 1000
        other.type = .woodGathererOffice
        other.hasWorkedToday = nil
        other.consecutiveIdleDays = nil
        other.consecutiveActiveDays = nil
        #expect(DetailPresentation.duration(other, in: snapshot) == .unavailable)
    }
}
