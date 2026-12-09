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
}
