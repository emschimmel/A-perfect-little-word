import Foundation
import Testing
@testable import GameCore

@Suite struct QueenInterventionTests {
    private func worldWithChildren() -> World {
        var w = World(seed: 70)
        w.houses[0].level = 5
        w.houses[0].food = 100
        for level in [3, 1, 2] {
            w.people.append(.init(id: w.nextID, name: "Child", sex: .female, kind: .child, homeID: w.houses[0].id, skills: [.init(skill: .farming, level: level)]))
            w.nextID += 1
        }
        return w
    }
    @Test func strictTransferSelectsLowestSkillAndCompletesAtMidnight() {
        var w = worldWithChildren()
        w.houses[1].level = 3
        let e = GameEngine(world: w)
        e.setQueenStrictness(.veryStrict)
        #expect(e.world.pendingChildMoves.count == 1)
        let child = e.world.pendingChildMoves[0].childID
        #expect(e.world.people.first { $0.id == child }?.skills[0].level == 1)
        #expect(e.world.people.first { $0.id == child }?.homeID == w.houses[0].id)
        e.advance(minutes: Balance.minutesPerDay - 1)
        #expect(e.world.people.first { $0.id == child }?.homeID == w.houses[0].id)
        e.advance(minutes: 1)
        #expect(e.world.people.first { $0.id == child }?.homeID == w.houses[1].id)
    }
    @Test func childWithoutTransferSpaceFocusesHighestSkill() {
        var w = worldWithChildren()
        w.houses[0].level = 7
        let kids = w.people.indices.filter { w.people[$0].kind == .child }
        w.people[kids[0]].skills = [.init(skill: .farming, level: 7)]
        w.people[kids[1]].skills = [.init(skill: .hunting, level: 8), .init(skill: .farming, level: 3)]
        w.people[kids[2]].skills = [.init(skill: .hunting, level: 8), .init(skill: .farming, level: 3)]
        let e = GameEngine(world: w)
        e.setQueenStrictness(.veryStrict)
        #expect(e.world.pendingChildMoves.isEmpty)
        #expect(e.world.acceleratedChildIDs == [w.people[kids[1]].id])
        e.advance(minutes: Balance.schoolEndMinute)
        #expect(e.world.people[kids[1]].skills.first { $0.skill == .hunting }?.level == 9)
    }
    @Test func veryStrictSchoolFocusOverridesFriendlyChoice() {
        var w = worldWithChildren()
        let child = w.people.indices.first { w.people[$0].kind == .child }!
        w.people[child].skills = [.init(skill: .farming, level: 9), .init(skill: .hunting, level: 2)]
        w.people[w.people.count - 1].skills = [.init(skill: .hunting, level: 8), .init(skill: .farming, level: 1)]
        w.people[w.people.count - 2].skills = [.init(skill: .hunting, level: 8), .init(skill: .farming, level: 1)]
        let friendly = GameEngine(world: w)
        friendly.assignJobs()
        #expect(friendly.world.people[child].job?.studySkill == .hunting)
        let strict = GameEngine(world: w)
        strict.setQueenStrictness(.veryStrict)
        #expect(strict.world.acceleratedChildIDs?.contains(w.people[child].id) == true)
        strict.assignJobs()
        #expect(strict.world.people[child].job?.studySkill == .farming)
    }
    @Test func extremeQueenRescueRequiresAboveAverageHouseholdValue() {
        var w = World(seed: 70)
        w.strictness = .extremelyStrict; w.generalRiskLevel = 6
        w.houses[0].food = 0; w.houses[1].food = 100
        for i in w.people.indices { w.people[i].skills = [.init(skill: .farming, level: 1)] }
        let e = GameEngine(world: w)
        #expect(!e.queenMayRescue(e.world.houses[0])) // Equal is not above average.
        e.world.people[0].skills = [.init(skill: .farming, level: 20)]
        #expect(e.queenMayRescue(e.world.houses[0]))
        e.world.people[0].skills = []
        #expect(!e.queenMayRescue(e.world.houses[0]))
        // D-139: ordinary wages remain wages, not discretionary rescue.
        e.world.people[0].job = .init(kind: .teacher, buildingID: w.buildings[0].id, skill: 1)
        e.world.people[0].workedToday = true
        e.payWagesAndQueenDinner()
        #expect(e.world.houses[0].food == Balance.foodWage)
    }

