import Testing
@testable import GameCore

@Suite struct QueenWorkChoiceInvestigationTests {
    private func fixture() -> World {
        var world = World(seed: 77)
        world.firstMarketEligibleDay = nil
        world.houses[0].food = 100
        world.houses[0].wood = 30
        world.queenWood = 10
        world.queenIron = 5
        world.queenStone = 5
        world.buildings.append(.init(id: world.nextID, name: "Farm", type: .farmPlants, position: GridPoint(x: 4, y: 1), level: 12))
        world.nextID += 1
        world.buildings.append(.init(id: world.nextID, name: "Workshop", type: .woodWorker, position: GridPoint(x: 5, y: 1)))
        world.nextID += 1
        world.people[0].skills = [.init(skill: .woodWorking, level: 12), .init(skill: .stoneGathering, level: 20)]
        // D-595: seed 77's market (4,12) is beyond 30 walking minutes of every
        // house; D-387 then cancels adult learning. Keep a reachable market.
        if let m = world.buildings.firstIndex(where: { $0.type == .market }) { world.buildings[m].position = GridPoint(x: 4, y: 5) }
        return world
    }

    @Test func starterMarketCreatesAdultLearningAndTeacher() {
        var world = fixture()
        for h in world.houses.indices {
            world.houses[h].level = Balance.maximumHouseLevel
            let members = world.people.filter { !$0.isDead && $0.homeID == world.houses[h].id }.count
            world.houses[h].budget = members * Balance.restaurantMealPricePerPerson - 1
        }
        let engine = GameEngine(world: world)
        engine.assignJobs()
        #expect(world.buildings.filter { $0.type == .market }.count == 1)
        #expect(world.people.allSatisfy { $0.kind == .adult })
        #expect(engine.world.people[0].job?.kind == .teacher)
        // D-791: no single-learner limit; both adults of the household
        // without food skills may study farming.
        #expect(engine.world.people[0].job?.pupils == [world.people[2].id, world.people[3].id])
        for i in [2, 3] {
            #expect(engine.world.people[i].job?.kind == .student)
            #expect(engine.world.people[i].job?.studySkill == .farming)
        }
    }

    @Test func foodSkillInSecondHouseRemovesAdultLearningTrigger() {
        var world = fixture()
        world.people[2].skills.append(.init(skill: .farming, level: 1))
        // D-795: Cooking is a separate study option when a household can
        // afford a restaurant meal; isolate the food-skill trigger.
        for h in world.houses.indices {
            let members = world.people.filter { !$0.isDead && $0.homeID == world.houses[h].id }.count
            world.houses[h].budget = members * Balance.restaurantMealPricePerPerson - 1
        }
        let engine = GameEngine(world: world)
        engine.assignJobs()
        #expect(world.buildings.contains { $0.type == .market })
        #expect(!engine.world.people.contains { $0.job?.kind == .student })
        #expect(!engine.world.people.contains { $0.job?.kind == .teacher })
    }

    @Test func removingStarterMarketIsolatesOriginalChoice() {
        var world = fixture()
        world.buildings.removeAll { $0.type == .market }
        world.firstMarketBuilt = false
        for h in world.houses.indices {
            let members = world.people.filter { !$0.isDead && $0.homeID == world.houses[h].id }.count
            world.houses[h].budget = members * Balance.restaurantMealPricePerPerson - 1
        }
        let friendly = GameEngine(world: world)
        friendly.assignJobs()
        world.strictness = .lessEasy
        let strict = GameEngine(world: world)
        strict.assignJobs()
        #expect(friendly.world.people[0].job?.kind == .stone)
        #expect(strict.world.people[0].job?.kind == .craftWood)
        #expect(strict.world.people[0].job?.productFarmItem == .fence)
    }
}
