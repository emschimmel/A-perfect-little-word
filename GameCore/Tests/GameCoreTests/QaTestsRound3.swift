import Foundation
import Testing
@testable import GameCore

@Suite struct QaTestsRound3 {
    private func sortedJSON<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(value)
    }

    @Test func riskLevelsIncludingZeroSurviveWorldSaveAndSnapshotV9() throws {
        let engine = GameEngine(seed: 425)
        let houseIDs = engine.world.houses.map(\.id)
        #expect(engine.setGeneralRisk(6))
        #expect(engine.setHouseholdRisk(houseID: houseIDs[0], 5))
        #expect(engine.setHouseholdRisk(houseID: houseIDs[1], 2))

        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: sortedJSON(engine.world)))
        #expect(try sortedJSON(engine.snapshot) == sortedJSON(restored.snapshot))
        #expect(restored.snapshot.schemaVersion == 24)
        #expect(restored.snapshot.generalRiskLevel == 6)
        #expect(restored.snapshot.houses.first { $0.id == houseIDs[0] }?.riskLevel == 5)
        #expect(restored.snapshot.houses.first { $0.id == houseIDs[1] }?.riskLevel == 2)

        let unchanged = GameEngine(seed: 425)
        let zero = GameEngine(seed: 425)
        #expect(zero.snapshot.generalRiskLevel == 0)
        #expect(zero.snapshot.houses.allSatisfy { $0.riskLevel == 0 })
        #expect(zero.setGeneralRisk(0))
        for houseID in zero.world.houses.map(\.id) {
            #expect(zero.setHouseholdRisk(houseID: houseID, 0))
        }
        #expect(try sortedJSON(unchanged.snapshot) == sortedJSON(zero.snapshot))
        let zeroRestored = GameEngine(world: try JSONDecoder().decode(World.self, from: sortedJSON(zero.world)))
        #expect(zeroRestored.snapshot.generalRiskLevel == 0)
        #expect(zeroRestored.snapshot.houses.allSatisfy { $0.riskLevel == 0 })
        #expect(try sortedJSON(zero.snapshot) == sortedJSON(zeroRestored.snapshot))
        for engine in [unchanged, zero, zeroRestored] { engine.advance(minutes: Balance.minutesPerDay * 10) }
        #expect(try sortedJSON(unchanged.snapshot) == sortedJSON(zero.snapshot))
        #expect(try sortedJSON(unchanged.snapshot) == sortedJSON(zeroRestored.snapshot))
        print("QA-RISK-ROUNDTRIP seed=425 schema=\(restored.snapshot.schemaVersion) general=6 houses=5,2 zero=0,0,0 behavior=10-days-identical")
    }

    @Test func winterTemperatureAndSlipMatchD390() {
        for seed in UInt64(1)...32 {
            for minute in [3 * 60, 9 * 60, 15 * 60, 21 * 60] {
                let conditions = WorldCalendar.conditions(seed: seed, day: 41, minute: minute)
                let validRange = conditions.weather == .snow ? (-10 ... -5) : (-5 ... 2)
                #expect(validRange.contains(conditions.daytimeTemperature), "seed=\(seed) minute=\(minute) weather=\(conditions.weather) daytime=\(conditions.daytimeTemperature)")
                let nightOffset = WorldCalendar.isNight(minute: minute) ? -10 : 0
                #expect(conditions.temperature == conditions.daytimeTemperature + nightOffset,
                        "seed=\(seed) minute=\(minute) dayTemp=\(conditions.daytimeTemperature) temp=\(conditions.temperature)")
            }
        }
        for temperature in -20...10 {
            let expected: Double
            if temperature <= -10 { expected = 0.75 }
            else if temperature >= 0 { expected = 0 }
            else { expected = 0.75 * Double(-temperature) / 10 }
            #expect(abs(WorldCalendar.slipChance(temperature: temperature) - expected) < 1e-12,
                    "temperature=\(temperature)")
        }
        #expect(WorldCalendar.slipChance(temperature: 0) == 0)
        #expect(WorldCalendar.slipChance(temperature: -10) == 0.75)
        print("QA-WINTER-RANGES seeds=1...32 daytime=normal(-5...2),snow(-10...-5) nightOffset=-10 slip=-10:75%,0:0%")
    }

    @Test func generatedBuildingNamesStayUniqueShortAndDigitFreeInBothLanguages() {
        for language in NameLanguage.allCases {
            for seed in UInt64(1)...32 {
                let world = World(seed: seed, language: language)
                let names = [world.villageName, world.queenName, world.main.name]
                    + world.houses.map(\.name) + world.buildings.map(\.name)
                    + world.people.map(\.name) + world.cats.map(\.name)
                    + world.coops.flatMap { $0.animals.map(\.name) }
                #expect(Set(names.map { $0.lowercased() }).count == names.count,
                        "duplicate generated name language=\(language) seed=\(seed)")
                #expect(names.allSatisfy { $0.count <= Balance.nameMaximumLength && !$0.contains(where: \.isNumber) },
                        "invalid generated name language=\(language) seed=\(seed)")
                #expect(world.buildings.allSatisfy { building in
                    BuildingNames.names(for: building.type, language: language).contains(building.name)
                }, "building name not from locale list language=\(language) seed=\(seed)")
            }
        }
        print("QA-BUILDING-NAMES languages=dutch,english seeds=1...32 limit=20 graphemes digits=none duplicates=none")
    }

    @Test func birthDeathAndConstructionEmitStructuredEvents() throws {
        var birthEngine: GameEngine?
        for seed in UInt64(0)..<100 {
            var world = World(seed: seed)
            world.houses[0].level = 3
            let candidate = GameEngine(world: world)
            candidate.checkBirths()
            if candidate.world.events.contains(where: { $0.kind == .birth }) {
                birthEngine = candidate
                break
            }
        }
        let born = try #require(birthEngine)
        let birth = try #require(born.world.events.first { $0.kind == .birth })
        #expect(birth.defaultSeverity == .normal)
        #expect(birth.facts.contains { $0.key == "subject" && $0.entityID != nil })

        var deathWorld = World(seed: 9)
        deathWorld.people[0].kind = .child
        deathWorld.people[1].isDead = true
        deathWorld.people[0].adultAbsentSince = 0
        deathWorld.minute = Balance.minutesPerDay - 1
        let deathEngine = GameEngine(world: deathWorld)
        deathEngine.advance(minutes: 1)
        let death = try #require(deathEngine.world.events.first { $0.kind == .villagerDeath })
        #expect(death.facts.contains { $0.key == "cause" && $0.text == "parentless" })

        var constructionWorld = World(seed: 12)
        constructionWorld.firstMarketEligibleDay = nil
        constructionWorld.queenWood = 100
        constructionWorld.queenIron = 100
        constructionWorld.queenStone = 100
        let constructionEngine = GameEngine(world: constructionWorld)
        let project = try #require(constructionEngine.prepareConstruction(for: constructionEngine.world.people[0]))
        constructionEngine.world.people[0].job = .init(kind: .builder, buildingID: project.building.id, skill: 5)
        constructionEngine.world.people[0].workedToday = true
        constructionEngine.world.constructionProject?.workUnits = min(project.targetLevel, Balance.maximumConstructionWorkdays) * Balance.builderBaseWorkUnits - Balance.builderBaseWorkUnits
        constructionEngine.finishConstructionDay()
        let completion = try #require(constructionEngine.world.events.first { event in
            (event.kind == .buildingCompleted || event.kind == .buildingUpgradeCompleted)
                && event.facts.contains { $0.key == "building" && $0.entityID == project.building.id }
        })
        #expect(completion.defaultSeverity == .normal)
        #expect(completion.facts.contains { $0.key == "buildingType" && $0.text == project.building.type.rawValue })
        print("QA-EVENTS birth=day\(birth.day) death=day\(death.day):parentless construction=day\(completion.day):\(completion.kind)")
    }
}