    @Test func otherStrictnessDoesNotApplyEconomicRescueFilter() {
        var w = World(seed: 70)
        w.strictness = .veryStrict; w.generalRiskLevel = 6; w.houses[0].food = 0
        w.people[0].skills = []; w.people[1].skills = []
        let e = GameEngine(world: w)
        #expect(e.queenMayRescue(e.world.houses[0]))
    }

    @Test func childPotentialUsesAttendanceAndRemainingSchoolTime() {
        var w = World(seed: 70)
        w.people[0].kind = .child; w.people[0].skills = [.init(skill: .farming, level: 4), .init(skill: .hunting, level: 3)]
        w.people[0].schoolDaysAttended = 7
        w.people[1].kind = .child; w.people[1].skills = [.init(skill: .farming, level: 4)]
        w.people[1].schoolDaysAttended = 4
        let e = GameEngine(world: w)
        #expect(e.childPotential(e.world.people[0]) > e.childPotential(e.world.people[1]))
        for strictness in [QueenStrictness.friendly, .lessEasy, .medium, .moreStrict, .strict] {
            e.world.strictness = strictness
            #expect(!e.queenProtectsFamilyTransfer(e.world.people[0]))
        }
        e.world.strictness = .veryStrict
        #expect(e.queenProtectsFamilyTransfer(e.world.people[0]))
        #expect(!e.queenProtectsFamilyTransfer(e.world.people[1]))
        e.world.strictness = .extremelyStrict
        #expect(e.queenProtectsFamilyTransfer(e.world.people[0]))
    }

    @Test func extremeQueenCurbsBirthWhenValuableChildWouldMoveIntoAdultlessHouse() {
        var w = World(seed: 70)
        w.strictness = .extremelyStrict; w.houses[0].level = 7; w.houses[0].food = 100
        w.people[2].isDead = true; w.people[3].isDead = true
        w.houses[1].food = 100
        for attendance in [10, 0] {
            var child = World.Person(id: w.nextID, name: "Child", sex: .female, kind: .child, homeID: w.houses[0].id, skills: [])
            child.schoolDaysAttended = attendance
            w.people.append(child); w.nextID += 1
        }
        let e = GameEngine(world: w)
        #expect(e.queenWouldEndangerInvestedChild(home: e.world.houses[0]))
        for _ in 0..<100 { e.checkBirths() }
        #expect(!e.world.events.contains { $0.kind == .birth })
        e.world.people[2].isDead = false
        #expect(!e.queenWouldEndangerInvestedChild(home: e.world.houses[0]))
        for _ in 0..<100 { e.checkBirths() }
        #expect(e.world.events.contains { $0.kind == .birth })
    }

    @Test func queenPrioritizesCraftingNeededFarmItemOverHigherSkill() {
        var w = World(seed: 77)
        w.firstMarketEligibleDay = nil
        // Model a pre-market legacy world to isolate work-choice scoring.
        w.buildings.removeAll { $0.type == .market }
        w.firstMarketBuilt = false
        w.houses[0].food = 100; w.houses[0].wood = 30
        w.queenWood = 10; w.queenIron = 5; w.queenStone = 5
        w.buildings.append(.init(id: w.nextID, name: "Farm", type: .farmPlants, position: GridPoint(x: 4, y: 1), level: 12))
        w.nextID += 1
        w.buildings.append(.init(id: w.nextID, name: "Workshop", type: .woodWorker, position: GridPoint(x: 5, y: 1)))
        w.nextID += 1
        w.people[0].skills = [.init(skill: .woodWorking, level: 12), .init(skill: .stoneGathering, level: 20)]
        let friendly = GameEngine(world: w)
        friendly.assignJobs()
        #expect(friendly.world.people[0].job?.kind == .stone)
        w.strictness = .lessEasy
        let strict = GameEngine(world: w)
        strict.assignJobs()
        #expect(strict.world.people[0].job?.kind == .craftWood)
        #expect(strict.world.people[0].job?.productFarmItem == .fence)
    }
    @Test func extremeWithoutSpaceChargesOnlyAvailableFunds() {
        var w = worldWithChildren()
        w.houses[0].budget = 25
        let e = GameEngine(world: w)
        let previousEarnings = e.world.queenEarned
        let availableBudget = e.world.houses[0].budget
        e.setQueenStrictness(.extremelyStrict)
        #expect(e.world.people.filter { $0.kind == .child && $0.isDead }.count == 1)
        #expect(e.world.houses[0].budget == 0)
        #expect(e.world.queenEarned - previousEarnings == availableBudget)
    }

