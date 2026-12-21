import Foundation
import Testing
@testable import GameCore

@Suite struct HouseholdDinnerTests {
    private func fixture(seed: UInt64 = 42, day: Int = 1) -> GameEngine {
        var world = World(seed: seed)
        world.day = day
        world.minute = Balance.dinnerMinute - 1
        world.buildings = []
        world.gatherables = []
        for i in world.houses.indices {
            world.houses[i].food = 100
            world.houses[i].foodInventory = FoodInventory(amounts: [.init(kind: .bread, quantity: 100)])
        }
        return GameEngine(world: world)
    }

    private func worker(_ engine: GameEngine, _ id: ID) throws -> WorkerView {
        try #require(engine.snapshot.workers.first { $0.id == id })
    }

    @Test func weatherRestrictionsIncludeFreezingBoundary() {
        func conditions(_ weather: Weather, _ temperature: Int) -> WorldCalendar.Conditions {
            .init(weather: weather, daytimeTemperature: temperature, temperature: temperature, slipChance: 0)
        }
        #expect(!GameEngine.canDineOutside(conditions(.sunny, -1)))
        #expect(!GameEngine.canDineOutside(conditions(.sunny, 0)))
        #expect(GameEngine.canDineOutside(conditions(.sunny, 1)))
        #expect(!GameEngine.canDineOutside(conditions(.rain, 15)))
        #expect(!GameEngine.canDineOutside(conditions(.storm, 15)))
        #expect(GameEngine.canDineOutside(conditions(.heatwave, 30)))
        #expect(GameEngine.canDineOutside(conditions(.snow, 1)))
    }

