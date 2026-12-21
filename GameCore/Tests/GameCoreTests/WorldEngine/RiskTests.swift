import Foundation
import Testing
@testable import GameCore

@Suite struct RiskTests {
    @Test func settingsWeightsAndValidation() throws {
        let engine = GameEngine(seed: 42)
        let home = try #require(engine.world.houses.first?.id)
        #expect(!engine.setGeneralRisk(-1))
        #expect(!engine.setGeneralRisk(7))
        #expect(!engine.setHouseholdRisk(houseID: -1, 6))
        #expect(!engine.setHouseholdRisk(houseID: home, 7))
        #expect(engine.setGeneralRisk(6))
        #expect(engine.setHouseholdRisk(houseID: home, 6))
        #expect(engine.setGeneralRisk(0))
        #expect(engine.snapshot.houses.first { $0.id == home }?.effectiveRisk == 3)
        #expect(engine.setHouseholdRisk(houseID: home, 0))
        #expect(engine.setGeneralRisk(6))
        #expect(engine.snapshot.houses.first { $0.id == home }?.effectiveRisk == 1.98)
        #expect(engine.setHouseholdRisk(houseID: home, 6))
        let expected = [4.98, 4.35, 3.72, 3.09, 2.46, 1.83, 1.2]
        for (index, strictness) in QueenStrictness.allCases.enumerated() {
            engine.world.strictness = strictness
            let view = try #require(engine.snapshot.houses.first { $0.id == home })
            #expect(abs(view.effectiveRisk - expected[index]) < 0.00001)
            #expect(view.riskLevel == 6 && engine.snapshot.generalRiskLevel == 6)
        }
        let decoded = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world))
        #expect(decoded.generalRiskLevel == 6)
        #expect(decoded.houses.first { $0.id == home }?.riskLevel == 6)
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(engine.world)) as? [String: Any])
        object.removeValue(forKey: "generalRiskLevel")
        var houses = try #require(object["houses"] as? [[String: Any]])
        for index in houses.indices { houses[index].removeValue(forKey: "riskLevel") }
        object["houses"] = houses
        let old = try JSONDecoder().decode(World.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(old.snapshot().generalRiskLevel == 0)
        #expect(old.snapshot().houses.allSatisfy { $0.riskLevel == 0 && $0.effectiveRisk == 0 })
    }

    @Test func zeroRiskPreservesDeterminism() throws {
        let a = GameEngine(seed: 42), b = GameEngine(seed: 42)
        #expect(b.setGeneralRisk(0))
        for house in b.world.houses { #expect(b.setHouseholdRisk(houseID: house.id, 0)) }
        a.advance(minutes: Balance.minutesPerDay * 10)
        b.advance(minutes: Balance.minutesPerDay * 10)
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        #expect(try encoder.encode(a.snapshot) == encoder.encode(b.snapshot))
    }

    @Test func riskAllowsPregnancyWithSmallerReserveAndPrefersLowerSkillBuilder() throws {
        var world = World(seed: 42)
        world.houses[0].level = 3
        world.houses[0].food = 5
        world.people[0].skills = [.init(skill: .buildingEfficiency, level: 8)]
        world.people[1].skills = [.init(skill: .buildingEfficiency, level: 4)]
        let baseline = GameEngine(world: world)
        for _ in 0..<20 { baseline.checkBirths() }
        #expect(baseline.world.people.count == 4)
        #expect(baseline.world.people.allSatisfy { $0.pregnancyDueDay == nil })
        let risky = GameEngine(world: world)
        #expect(risky.setGeneralRisk(6))
        #expect(risky.setHouseholdRisk(houseID: world.houses[0].id, 6))
        let order = risky.jobAssignmentOrder().map { risky.world.people[$0].id }
        #expect(order.first == world.people[1].id)
        for _ in 0..<20 { risky.checkBirths() }
        let mother = try #require(risky.world.people.first {
            $0.homeID == world.houses[0].id && $0.pregnancyDueDay != nil
        })
        #expect(risky.world.people.count == 4)
        #expect(risky.world.houses[0].food == 5)
        risky.world.day = try #require(mother.pregnancyDueDay)
        risky.checkBirths()
        #expect(risky.world.people.contains { $0.kind == .child && $0.homeID == world.houses[0].id })
    }

    @Test func nonzeroRiskIsDeterministicAcrossSaveRestore() throws {
        let first = GameEngine(seed: 1337)
        #expect(first.setGeneralRisk(6))
        for house in first.world.houses { #expect(first.setHouseholdRisk(houseID: house.id, 6)) }
        first.advance(minutes: Balance.minutesPerDay * 15)
        let second = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(first.world)))
        first.advance(minutes: Balance.minutesPerDay * 15)
        second.advance(minutes: Balance.minutesPerDay * 15)
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        #expect(try encoder.encode(first.snapshot) == encoder.encode(second.snapshot))
        #expect(first.world.rng == second.world.rng)
    }

    @Test func riskPlansHouseExpansionBeforeAllSlotsAreTaken() {
        var world = World(seed: 42)
        world.houses[0].level = 3
        world.houses[0].food = 100
        let engine = GameEngine(world: world)
        #expect(!engine.householdWantsUpgrade(world.houses[0]))
        #expect(engine.upgradeRequirements(world.houses[0]) == nil)
        #expect(engine.setGeneralRisk(6))
        #expect(engine.setHouseholdRisk(houseID: world.houses[0].id, 6))
        #expect(engine.householdWantsUpgrade(engine.world.houses[0]))
        #expect(engine.upgradeRequirements(engine.world.houses[0]) != nil)
        engine.world.strictness = .extremelyStrict
        #expect(!engine.householdWantsUpgrade(engine.world.houses[0]))
    }



    @Test func riskSoaks() {
        for (strictness, risk) in [(QueenStrictness.friendly, 6), (.extremelyStrict, 0), (.extremelyStrict, 6)] {
            var birthTotal = 0, starvationTotal = 0
            for seed in [UInt64(1), 12, 42, 1337] {
                let engine = GameEngine(seed: seed)
                engine.setQueenStrictness(strictness)
                #expect(engine.setGeneralRisk(risk))
                for _ in 0..<100 {
                    for house in engine.world.houses { #expect(engine.setHouseholdRisk(houseID: house.id, risk)) }
                    engine.advance(minutes: Balance.minutesPerDay)
                    #expect(engine.world.failure == nil)
                    #expect(engine.snapshot.houses.allSatisfy { $0.residentIDs.count <= $0.capacity && $0.householdBudget >= 0 && $0.inventory.allSatisfy { $0.amount >= 0 } })
                    #expect(engine.snapshot.resourceTotals.allSatisfy { $0.amount >= 0 })
                    let positions = [engine.world.main.position] + engine.world.houses.map(\.position) + engine.world.buildings.map(\.position)
                    #expect(Set(positions).count == positions.count)
                    #expect(engine.world.houses.allSatisfy { house in
                        engine.world.roads.contains { abs($0.x - house.position.x) + abs($0.y - house.position.y) == 1 }
                    })
                    #expect(engine.world.people.allSatisfy { $0.carriedAmount >= 0 && $0.skills.allSatisfy { (0...Balance.maximumWorkSkill).contains($0.level) } })
                    #expect(engine.world.queenWood >= 0 && engine.world.queenIron >= 0 && engine.world.queenStone >= 0 && engine.world.queenBricks >= 0)
                    if engine.world.gameOver || engine.world.failure != nil { break }
                }
                let births = engine.world.events.filter { $0.kind == .birth }.count
                let deaths = engine.world.events.filter { $0.kind == .villagerDeath }
                let starvation = deaths.filter { $0.facts.contains { $0.text == "starvation" } }.count
                birthTotal += births; starvationTotal += starvation
                print("RISK-SOAK strictness=\(strictness) risk=\(risk) seed=\(seed) day=\(engine.world.day) births=\(births) deaths=\(deaths.count) starvation=\(starvation) alive=\(engine.world.people.filter { !$0.isDead }.count) houses=\(engine.world.houses.count) buildings=\(engine.world.buildings.count + engine.world.houses.count + 1)")
            }
            if strictness == .friendly && risk == 6 {
                #expect((8...28).contains(birthTotal), "D-424: average 2–7 births across four seeds; got \(birthTotal)/4")
                #expect((0...24).contains(starvationTotal), "D-488: average 0–6 starvation deaths across four seeds; got \(starvationTotal)/4")
            }
        }
    }

}