    @Test func goodMoodCanTurnExtremeChildInterventionIntoAcceleration() throws {
        var world = worldWithChildren()
        world.strictness = .extremelyStrict
        world.minute = 435
        world.jesterState = .init(day: world.day, cycle: 0, room: .diningHall,
                                  animation: .juggling, attended: true, goodMood: true)
        let engine = GameEngine(world: world)
        let seed = try #require((0..<1000).first { value in
            var rng = SplitMix64(seed: UInt64(value))
            return rng.nextUnit() < 0.05
        })
        engine.world.rng = SplitMix64(seed: UInt64(seed))
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for game in [engine, restored] {
            game.evaluateChildInterventions()
            #expect(game.world.people.filter { $0.kind == .child && $0.isDead }.isEmpty)
            #expect(game.world.acceleratedChildIDs?.count == 1)
            #expect(game.world.strictness == .extremelyStrict)
        }
        #expect(engine.world.acceleratedChildIDs == restored.world.acceleratedChildIDs)
        #expect(engine.world.rng == restored.world.rng)
    }

    private func attendPerformance(_ engine: GameEngine) {
        for minute in 420...435 {
            engine.world.minute = minute
            engine.advanceQueenCourt()
            engine.advanceJester()
        }
    }

    private func mildSeed(then predicate: (inout SplitMix64) -> Bool = { _ in true }) throws -> UInt64 {
        try #require((0..<100_000).lazy.map(UInt64.init).first { seed in
            var rng = SplitMix64(seed: seed)
            return rng.nextUnit() < 0.05 && predicate(&rng)
        })
    }

    private func encodedPeople(_ world: World) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try encoder.encode(world.people)
    }

    @Test func attendedPerformanceAllowsBirthOtherwiseBlockedByQueen() throws {
        var world = World(seed: 70)
        world.strictness = .moreStrict
        world.houses[0].level = 7
        world.houses[0].food = 100
        world.houses[1].food = 0
        for _ in 0..<2 {
            world.people.append(.init(id: world.nextID, name: "Child", sex: .female,
                                      kind: .child, homeID: world.houses[0].id, skills: []))
            world.nextID += 1
        }
        let engine = GameEngine(world: world)
        attendPerformance(engine)
        #expect(engine.world.jesterState?.goodMood == true)
        engine.world.rng = SplitMix64(seed: try mildSeed { $0.nextUnit() < Balance.birthChance })
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        let absent = GameEngine(world: engine.world)
        absent.world.jesterState?.goodMood = false
        for game in [engine, restored, absent] { game.checkBirths() }
        #expect(engine.world.events.filter { $0.kind == .birth }.count == 1)
        #expect(absent.world.events.allSatisfy { $0.kind != .birth })
        #expect(try encodedPeople(engine.world) == encodedPeople(restored.world))
        #expect(engine.world.rng == restored.world.rng)
        #expect(engine.world.strictness == .moreStrict)
    }

    @Test func attendedPerformanceCanPermitProtectedFamilyTransfer() throws {
        var world = World(seed: 70)
        world.strictness = .veryStrict
        world.generalRiskLevel = 6
        world.houses[0].level = 5
        world.houses[1].level = 3
        for attendance in [20, 0] {
            var child = World.Person(id: world.nextID, name: "Child", sex: .female,
                                     kind: .child, homeID: world.houses[0].id, skills: [])
            child.schoolDaysAttended = attendance
            world.people.append(child)
            world.nextID += 1
        }
        let childID = world.people[4].id
        let engine = GameEngine(world: world)
        attendPerformance(engine)
        #expect(engine.queenProtectsFamilyTransfer(engine.world.people[4]))
        engine.world.rng = SplitMix64(seed: try mildSeed())
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        let absent = GameEngine(world: engine.world)
        absent.world.jesterState?.goodMood = false
        for game in [engine, restored, absent] { game.resolveFamilyMoves() }
        #expect(engine.world.people.first { $0.id == childID }?.homeID == world.houses[1].id)
        #expect(absent.world.people.first { $0.id == childID }?.homeID == world.houses[0].id)
        #expect(try encodedPeople(engine.world) == encodedPeople(restored.world))
        #expect(engine.world.rng == restored.world.rng)
        #expect(engine.world.strictness == .veryStrict)
    }

    @Test func attendedPerformanceCanRelaxFamilyTransferChildLimit() throws {
        var world = World(seed: 70)
        world.strictness = .moreStrict
        world.generalRiskLevel = 6
        world.houses[0].level = 3
        world.houses[1].level = 7
        let destinationAdult = try #require(world.people.indices.first { world.people[$0].homeID == world.houses[1].id })
        world.people[destinationAdult].isDead = true
        let movingID = world.nextID
        for homeID in [world.houses[0].id, world.houses[1].id, world.houses[1].id] {
            world.people.append(.init(id: world.nextID, name: "Child", sex: .female,
                                      kind: .child, homeID: homeID, skills: []))
            world.nextID += 1
        }
        let engine = GameEngine(world: world)
        attendPerformance(engine)
        engine.world.rng = SplitMix64(seed: try mildSeed())
        let absent = GameEngine(world: engine.world)
        absent.world.jesterState?.goodMood = false
        engine.resolveFamilyMoves()
        absent.resolveFamilyMoves()
        #expect(engine.world.people.first { $0.id == movingID }?.homeID == world.houses[1].id)
        #expect(absent.world.people.first { $0.id == movingID }?.homeID == world.houses[0].id)
    }

    @Test func attendedPerformanceCanPreventForcedBirth() throws {
        var world = World(seed: 70)
        world.strictness = .extremelyStrict
        world.houses[0].level = 3
        world.houses[0].food = 100
        world.houses[1].food = 0
        let father = try #require(world.people.indices.first {
            world.people[$0].homeID == world.houses[0].id && world.people[$0].sex == .male
        })
        world.people[father].isDead = true
        let engine = GameEngine(world: world)
        attendPerformance(engine)
        let seed = try mildSeed()
        engine.world.rng = SplitMix64(seed: seed)
        let absent = GameEngine(world: engine.world)
        absent.world.jesterState?.goodMood = false
        engine.checkBirths()
        absent.checkBirths()
        #expect(engine.world.events.allSatisfy { $0.kind != .birth })
        #expect(absent.world.events.contains { $0.kind == .birth })
        #expect(engine.world.strictness == .extremelyStrict)
    }

    @Test func noEligibleBirthOrFamilyMoveDoesNotRollForMood() throws {
        var world = World(seed: 70)
        world.strictness = .extremelyStrict
        world.houses[0].food = 0
        world.houses[1].food = 0
        let engine = GameEngine(world: world)
        attendPerformance(engine)
        engine.world.rng = SplitMix64(seed: try mildSeed())
        let before = engine.world.rng
        engine.checkBirths()
        engine.resolveFamilyMoves()
        #expect(engine.world.rng == before)
    }

    @Test func advancingThroughPerformanceAffectsOnlyTheCurrentDecision() throws {
        var world = worldWithChildren()
        world.houses[0].level = 7
        let engine = GameEngine(world: world)
        engine.world.minute = 419
        engine.advance(minutes: 16)
        #expect(engine.world.minute == 435)
        #expect(engine.world.jesterState?.goodMood == true)
        engine.world.rng = SplitMix64(seed: try mildSeed())
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for game in [engine, restored] {
            game.setQueenStrictness(.extremelyStrict)
            #expect(game.world.people.filter { $0.kind == .child && $0.isDead }.isEmpty)
            #expect(game.world.acceleratedChildIDs?.count == 1)
            #expect(game.world.strictness == .extremelyStrict)
        }
        #expect(engine.world.rng == restored.world.rng)

        engine.advance(minutes: 30)
        #expect(engine.world.minute == 465)
        #expect(engine.world.jesterState?.goodMood == false)
        engine.world.rng = SplitMix64(seed: try mildSeed())
        let before = engine.world.rng
        engine.evaluateChildInterventions()
        #expect(engine.world.people.filter { $0.kind == .child && $0.isDead }.count == 1)
        // The expired mood must not consume a decision roll.
        var expected = before
        _ = Int.random(in: 0..<1, using: &expected)
        #expect(engine.world.rng == expected)
    }
}