    @Test func oneSavedChoicePerHouseWithinDinnerWindow() throws {
        let engine = fixture()
        #expect(engine.snapshot.workers.allSatisfy { $0.dinnerLocation == nil })
        engine.advance(minutes: 1)
        for house in engine.world.houses {
            let dinner = try #require(house.dinner)
            #expect(dinner.day == engine.world.day)
            let residents = engine.snapshot.workers.filter { $0.homeID == house.id }
            #expect(residents.count == 2)
            #expect(residents.allSatisfy { $0.dinnerLocation == dinner.location })
            #expect(Set(dinner.servedPersonIDs) == Set(residents.map(\.id)))
            #expect(house.food == 90)
        }
        let bytes = try JSONEncoder().encode(engine.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: bytes))
        #expect(restored.snapshot.workers == engine.snapshot.workers)
        #expect(restored.world.houses.map(\.dinner?.location) == engine.world.houses.map(\.dinner?.location))
        engine.advance(minutes: Balance.dinnerEndMinute - Balance.dinnerMinute - 1)
        restored.advance(minutes: Balance.dinnerEndMinute - Balance.dinnerMinute - 1)
        #expect(engine.snapshot.workers.allSatisfy { $0.dinnerLocation != nil })
        #expect(restored.snapshot.workers == engine.snapshot.workers)
        engine.advance(minutes: 1)
        #expect(engine.snapshot.workers.allSatisfy { $0.dinnerLocation == nil })
    }

    @Test func choicesAreReproducibleAndBothLocationsOccur() throws {
        var seen = Set<DinnerLocation>()
        for seed in UInt64(1)...32 {
            let first = fixture(seed: seed)
            let second = fixture(seed: seed)
            let weather = WorldCalendar.conditions(seed: seed, day: 1, minute: Balance.dinnerMinute)
            #expect(GameEngine.canDineOutside(weather))
            first.advance(minutes: 1)
            second.advance(minutes: 1)
            let choices = first.world.houses.compactMap(\.dinner?.location)
            #expect(choices == second.world.houses.compactMap(\.dinner?.location))
            #expect(first.world.rng == second.world.rng)
            seen.formUnion(choices)
        }
        #expect(seen == Set([.diningRoom, .garden]))
    }

    @Test func unsuitableActualWeatherForcesIndoors() throws {
        var tested: Set<Weather> = []
        var testedFreezing = false
        for day in [21, 41, 61] {
            for seed in UInt64(1)...100 {
                let conditions = WorldCalendar.conditions(seed: seed, day: day, minute: Balance.dinnerMinute)
                guard !GameEngine.canDineOutside(conditions) else { continue }
                if conditions.temperature <= 0 { testedFreezing = true }
                if conditions.weather == .rain || conditions.weather == .storm { tested.insert(conditions.weather) }
                let engine = fixture(seed: seed, day: day)
                engine.advance(minutes: 1)
                #expect(engine.world.houses.allSatisfy { $0.dinner?.location == .diningRoom })
                if testedFreezing && tested == Set([.rain, .storm]) { break }
            }
        }
        #expect(testedFreezing)
        #expect(tested == Set([.rain, .storm]))
    }

    @Test func shortageRetainsExistingAllocationAndRng() throws {
        let engine = fixture()
        engine.world.houses[0].food = Balance.adultFoodPerDay / Balance.mealsPerDay
        engine.world.people[0].missedMeals = 1
        let fed = engine.world.people[0].id
        let hungry = engine.world.people[1].id
        let rng = engine.world.rng
        engine.advance(minutes: 1)
        #expect(engine.world.houses[0].food == 0)
        #expect(engine.world.people[0].missedMeals == 0)
        #expect(engine.world.people[1].missedMeals == 1)
        #expect(try worker(engine, fed).dinnerLocation != nil)
        #expect(try worker(engine, hungry).dinnerLocation == nil)
        #expect(engine.world.houses[0].dinner?.servedPersonIDs == [fed])
        #expect(engine.world.rng == rng)
    }

    @Test func tiedShortageKeepsOriginalSeededPriority() throws {
        let engine = fixture()
        engine.world.houses[0].food = Balance.adultFoodPerDay / Balance.mealsPerDay
        var expectedRng = engine.world.rng
        var ranked = [engine.world.people[0].id, engine.world.people[1].id]
        ranked.shuffle(using: &expectedRng)
        engine.advance(minutes: 1)
        #expect(engine.world.rng == expectedRng)
        #expect(engine.world.houses[0].dinner?.servedPersonIDs == [ranked[0]])
        #expect(try worker(engine, ranked[0]).dinnerLocation != nil)
        #expect(try worker(engine, ranked[1]).dinnerLocation == nil)
    }

    @Test func travellerAwayAtDinnerMissesMealAndKeepsRealRoute() throws {
        let engine = fixture()
        let id = engine.world.people[0].id
        let home = engine.world.houses[0].position
        let away = GridPoint(x: home.x + 3, y: home.y)
        engine.world.people[0].position = away
        engine.world.people[0].job = .init(kind: .market, buildingID: nil, skill: 1, finished: true)
        engine.world.people[0].journey = .init(purpose: .home, points: [away, .init(x: home.x + 2, y: home.y), .init(x: home.x + 1, y: home.y), home])
        engine.world.people[0].slipDelayUntil = Balance.dinnerMinute + 2
        engine.advance(minutes: 1)
        let view = try worker(engine, id)
        #expect(engine.world.houses[0].food == 95)
        #expect(engine.world.houses[0].dinner?.servedPersonIDs.contains(id) == false)
        #expect(engine.world.people[0].missedMeals == 1)
        #expect(view.dinnerLocation == nil)
        #expect(view.position == away)
        #expect(!view.route.isEmpty)
        #expect(view.insideBuildingID == nil)
        #expect(try worker(engine, engine.world.people[1].id).dinnerLocation != nil)
    }

    @Test func arrivalAtDinnerAndPreDinnerRestoreAreConsistent() throws {
        let engine = fixture()
        let id = engine.world.people[0].id
        let home = engine.world.houses[0].position
        let away = GridPoint(x: home.x + 1, y: home.y)
        engine.world.people[0].position = away
        engine.world.people[0].job = .init(kind: .market, buildingID: nil, skill: 1, finished: true)
        // A pre-D-595 journey (no saved pace) arrives after one legacy minute.
        engine.world.people[0].journey = .init(purpose: .home, points: [away, home], walkingMinutesPerHouseWidth: nil)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        engine.advance(minutes: 1)
        restored.advance(minutes: 1)
        let view = try worker(engine, id)
        #expect(view.position == nil)
        #expect(view.insideBuildingID == engine.world.houses[0].id)
        #expect(view.dinnerLocation != nil)
        #expect(try worker(restored, id) == view)
        #expect(restored.world.rng == engine.world.rng)
    }

    @Test func legacyWorldAndSnapshotDoNotInventDinner() throws {
        let engine = fixture()
        engine.advance(minutes: 1)
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(engine.world)) as? [String: Any])
        var houses = try #require(json["houses"] as? [[String: Any]])
        for i in houses.indices { houses[i].removeValue(forKey: "dinner") }
        json["houses"] = houses
        let old = try JSONDecoder().decode(World.self, from: JSONSerialization.data(withJSONObject: json))
        let restored = GameEngine(world: old)
        #expect(restored.snapshot.workers.allSatisfy { $0.dinnerLocation == nil })
        restored.advance(minutes: 1)
        #expect(restored.snapshot.workers.allSatisfy { $0.dinnerLocation == nil })
        restored.world.day += 1
        restored.world.minute = Balance.dinnerMinute - 1
        restored.advance(minutes: 1)
        #expect(restored.snapshot.workers.allSatisfy { $0.dinnerLocation != nil })

        var snapshot = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(MockWorldSnapshot.make())) as? [String: Any])
        var workers = try #require(snapshot["workers"] as? [[String: Any]])
        for i in workers.indices { workers[i].removeValue(forKey: "dinnerLocation") }
        snapshot["workers"] = workers
        snapshot["schemaVersion"] = 21
        let oldSnapshot = try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: snapshot))
        #expect(oldSnapshot.workers.allSatisfy { $0.dinnerLocation == nil })
        snapshot["schemaVersion"] = 22
        let currentSnapshot = try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: snapshot))
        #expect(currentSnapshot.workers.allSatisfy { $0.dinnerLocation == nil })
    }
}
