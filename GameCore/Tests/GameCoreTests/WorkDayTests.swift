import Foundation
import Testing
@testable import GameCore

@Suite struct WorkDayTests {
    @Test func assignmentTravelAndDeliveries() {
        let engine = GameEngine(seed: 12)
        engine.advance(minutes: Balance.breakfastMinute)
        #expect(engine.snapshot.workers.filter { $0.workplaceID != nil }.count == 4)
        #expect(engine.snapshot.buildings.filter { $0.status == .active }.count == 4)
        engine.advance(minutes: Balance.departureMinute - Balance.breakfastMinute + 1)
        #expect(engine.snapshot.workers.contains { $0.position != nil && $0.destination != nil })
        engine.advance(minutes: Balance.dinnerMinute - engine.world.minute)
        let houses = engine.world.houses
        #expect(houses.reduce(0) { $0 + $1.wood } > 0)
        #expect(houses.reduce(0) { $0 + $1.iron } > 0)
        #expect(houses.reduce(0) { $0 + $1.stone } > 0)
        #expect(houses.reduce(0) { $0 + $1.food } == 60)
        #expect(engine.snapshot.resourceTotals.first { $0.resource == .wood }?.amount == houses.reduce(0) { $0 + $1.wood })
    }

    @Test func dayEndReplenishmentAndMidTravelRestore() throws {
        let first = GameEngine(seed: 19)
        first.advance(minutes: Balance.departureMinute + 2)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(first.world)))
        first.advance(minutes: 200)
        for _ in 0..<200 { restored.advance(minutes: 1) }
        let a = first.world, b = restored.world
        #expect(a.gatherables.map(\.id) == b.gatherables.map(\.id))
        #expect(a.houses.map(\.food) == b.houses.map(\.food))
        #expect(a.houses.map(\.wood) == b.houses.map(\.wood))
        #expect(a.rng == b.rng)
        first.advance(minutes: Balance.minutesPerDay - first.world.minute)
        #expect(first.world.gatherables.allSatisfy { $0.id < first.world.nextID })
        for kind in WorkRules.ObjectKind.allCases {
            #expect(first.world.gatherables.filter { $0.kind == kind }.count <= Balance.maximumObjectsPerKind)
        }
    }

    @Test func craftAndFarmUseInputsAndDelivery() {
        var world = World(seed: 5)
        world.buildings = []
        world.gatherables = []
        world.people[0].skills = [SkillLevel(skill: .woodWorking, level: 1)]
        world.people[1].skills = [SkillLevel(skill: .farming, level: 1)]
        world.people[2].isDead = true
        world.people[3].isDead = true
        world.houses[0].wood = 10
        world.buildings = [
            World.Building(id: world.nextID, name: "Mill", type: .woodWorker, position: GridPoint(x: 4, y: 1)),
            World.Building(id: world.nextID + 1, name: "Farm", type: .farmPlants, position: GridPoint(x: 5, y: 1))
        ]
        world.nextID += 2
        let engine = GameEngine(world: world)
        engine.advance(minutes: Balance.breakfastMinute)
        #expect(engine.world.houses[0].wood == 0)
        #expect(engine.world.people[0].job?.kind == .craftWood)
        #expect(engine.world.people[1].job?.kind == .farm)
        engine.advance(minutes: Balance.dinnerMinute - Balance.breakfastMinute)
        #expect(engine.world.houses[0].goods == 10)
        #expect(engine.world.houses[0].food == 20)
    }

    @Test func wagePriorityAndFullPortions() {
        var world = World(seed: 5)
        world.queenFood = 20
        world.people[0].job = World.Job(kind: .teacher, buildingID: nil, skill: 0)
        world.people[0].workedToday = true
        let engine = GameEngine(world: world)
        engine.payWagesAndQueenDinner()
        #expect(engine.world.houses[0].food == 45)
        #expect(engine.world.queenFood == 0)
        world.strictness = .veryStrict
        let strict = GameEngine(world: world)
        strict.payWagesAndQueenDinner()
        #expect(strict.world.houses[0].food == 30)
        #expect(strict.world.queenFood == 10)
    }
    @Test func hungryAdultsCanLearnFoodSkillAtSchool() {
        var world = World(seed: 88)
        world.firstMarketEligibleDay = nil
        world.houses[0].food = 100
        world.houses[1].food = 10
        world.people[0].skills = [SkillLevel(skill: .teaching, level: 1)]
        world.people[1].skills = [SkillLevel(skill: .woodGathering, level: 1)]
        world.people[2].skills = [SkillLevel(skill: .ironGathering, level: 1)]
        world.people[3].skills = [SkillLevel(skill: .stoneGathering, level: 1)]
        let engine = GameEngine(world: world)
        engine.advance(minutes: Balance.schoolEndMinute)
        #expect(engine.world.people[2].skills.contains { $0.skill == .farming && $0.level >= 1 })
        #expect(engine.world.people[3].skills.contains { $0.skill == .farming && $0.level >= 1 })
        #expect(engine.world.people[0].workedToday)
        engine.advance(minutes: Balance.dinnerMinute - engine.world.minute)
        #expect(engine.world.houses[0].food == 95)
    }

    @Test func adultLearningDoesNotEmitAdulthood() {
        var world = World(seed: 88)
        world.firstMarketEligibleDay = nil
        world.houses[0].food = 100
        world.houses[1].food = 10
        world.people[0].skills = [SkillLevel(skill: .teaching, level: 1)]
        world.people[1].skills = []
        world.people[2].skills = [SkillLevel(skill: .farming, level: 0)]
        world.people[2].schoolProgress = [.init(skill: .farming, progress: Balance.schoolProgressPerLevel * 9)]
        world.people[3].skills = []
        let engine = GameEngine(world: world)
        engine.advance(minutes: Balance.schoolEndMinute)
        #expect(engine.world.people[2].skills.contains { $0.skill == .farming && $0.level >= 10 })
        #expect(!engine.world.events.contains { $0.kind == .adulthood })
    }

    @Test func teacherAndPupilAttendAndWageIsPaid() {
        var world = World(seed: 77)
        world.people[1].kind = .child
        world.people[1].skills = [SkillLevel(skill: .woodGathering, level: 3)]
        let engine = GameEngine(world: world)
        engine.advance(minutes: Balance.workStartMinute + 5)
        #expect(engine.snapshot.school?.isInSession == true)
        #expect(engine.snapshot.workers.contains { $0.activity == .studying })
        engine.advance(minutes: Balance.schoolEndMinute - engine.world.minute)
        #expect(engine.world.people[1].skills.first?.level == 4)
        #expect(engine.world.people[0].workedToday)
        engine.advance(minutes: Balance.dinnerMinute - engine.world.minute)
        #expect(engine.world.houses[0].food == 30)
        #expect(engine.world.queenFood == 65)
    }

}
