import Foundation
import Testing
@testable import GameCore

@Suite struct QaTestsRound2 {
    private let seeds: [UInt64] = [1, 12, 42, 1337]

    private func sortedJSON<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(value)
    }

    private func assertInvariants(_ engine: GameEngine, seed: UInt64) {
        let world = engine.world
        let snapshot = engine.snapshot
        #expect(world.failure == nil, "seed=\(seed), day=\(world.day), failure=\(world.failure ?? "none")")
        #expect(snapshot.resourceTotals.allSatisfy { $0.amount >= 0 }, "negative resource total; seed=\(seed), day=\(world.day)")
        #expect(world.houses.allSatisfy { house in
            house.food >= 0 && house.wood >= 0 && house.iron >= 0 && house.stone >= 0 && house.goods >= 0 && house.nails >= 0 && house.bricks >= 0 && house.budget >= 0
        }, "negative house stock; seed=\(seed), day=\(world.day)")
        #expect(world.people.allSatisfy { person in
            person.carriedAmount >= 0 && person.carriedBricks >= 0 &&
            (person.carriedUpgradeWood ?? 0) >= 0 && (person.carriedUpgradeIron ?? 0) >= 0 &&
            person.skills.allSatisfy { (0...Balance.maximumWorkSkill).contains($0.level) }
        }, "negative carried stock or invalid skill; seed=\(seed), day=\(world.day)")
        #expect(world.queenFood >= 0 && world.queenWood >= 0 && world.queenIron >= 0 && world.queenStone >= 0 && world.queenBricks >= 0,
                "negative main-building stock; seed=\(seed), day=\(world.day)")
        #expect(world.houses.allSatisfy { house in world.people.filter { !$0.isDead && $0.homeID == house.id }.count <= Balance.houseCapacity(level: house.level) },
                "house capacity exceeded; seed=\(seed), day=\(world.day)")
        #expect(Set(world.people.map(\.id)).count == world.people.count, "duplicate person IDs; seed=\(seed), day=\(world.day)")
        #expect(Set(world.houses.map(\.id)).count == world.houses.count, "duplicate house IDs; seed=\(seed), day=\(world.day)")
        let structures = [world.main.position] + world.houses.map(\.position) + world.buildings.map(\.position)
        #expect(Set(structures).count == structures.count, "overlapping structures; seed=\(seed), day=\(world.day)")
        #expect(world.houses.allSatisfy { house in
            world.roads.contains { abs($0.x - house.position.x) + abs($0.y - house.position.y) == 1 }
        }, "house lacks road frontage; seed=\(seed), day=\(world.day)")
    }

    @Test func riskLevelsAreInSnapshotAndWorldSave() throws {
        let engine = GameEngine(seed: 425)
        let ids = engine.world.houses.map(\.id)
        #expect(engine.snapshot.generalRiskLevel == 0)
        #expect(ids.allSatisfy { id in engine.snapshot.houses.first { $0.id == id }?.riskLevel == 0 })
        #expect(engine.setGeneralRisk(6))
        #expect(engine.setHouseholdRisk(houseID: ids[0], 5))
        #expect(engine.setHouseholdRisk(houseID: ids[1], 2))
        let encodedWorld = try sortedJSON(engine.world)
        let restoredWorld = try JSONDecoder().decode(World.self, from: encodedWorld)
        let restored = GameEngine(world: restoredWorld)
        #expect(try sortedJSON(engine.snapshot) == sortedJSON(restored.snapshot))
        #expect(restored.snapshot.schemaVersion == 15)
        #expect(restored.snapshot.generalRiskLevel == 6)
        #expect(restored.snapshot.houses.first { $0.id == ids[0] }?.riskLevel == 5)
        #expect(restored.snapshot.houses.first { $0.id == ids[1] }?.riskLevel == 2)
        print("QA-RISK seed=425 general=\(restored.snapshot.generalRiskLevel) household=\(restored.snapshot.houses.map(\.riskLevel)) strictness=\(restored.snapshot.queen.strictness)")
    }

    @Test func seasonalWeatherAndTemperatureStayWithinD390Ranges() {
        var observed = Set<Weather>()
        for seed in UInt64(0)..<64 {
            for day in 1...80 {
                let season = WorldCalendar.season(day: day)
                for minute in [3 * 60, 9 * 60, 15 * 60, 21 * 60] {
                    let conditions = WorldCalendar.conditions(seed: seed, day: day, minute: minute)
                    let weatherSeason = WorldCalendar.season(day: minute < Balance.firstWeatherChangeMinute ? max(day - 1, 1) : day)
                    let allowed: Set<Weather>
                    switch weatherSeason {
                    case .summer: allowed = [.sunny, .heatwave]
                    case .autumn, .spring: allowed = [.sunny, .rain, .storm]
                    case .winter: allowed = [.sunny, .snow]
                    }
                    #expect(allowed.contains(conditions.weather), "seed=\(seed), day=\(day), season=\(weatherSeason), weather=\(conditions.weather)")
                    let daytimeRange = WorldCalendar.temperatureRange(season: weatherSeason, weather: conditions.weather)
                    #expect(daytimeRange.contains(conditions.daytimeTemperature), "daytime temperature out of range: seed=\(seed), day=\(day), \(conditions)")
                    #expect(conditions.temperature == conditions.daytimeTemperature + (WorldCalendar.isNight(minute: minute) ? Balance.nightTemperatureOffset : 0))
                    #expect(conditions.slipChance == (season == .winter ? WorldCalendar.slipChance(temperature: conditions.temperature) : 0))
                    observed.insert(conditions.weather)
                }
            }
        }
        #expect(observed == Set(Weather.allCases))
    }

    @Test func winterSlipEmitsStructuredEventAndRestoresContinuation() throws {
        let day = 41
        let minute = 9 * 60
        let seed = try #require((UInt64(1)...1000).first { candidate in
            let conditions = WorldCalendar.conditions(seed: candidate, day: day, minute: minute)
            var initial = World(seed: candidate)
            return conditions.slipChance > 0 && initial.rng.nextUnit() < conditions.slipChance
        })
        var world = World(seed: seed)
        world.day = day
        world.minute = minute - 1
        world.coopScheduledDay = day
        world.coops = []
        world.cats = []
        world.mice = []
        for index in 1..<world.people.count { world.people[index].isDead = true }
        let home = try #require(world.houses.first { $0.id == world.people[0].homeID })
        world.people[0].position = home.position
        world.people[0].job = .init(kind: .plant, buildingID: nil, skill: 1)
        world.people[0].journey = .init(purpose: .exploration, points: [home.position, GridPoint(x: home.position.x + 1, y: home.position.y)])
        let engine = GameEngine(world: world)
        engine.advance(minutes: 1)
        let event = try #require(engine.snapshot.newEvents.first { $0.kind == .slippedOnIce })
        #expect(event.day == day && event.minuteOfDay == minute)
        #expect(event.defaultSeverity == .normal)
        #expect(event.facts.contains { $0.key == "subject" && $0.entityID == world.people[0].id })
        #expect(event.facts.contains { $0.key == "temperature" && $0.number == WorldCalendar.conditions(seed: seed, day: day, minute: minute).temperature })
        #expect(event.facts.contains { $0.key == "delayMinutes" && $0.number == Balance.slipTravelDelayMinutes })
        #expect(event.facts.contains { $0.key == "x" && $0.number == home.position.x })
        #expect(event.facts.contains { $0.key == "y" && $0.number == home.position.y })
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: sortedJSON(engine.world)))
        engine.advance(minutes: Balance.slipTravelDelayMinutes + 1)
        restored.advance(minutes: Balance.slipTravelDelayMinutes + 1)
        #expect(try sortedJSON(engine.snapshot) == sortedJSON(restored.snapshot))
        #expect(engine.world.rng == restored.world.rng)
        print("QA-SLIP seed=\(seed) day=\(day) minute=\(minute) temperature=\(WorldCalendar.conditions(seed: seed, day: day, minute: minute).temperature) events=\(engine.world.events.filter { $0.kind == .slippedOnIce }.count)")
    }

    @Test func hundredDaySoaksAreDeterministicAndRoundTripAtDayThirty() throws {
        for seed in seeds {
            let original = GameEngine(seed: seed)
            var restored: GameEngine?
            for completedDay in 1...100 {
                original.advance(minutes: Balance.minutesPerDay)
                if completedDay == 30 {
                    restored = GameEngine(world: try JSONDecoder().decode(World.self, from: sortedJSON(original.world)))
                    #expect(try sortedJSON(original.snapshot) == sortedJSON(try #require(restored).snapshot), "round-trip snapshot mismatch; seed=\(seed), day=30")
                    #expect(try original.world.rng == #require(restored).world.rng)
                } else if completedDay > 30 {
                    try #require(restored).advance(minutes: Balance.minutesPerDay)
                }
                assertInvariants(original, seed: seed)
                if completedDay > 30 { assertInvariants(try #require(restored), seed: seed) }
                if completedDay > 30 {
                    #expect(try sortedJSON(original.snapshot) == sortedJSON(try #require(restored).snapshot), "determinism mismatch; seed=\(seed), day=\(completedDay)")
                    #expect(try original.world.rng == #require(restored).world.rng, "RNG mismatch; seed=\(seed), day=\(completedDay)")
                }
            }
            let births = original.world.events.filter { $0.kind == .birth }.count
            let starvationDeaths = original.world.events.filter { event in
                event.kind == .villagerDeath && event.facts.contains { $0.key == "cause" && $0.text == "starvation" }
            }.count
            #expect(original.world.day == 101 || original.world.gameOver)
            #expect(try sortedJSON(original.world) == sortedJSON(try #require(restored).world), "100-day saved worlds differ; seed=\(seed)")
            print("QA-SOAK-100 seed=\(seed) day=\(original.world.day) population=\(original.world.people.count) alive=\(original.world.people.filter { !$0.isDead }.count) births=\(births) starvationDeaths=\(starvationDeaths) houses=\(original.world.houses.count) levels=\(original.world.houses.map(\.level)) food=\(original.world.houses.map(\.food))")
        }
    }
}
