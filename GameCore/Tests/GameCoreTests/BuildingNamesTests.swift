import Foundation
import Testing
@testable import GameCore

@Suite struct BuildingNamesTests {
    @Test func listsAreLargeShortAndDigitFree() {
        for language in NameLanguage.allCases {
            for type in BuildingType.allCases {
                let names = BuildingNames.names(for: type, language: language)
                #expect(names.count >= 12, "\(type) \(language)")
                #expect(names.allSatisfy { $0.count <= Balance.nameMaximumLength && !$0.contains(where: \.isNumber) && !$0.isEmpty })
                #expect(Set(names.map { $0.lowercased() }).count == names.count)
            }
        }
    }

    @Test func starterBuildingNamesAreThematicUniqueAndStable() {
        for language in NameLanguage.allCases {
            let world = World(seed: 5, language: language)
            let named = [world.villageName, world.queenName, world.main.name] + world.houses.map(\.name)
                + world.buildings.map(\.name) + world.people.map(\.name) + world.cats.map(\.name)
                + world.coops.flatMap { $0.animals.map(\.name) }
            #expect(Set(named.map { $0.lowercased() }).count == named.count)
            #expect(BuildingNames.names(for: .main, language: language).contains(world.main.name))
            #expect(world.houses.allSatisfy { BuildingNames.names(for: .house, language: language).contains($0.name) })
            for building in world.buildings {
                #expect(BuildingNames.names(for: building.type, language: language).contains(building.name))
            }
        }
        #expect(World(seed: 5).main.name == World(seed: 5, language: .english).main.name)
        #expect(World(seed: 5).buildings.map(\.name) == World(seed: 5).buildings.map(\.name))
    }

    @Test func languagesDiffer() {
        let english = World(seed: 7, language: .english), dutch = World(seed: 7, language: .dutch)
        #expect(english.main.name != dutch.main.name)
        #expect(english.language == .english && dutch.language == .dutch)
    }

    @Test func exhaustionAddsAnAdjectiveNeverDigits() throws {
        var rng = SplitMix64(seed: 3)
        let base = BuildingNames.names(for: .school, language: .english)
        var used = Set(base.map { $0.lowercased() })
        for _ in 0..<5 {
            let name = try #require(BuildingNames.pick(type: .school, language: .english, used: used, rng: &rng))
            #expect(!used.contains(name.lowercased()))
            #expect(name.count <= Balance.nameMaximumLength && !name.contains(where: \.isNumber))
            #expect(base.contains { name.hasSuffix($0) })
            used.insert(name.lowercased())
        }
    }

    @Test func newBuildingsUseWorldLanguageAndStayUnique() {
        let engine = GameEngine(seed: 12, language: .dutch)
        engine.advance(minutes: Balance.minutesPerDay * 30)
        let names = engine.world.buildings.map(\.name) + engine.world.houses.map(\.name) + [engine.world.main.name]
        #expect(Set(names.map { $0.lowercased() }).count == names.count)
        for b in engine.world.buildings {
            #expect(b.name.count <= Balance.nameMaximumLength && !b.name.contains(where: \.isNumber))
            #expect(BuildingNames.names(for: b.type, language: .dutch).contains { b.name.hasSuffix($0) })
        }
        let repeat1 = GameEngine(seed: 12, language: .dutch)
        repeat1.advance(minutes: Balance.minutesPerDay * 30)
        #expect(repeat1.world.buildings.map(\.name) == engine.world.buildings.map(\.name))
    }

    @Test func oldSavesWithoutLanguageDecodeAsEnglish() throws {
        let world = World(seed: 2)
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(world)) as? [String: Any])
        object.removeValue(forKey: "language")
        let restored = try JSONDecoder().decode(World.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(restored.language == nil)
        #expect(GameEngine(world: restored).generateBuildingName(.market) != nil)
    }
}

@Suite struct RouteProgressTests {
    @Test func progressIsDerivedAndConsistentWithJourney() throws {
        let engine = GameEngine(seed: 91)
        engine.advance(minutes: Balance.departureMinute + 1)
        var checked = 0
        for _ in 0..<40 {
            engine.advance(minutes: 1)
            for view in engine.snapshot.workers where !view.route.isEmpty {
                #expect(view.routeStepMinutes.count == view.route.count - 1)
                #expect(view.routeProgress >= 0 && view.routeProgress < 1)
                #expect(view.routeStepMinutes.allSatisfy { $0 > 0 })
                checked += 1
            }
            for view in engine.snapshot.workers where view.route.isEmpty {
                #expect(view.routeProgress == 0 && view.routeStepMinutes.isEmpty)
            }
        }
        #expect(checked > 0)
    }

    @Test func fractionalStepGivesNonZeroProgress() throws {
        var world = World(seed: 91)
        world.people[0].journey = .init(purpose: .home, points: [GridPoint(x: 0, y: 0), GridPoint(x: 1, y: 1), GridPoint(x: 2, y: 1)],
                                       next: 1, remainingOnEdge: sqrt(2.0) * Balance.walkingMinutesPerHouseWidth / 2)
        let timing = world.routeTimes(world.people[0].journey)
        #expect(abs(timing.progress - 0.5) < 1e-9)
        #expect(timing.steps.count == 2)
        // D-595: a journey saved before the slowdown (no pace) keeps the D-392 pace.
        world.people[0].journey?.walkingMinutesPerHouseWidth = nil
        world.people[0].journey?.remainingOnEdge = sqrt(2.0) * Balance.legacyWalkingMinutesPerHouseWidth / 2
        let legacy = world.routeTimes(world.people[0].journey)
        #expect(abs(legacy.progress - 0.5) < 1e-9)
        #expect(abs(legacy.steps[0] - sqrt(2.0)) < 1e-9)
    }
}
