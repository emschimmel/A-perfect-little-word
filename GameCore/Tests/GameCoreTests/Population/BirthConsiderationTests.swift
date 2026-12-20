import Foundation
import Testing
@testable import GameCore

@Suite struct BirthConsiderationTests {
    func projected(_ world: World, _ house: Int = 0) -> BirthConsideration {
        world.snapshot().houses.first { $0.id == world.houses[house].id }!.birthConsideration!
    }

    @Test func projectionTracksCurrentConditionsAndNotMoney() {
        var w = World(seed: 42)
        let home = w.houses[0].id
        let adults = w.people.indices.filter { w.people[$0].homeID == home }
        w.people[adults[0]].sex = .female
        w.people[adults[1]].sex = .male
        w.houses[0].budget = 0
        #expect(projected(w).scenarios[0].blockers.contains(.noSpace))
        w.houses[0].level = 3
        w.houses[0].food = 24
        #expect(projected(w).foodRequired == 25)
        #expect(projected(w).scenarios[0].blockers == [.insufficientFood])
        w.houses[0].food = 25
        let eligible = projected(w)
        #expect(eligible.scenarios[0].blockers.isEmpty)
        #expect(eligible.scenarios[0].chance == Balance.birthChance)
        w.houses[0].budget = 1000
        #expect(projected(w) == eligible)
        w.people[adults[1]].sex = .female
        #expect(projected(w).scenarios[0].blockers.contains(.noPartner))
        w.people[adults[0]].sex = .male
        w.people[adults[1]].sex = .male
        #expect(projected(w).scenarios[0].blockers.contains(.noAdultWoman))
        w.generalRiskLevel = 6
        w.houses[0].riskLevel = 6
        #expect(projected(w).foodRequired < 25)
        #expect(projected(w).riskEffect > 0)
    }

    @Test func temporaryQueenStrictnessIsAContingencyNotARoll() {
        var w = World(seed: 4)
        let home = w.houses[0].id
        let adults = w.people.indices.filter { w.people[$0].homeID == home }
        w.people[adults[0]].sex = .female
        w.people[adults[1]].isDead = true
        w.strictness = .extremelyStrict
        w.minute = 435
        w.jesterState = .init(day: w.day, cycle: 0, room: .diningHall,
                              animation: .juggling, attended: true, goodMood: true)
        let rng = w.rng
        let cases = projected(w).scenarios
        #expect(cases.map(\.strictness) == [.extremelyStrict, .veryStrict])
        #expect(cases[0].blockers.isEmpty)
        #expect(cases[0].chance == Balance.birthChance + Balance.queenEconomicBirthBonus)
        #expect(cases[1].blockers.contains(.noPartner))
        #expect(cases[1].chance == nil)
        #expect(w.rng == rng)
        w.strictness = .moreStrict
        w.people[adults[1]].isDead = false
        w.people[adults[1]].sex = .male
        w.houses[0].level = 3
        #expect(projected(w).scenarios.map(\.strictness) == [.moreStrict])
        w.strictness = .extremelyStrict
        w.people[adults[1]].isDead = true
        w.minute = 465
        #expect(projected(w).scenarios.map(\.strictness) == [.extremelyStrict])
    }

    @Test func childLimitAndSafetyUseTheRealQueenChecks() {
        var w = World(seed: 70)
        w.strictness = .extremelyStrict
        w.houses[0].level = 7; w.houses[0].food = 100
        w.people[2].isDead = true; w.people[3].isDead = true
        w.houses[1].food = 100
        for attendance in [10, 0] {
            var child = World.Person(id: w.nextID, name: "Child", sex: .female,
                                     kind: .child, homeID: w.houses[0].id, skills: [])
            child.schoolDaysAttended = attendance
            w.people.append(child); w.nextID += 1
        }
        #expect(projected(w).scenarios[0].blockers.contains(.queenChildSafety))
        w.people[2].isDead = false
        #expect(!projected(w).scenarios[0].blockers.contains(.queenChildSafety))
        w.strictness = .moreStrict
        #expect(projected(w).scenarios[0].blockers.contains(.queenChildLimit))
        w.minute = 435
        w.jesterState = .init(day: w.day, cycle: 0, room: .diningHall,
                              animation: .juggling, attended: true, goodMood: true)
        let cases = projected(w).scenarios
        #expect(cases.map(\.strictness) == [.moreStrict, .medium])
        #expect(cases[0].blockers.contains(.queenChildLimit))
        #expect(cases[1].blockers.isEmpty)
    }

    @Test func snapshotsAreReadOnlyAndPregnancyChecksAreDeterministic() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        for seed in UInt64(0)..<64 {
            for strictness in QueenStrictness.allCases {
                var w = World(seed: seed)
                w.strictness = strictness
                w.minute = 435
                w.jesterState = .init(day: w.day, cycle: 0, room: .diningHall,
                                      animation: .juggling, attended: true, goodMood: true)
                w.houses[0].level = 7
                w.houses[0].food = seed.isMultiple(of: 3) ? 0 : 100
                w.generalRiskLevel = Int(seed % 7)
                if seed.isMultiple(of: 2) {
                    for _ in 0..<2 {
                        w.people.append(.init(id: w.nextID, name: "Child", sex: .female,
                                              kind: .child, homeID: w.houses[0].id, skills: []))
                        w.nextID += 1
                    }
                }
                if seed.isMultiple(of: 5) { w.people[1].isDead = true }
                let first = GameEngine(world: w)
                let second = GameEngine(world: w)
                let before = try encoder.encode(first.world)
                _ = first.snapshot
                _ = first.snapshot
                #expect(try encoder.encode(first.world) == before)
                first.checkBirths()
                second.checkBirths()
                #expect(try encoder.encode(first.world) == encoder.encode(second.world))
                _ = first.snapshot
                _ = second.snapshot
                #expect(try encoder.encode(first.world) == encoder.encode(second.world))
            }
        }
    }
}
