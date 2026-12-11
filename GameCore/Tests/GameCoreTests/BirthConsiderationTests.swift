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

    /// The pre-extraction implementation, kept as a behavioral/RNG regression oracle.
    func originalBirthCheck(_ engine: GameEngine) {
        let motherIDs = engine.world.people.filter { !$0.isDead && $0.kind == .adult && $0.sex == .female }
            .sorted { a, b in
                let slotsA = engine.freeSlots(homeID: a.homeID), slotsB = engine.freeSlots(homeID: b.homeID)
                return slotsA != slotsB ? slotsA > slotsB : a.id < b.id
            }.map(\.id)
        for motherID in motherIDs {
            guard let mother = engine.world.people.first(where: { $0.id == motherID }),
                  let home = engine.world.houses.first(where: { $0.id == mother.homeID }) else { continue }
            let residents = engine.world.people.filter { !$0.isDead && $0.homeID == home.id }
            let adults = residents.filter { $0.kind == .adult }
            let children = residents.filter { $0.kind == .child }.count
            let partner = adults.contains { $0.sex == .male }
            guard residents.count < Balance.houseCapacity(level: home.level),
                  partner || (engine.world.strictness == .extremelyStrict && adults.count == 1) else { continue }
            let required = residents.reduce(Balance.childFoodPerDay) {
                $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay)
            }
            let risk = engine.world.riskEffect(for: home)
            let needed = risk >= Balance.riskEffectReference ? 0 : Int(ceil(Double(required) * max(0, 1 - risk * Balance.riskFoodTolerancePerLevel)))
            guard home.food >= needed else { continue }
            let needsDecision = engine.world.strictness == .extremelyStrict ||
                (children >= Balance.strictChildLimit &&
                 [QueenStrictness.moreStrict, .strict, .veryStrict].contains(engine.world.strictness))
            let decision = needsDecision ? engine.queenDecisionStrictness() : engine.world.strictness
            let forced = decision == .extremelyStrict
            guard partner || (forced && adults.count == 1),
                  forced || ![QueenStrictness.moreStrict, .strict, .veryStrict].contains(decision) || children < Balance.strictChildLimit,
                  !engine.queenWouldEndangerInvestedChild(home: home, strictness: decision) else { continue }
            let chance = min(1, Balance.birthChance + risk * Balance.riskBirthChancePerLevel + (forced ? Balance.queenEconomicBirthBonus : 0))
            guard engine.world.rng.nextUnit() < chance else { continue }
            let sex: Sex = Bool.random(using: &engine.world.rng) ? .female : .male
            guard let name = engine.generatePersonName(sex: sex) else {
                engine.world.simulationError = "No unique generated name available"
                return
            }
            if forced && (!partner || children >= Balance.strictChildLimit) {
                engine.emit(.queenIntervention, severity: .high, person: mother, details: [EventFact(key: "action", text: "forcedBirth", number: nil, entityID: home.id)])
            }
            let newborn = World.Person(id: engine.world.nextID, name: name, sex: sex, kind: .child,
                homeID: home.id, skills: [], earnedYesterday: 0)
            engine.world.nextID += 1
            engine.world.people.append(newborn)
            engine.emit(.birth, severity: .normal, person: newborn, details: [EventFact(key: "mother", text: mother.name, number: nil, entityID: mother.id), EventFact(key: "house", text: home.name, number: nil, entityID: home.id)])
        }
    }

    @Test func repeatedSnapshotsAndExtractedCheckPreserveWorldAndRNG() throws {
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
                let current = GameEngine(world: w)
                let original = GameEngine(world: w)
                let before = try encoder.encode(current.world)
                _ = current.snapshot
                _ = current.snapshot
                #expect(try encoder.encode(current.world) == before)
                for _ in 0..<4 {
                    current.checkBirths()
                    originalBirthCheck(original)
                    #expect(try encoder.encode(current.world) == encoder.encode(original.world))
                    _ = current.snapshot
                }
            }
        }
    }
}
