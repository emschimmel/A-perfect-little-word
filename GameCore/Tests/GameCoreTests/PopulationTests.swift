import Foundation
import Testing
@testable import GameCore

@Suite struct PopulationTests {
    @Test func eligibleBirthPreservesFoodAndProducesUniqueAgeZeroChild() throws {
        var first: GameEngine?
        for seed in UInt64(0)..<100 {
            var world = World(seed: seed)
            world.houses[0].level = 3
            let engine = GameEngine(world: world)
            engine.checkBirths()
            if engine.world.people.count > 4 { first = engine; break }
        }
        let engine = try #require(first)
        let baby = try #require(engine.world.people.last)
        #expect(baby.kind == .child)
        #expect(baby.homeID == engine.world.houses[0].id)
        #expect(engine.world.houses[0].food == 30)
        #expect(engine.world.houses[0].budget == 200)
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
        #expect(engine.world.houses[1].budget == 100)
        #expect(engine.world.queenEarned == 100)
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

}
