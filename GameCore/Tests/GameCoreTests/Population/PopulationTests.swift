import Foundation
import Testing
@testable import GameCore

@Suite struct PopulationTests {
    @Test func eligibleBirthPreservesFoodAndProducesUniqueAgeZeroChild() throws {
        var first: GameEngine?
        for seed in UInt64(0)..<100 {
            var world = World(seed: seed)
        for i in world.houses.indices { world.houses[i].food = 30 } // fixture: independent of the D-429 start food
            world.houses[0].level = 3
            let engine = GameEngine(world: world)
            engine.checkBirths()
            // D-522: the daily check starts a pregnancy; birth follows on
            // its saved due day rather than during that same check.
            if let due = engine.world.people.first(where: {
                $0.homeID == world.houses[0].id && $0.pregnancyDueDay != nil
            })?.pregnancyDueDay {
                engine.world.day = due
                engine.checkBirths()
            }
            if engine.world.people.count > 4 { first = engine; break }
        }
        let engine = try #require(first)
        let baby = try #require(engine.world.people.last)
        #expect(baby.kind == .child)
        #expect(baby.homeID == engine.world.houses[0].id)
        #expect(engine.world.houses[0].food == 30)
        #expect(engine.world.houses[0].budget == 198)
        #expect(engine.snapshot.workers.first { $0.id == baby.id }?.age == 0)
        #expect(engine.world.events.last?.kind == .birth)
        let names = engine.world.people.map { $0.name.lowercased() } + engine.world.houses.map { $0.name.lowercased() } + engine.world.buildings.map { $0.name.lowercased() } + [engine.world.main.name.lowercased(), engine.world.villageName.lowercased(), engine.world.queenName.lowercased()]
        #expect(Set(names).count == names.count)
        let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world))
        #expect(restored.people.last?.id == baby.id)
    }

    @Test func noBirthWithoutSpaceFoodOrPartner() {
        for seed in UInt64(0)..<20 {
            var full = World(seed: seed)
            let a = GameEngine(world: full)
            a.checkBirths()
            #expect(a.world.people.count == 4)
            full.houses[0].level = 3
            full.houses[0].food = 24
            let b = GameEngine(world: full)
            b.checkBirths()
            #expect(b.world.people.count == 4)
            full.houses[0].food = 30
            full.people[0].sex = .female
            let c = GameEngine(world: full)
            c.checkBirths()
            #expect(c.world.people.count == 4)
        }
    }

    @Test func parentsCanHaveAnotherChildAfterFirstMovesOut() throws {
        var world = World(seed: 42)
        world.houses[0].level = 3
        world.houses[1].level = 3
        world.houses[0].food = 100
        let engine = GameEngine(world: world)
        let homeID = world.houses[0].id
        for _ in 0..<100 {
            if engine.world.people.contains(where: { $0.kind == .child && $0.homeID == homeID }) { break }
            engine.checkBirths()
        }
        let first = try #require(engine.world.people.firstIndex { $0.kind == .child && $0.homeID == homeID })
        let firstID = engine.world.people[first].id
        engine.world.people[first].kind = .adult
        engine.world.people[first].homeID = world.houses[1].id
        for _ in 0..<100 {
            if engine.world.people.contains(where: { $0.kind == .child && $0.homeID == homeID && $0.id != firstID }) { break }
            engine.checkBirths()
        }
        #expect(engine.world.people.contains { $0.kind == .child && $0.homeID == homeID && $0.id != firstID })
        #expect(engine.world.people.first { $0.id == firstID }?.homeID == world.houses[1].id)
    }

    @Test func houseCapacityMatchesD142() {
        #expect((1...10).map { Balance.houseCapacity(level: $0) } == [2,2,3,3,4,4,5,5,5,6])
    }
    @Test func orphanIsAdoptedAtMidnightBeforeDeadline() {
        var world = World(seed: 9)
        world.people[0].kind = .child
        world.people[1].isDead = true
        world.houses[1].level = 3
        world.people[0].adultAbsentSince = 0
        world.minute = Balance.minutesPerDay - 1
        let engine = GameEngine(world: world)
        engine.advance(minutes: 1)
        #expect(engine.world.people[0].homeID == world.houses[1].id)
        #expect(engine.world.houses[1].budget == 98)
        #expect(engine.world.queenEarned == 102)
        #expect(engine.world.events.contains { $0.kind == .adoption })
        #expect(!engine.world.people[0].isDead)
    }

    @Test func parentlessDeadlineAndUnrelatedAdult() {
        var world = World(seed: 4)
        world.people[0].kind = .child
        world.people[1].isDead = true
        world.people[0].adultAbsentSince = 0
        world.minute = Balance.minutesPerDay - 1
        let engine = GameEngine(world: world)
        engine.advance(minutes: 1)
        #expect(engine.world.people[0].isDead)
        #expect(engine.world.events.contains { $0.kind == .villagerDeath && $0.facts.contains { $0.text == "parentless" } })
        world.people[1].isDead = false
        let rescued = GameEngine(world: world)
        rescued.advance(minutes: 1)
        #expect(!rescued.world.people[0].isDead)
        #expect(rescued.world.people[0].adultAbsentSince == nil)
    }

    @Test func birthChecksAtMidnightAndStrictHouseholdLimits() {
        var observed = false
        for seed in UInt64(0)..<100 {
            var world = World(seed: seed)
            world.houses[0].level = 3
            world.minute = Balance.minutesPerDay - 1
            let engine = GameEngine(world: world)
            engine.advance(minutes: 1)
            if engine.world.people.count > 4 {
                observed = true
                #expect(engine.world.events.last?.kind == .birth)
                #expect(engine.world.events.last?.minuteOfDay == 0)
                break
            }
        }
        #expect(observed)
        for seed in UInt64(0)..<30 {
            var world = World(seed: seed)
            world.strictness = .moreStrict
            world.houses[0].level = 7
            world.houses[0].food = 100
            for _ in 0..<2 {
                world.people.append(World.Person(id: world.nextID, name: "Young", sex: .male,
                    kind: .child, homeID: world.houses[0].id, skills: []))
                world.nextID += 1
            }
            let engine = GameEngine(world: world)
            engine.checkBirths()
            #expect(engine.world.people.count == 6)
        }
    }

    @Test func transferredChildLogsBothDeadlinesOnce() {
        var w = World(seed: 9)
        w.people[0].kind = .child; w.people[0].queenTransferred = true
        w.people[1].isDead = true
        let e = GameEngine(world: w)
        e.updateChildSafety(resolveAdoption: false)
        e.updateChildSafety(resolveAdoption: false)
        let causes = e.world.events.filter { $0.kind == .childAtRisk }.flatMap { $0.facts.filter { $0.key == "cause" }.compactMap(\.text) }
        #expect(causes == ["parentless", "no adult"])
    }

    @Test func extremeForcedBirthRecordsDecisionAndBirthSeparately() throws {
        var result: GameEngine?
        for seed in UInt64(0)..<100 {
            var w = World(seed: seed)
            w.strictness = .extremelyStrict
            w.people[0].sex = .female
            w.people[1].isDead = true
            let e = GameEngine(world: w)
            e.checkBirths()
            if e.world.people.count > 4 { result = e; break }
        }
        let e = try #require(result)
        #expect(e.world.events.contains { $0.kind == .queenIntervention && $0.facts.contains { $0.key == "action" && $0.text == "forcedBirth" } })
        #expect(e.world.events.contains { $0.kind == .birth })
    }
    @Test func birthEligibilityHonorsCapacityFoodAndNoMoneyMinimum() {
        var births = 0
        for seed in UInt64(0)..<100 {
            var w = World(seed: seed)
            w.houses[0].level = 3
            w.houses[0].food = 2 * Balance.adultFoodPerDay + Balance.childFoodPerDay
            w.houses[0].budget = 0
            let eligible = GameEngine(world: w)
            eligible.checkBirths()
            if eligible.world.people.count > w.people.count {
                births += 1
                #expect(eligible.world.houses[0].food == w.houses[0].food)
                #expect(eligible.world.houses[0].budget == 0)
            }
            w.houses[0].food -= 1
            let insufficient = GameEngine(world: w)
            insufficient.checkBirths()
            #expect(insufficient.world.people.count == w.people.count)
            w.houses[0].food += 1
            w.houses[0].level = 2
            let full = GameEngine(world: w)
            full.checkBirths()
            #expect(full.world.people.count == w.people.count)
        }
        #expect(births > 0)
    }
}
