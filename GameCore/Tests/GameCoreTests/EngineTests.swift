import Foundation
import Testing
@testable import GameCore

@Suite struct EngineTests {
    private func data(_ snapshot: WorldSnapshot) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(snapshot)
    }

    @Test func starterVillage() {
        let world = World(seed: 42)
        let snapshot = world.snapshot()
        #expect(snapshot.schemaVersion == 24)
        #expect(snapshot.day == 1 && snapshot.dayProgress == 0)
        #expect(snapshot.workers.count == 4 && snapshot.houses.count == 2)
        #expect(snapshot.workers.filter { $0.sex == .male }.count == 2)
        for house in snapshot.houses {
            let residents = snapshot.workers.filter { $0.homeID == house.id }
            #expect(residents.count == 2 && Set(residents.map(\.sex)) == Set([.male, .female]))
            #expect(house.inventory.first?.amount == residents.count * Balance.adultFoodPerDay * Balance.startFoodDaysPerHouse) // D-429
            #expect(house.householdBudget == 200)
        }
        #expect(Set(snapshot.buildings.map(\.type)) == Set([.school, .woodGathererOffice, .ironGathererOffice, .stoneGathererOffice, .huntingOffice, .chickenCoop, .market]))
        #expect(snapshot.queen.food == 100)
        let allNames = [world.villageName, snapshot.queen.name, world.main.name]
            + snapshot.workers.map(\.name) + snapshot.houses.map(\.name) + snapshot.buildings.compactMap(\.name)
        #expect(Set(allNames.map { $0.lowercased() }).count == allNames.count)
        #expect(allNames.allSatisfy { $0.count <= Balance.nameMaximumLength && !$0.contains(where: \.isNumber) })
        #expect(Set(snapshot.workers.flatMap(\.skills).filter { $0.skill != .buildingEfficiency }.map(\.skill)) == Set([.woodGathering, .ironGathering, .stoneGathering, .hunting]))
    }

    @Test func mealBoundariesAndGameOver() {
        var isolated = World(seed: 12)
        for i in isolated.houses.indices { isolated.houses[i].food = 30 } // fixture: independent of the D-429 start food
        isolated.gatherables = []
        isolated.buildings = []
        let engine = GameEngine(world: isolated)
        engine.advance(minutes: Balance.breakfastMinute - 1)
        #expect(engine.snapshot.queen.food == 100)
        engine.advance(minutes: 1)
        #expect(engine.snapshot.houses.allSatisfy { $0.inventory[0].amount == 20 })
        #expect(engine.snapshot.queen.food == 100)
        engine.advance(minutes: Balance.queenBreakfastMinute - Balance.breakfastMinute)
        #expect(engine.snapshot.queen.food == 90)
        engine.advance(minutes: Balance.dinnerMinute - Balance.queenBreakfastMinute)
        #expect(engine.snapshot.houses.allSatisfy { $0.inventory[0].amount == 10 })
        engine.advance(minutes: Balance.minutesPerDay * 30)
        #expect(engine.snapshot.isGameOver)
        #expect(engine.snapshot.day == 4)
        #expect(engine.world.minute == Balance.breakfastMinute)
        #expect(engine.snapshot.workers.allSatisfy { $0.isDead })
        #expect(engine.snapshot.newEvents.last?.kind == .gameOver)
        let stopped = engine.world.minute
        engine.advance(minutes: Balance.minutesPerDay)
        #expect(engine.world.minute == stopped)
    }

    @Test func childPortionsShortagePriorityAndQueenPartialMeal() {
        var world = World(seed: 21)
        for i in world.houses.indices { world.houses[i].food = 30 } // fixture: independent of the D-429 start food
        world.people[0].kind = .child
        world.people[0].missedMeals = 2
        world.houses[0].food = 2
        world.queenFood = 3
        let engine = GameEngine(world: world)
        engine.advance(minutes: Balance.breakfastMinute)
        #expect(engine.world.people[0].missedMeals == 0)
        #expect(engine.world.people[1].missedMeals == 1)
        #expect(engine.world.houses[0].food == 0)
        #expect(engine.world.queenFood == 3)
        engine.advance(minutes: Balance.queenBreakfastMinute - Balance.breakfastMinute)
        #expect(engine.world.queenFood == 0)
        #expect(engine.world.events.contains { $0.kind == .starvationRecovery })
        var childWorld = World(seed: 22)
        for i in childWorld.houses.indices { childWorld.houses[i].food = 30 } // fixture
        childWorld.buildings = []
        childWorld.gatherables = []
        childWorld.people[0].kind = .child
        let dinnerEngine = GameEngine(world: childWorld)
        dinnerEngine.advance(minutes: Balance.dinnerMinute)
        #expect(dinnerEngine.world.houses[0].food == 15)
    }

    @Test func queenBreakfastTimingSurvivesSaveAndReload() throws {
        let engine = GameEngine(seed: 123)
        engine.advance(minutes: Balance.queenBreakfastMinute - 1)
        #expect(engine.world.queenFood == Balance.startFoodMainBuilding)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        engine.advance(minutes: 1)
        restored.advance(minutes: 1)
        #expect(engine.world.queenFood == Balance.startFoodMainBuilding - Balance.queenFoodPerDay / Balance.mealsPerDay)
        #expect(restored.world.queenFood == engine.world.queenFood)
        let afterMeal = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        afterMeal.advance(minutes: 1)
        #expect(afterMeal.world.queenFood == engine.world.queenFood)
    }

    @Test func saveRestoreAndChunkingAreDeterministic() throws {
        let original = GameEngine(seed: 555)
        original.advance(minutes: Balance.breakfastMinute + 12)
        let encoded = try JSONEncoder().encode(original.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: encoded))
        original.advance(minutes: 1500)
        restored.advance(minutes: 1500)
        #expect(try data(original.snapshot) == data(restored.snapshot))
        #expect(original.world.rng == restored.world.rng)
        let one = GameEngine(seed: 19)
        let many = GameEngine(seed: 19)
        one.advance(minutes: 1000)
        for _ in 0..<10 { many.advance(minutes: 100) }
        let eventEncoder = JSONEncoder()
        eventEncoder.outputFormatting = [.sortedKeys]
        #expect(try eventEncoder.encode(one.world.events) == eventEncoder.encode(many.world.events))
        // newEvents belongs to the most recent advance call, not the whole run.
        one.world.newEvents = []; many.world.newEvents = []
        #expect(try data(one.snapshot) == data(many.snapshot))
    }

    @Test func dailyFoodDiagnosis() {
        let engine = GameEngine(seed: 1)
        for day in 1...30 {
            guard !engine.world.gameOver else { break }
            let start = engine.world.houses.map(\.food)
            let main = engine.world.queenFood
            func meal(_ minute: Int) -> String {
                let before = engine.world.people.map { ($0.id, $0.missedMeals, $0.isDead) }
                engine.advance(minutes: minute - engine.world.minute)
                return engine.world.people.enumerated().map { index, person in
                    let old = before[index]
                    let result = old.2 ? "already-dead" : (person.missedMeals == 0 ? "ate" : (person.isDead ? "died-starvation" : "missed"))
                    return "\(person.name):\(result)"
                }.joined(separator: ",")
            }
            let breakfast = meal(Balance.breakfastMinute)
            engine.advance(minutes: Balance.dinnerMinute - engine.world.minute - 1)
            let production = engine.world.people.map { person in
                "\(person.name):\(person.collectedKind?.rawValue ?? "none")=\(person.collectedToday) food=\(person.collectedKind.map { $0.resource == .food ? $0.fullDayYield * person.collectedToday / Balance.objectsPerWorkday : 0 } ?? 0)"
            }.joined(separator: ",")
            let beforeDinner = engine.world.houses.map(\.food)
            let dinner = meal(Balance.dinnerMinute)
            print("FOOD day=\(day) start=\(start) main=\(main) breakfast=[\(breakfast)] collected=[\(production)] beforeDinner=\(beforeDinner) dinner=[\(dinner)] end=\(engine.world.houses.map(\.food)) mainEnd=\(engine.world.queenFood)")
            engine.advance(minutes: Balance.minutesPerDay - engine.world.minute)
        }
    }

    @Test func hundredDaySoak() {
        var seedsWithBirths = 0
        for seed in [UInt64(1), 12, 42, 1337] {
        let engine = GameEngine(seed: seed)
        for _ in 0..<100 {
            engine.advance(minutes: Balance.minutesPerDay)
            let snapshot = engine.snapshot
            #expect(engine.world.failure == nil)
            #expect(snapshot.resourceTotals.allSatisfy { $0.amount >= 0 })
            #expect(snapshot.houses.allSatisfy { $0.householdBudget >= 0 && $0.inventory.allSatisfy { $0.amount >= 0 } && $0.residentIDs.count <= $0.capacity })
            let positions = [engine.world.main.position] + engine.world.houses.map(\.position) + engine.world.buildings.map(\.position)
            #expect(Set(positions).count == positions.count)
            #expect(engine.world.houses.allSatisfy { house in
                house.bricks >= 0 && engine.world.roads.contains { abs($0.x - house.position.x) + abs($0.y - house.position.y) == 1 }
            })
            #expect(engine.world.queenWood >= 0 && engine.world.queenIron >= 0 && engine.world.queenStone >= 0 && engine.world.queenBricks >= 0)
            #expect(engine.world.coops.allSatisfy { $0.animals.filter { $0.kind == .rooster }.count <= 1 })
            #expect(engine.world.people.allSatisfy { $0.carriedAmount >= 0 && $0.skills.allSatisfy { (0...Balance.maximumWorkSkill).contains($0.level) } })
            if snapshot.isGameOver || engine.world.failure != nil { break }
        }
        let deaths = engine.world.events.filter { $0.kind == .villagerDeath }.map { event in
            "day\(event.day):" + event.facts.compactMap { $0.text }.joined(separator: "/")
        }
        // D-430: starvation of a house without a food source is accepted; invariants above stay asserted.
        if engine.world.events.contains(where: { $0.kind == .birth }) { seedsWithBirths += 1 }
        print("LONG-SOAK seed=\(seed) day=\(engine.world.day) alive=\(engine.world.people.filter { !$0.isDead }.count) population=\(engine.world.people.count) houses=\(engine.world.houses.count) buildings=\(engine.world.buildings.count + engine.world.houses.count + 1) births=\(engine.world.events.filter { $0.kind == .birth }.count) coopAnimals=\(engine.world.coops.map { $0.animals.count }) houseLevels=\(engine.world.houses.map(\.level)) bricks=\(engine.world.houses.map(\.bricks)) stoneSkills=\(engine.world.people.map { engine.skill($0, .stoneWorking) }) dead=\(deaths) food=\(engine.world.houses.map(\.food)) queen=\(engine.world.queenFood) error=\(engine.world.failure ?? "none")")
        }
        #expect(seedsWithBirths >= 2, "D-430: births should occur in at least two seeds by day 100")
    }

    @Test func thirtyDaySoakWithoutFoodFixture() throws {
        for seed in [UInt64(1), 12, 42, 1337] {
            let first = GameEngine(seed: seed)
            let second = GameEngine(seed: seed)
            for _ in 0..<30 {
                first.advance(minutes: Balance.minutesPerDay)
                second.advance(minutes: Balance.minutesPerDay)
                #expect(first.snapshot.resourceTotals.allSatisfy { $0.amount >= 0 })
                #expect(first.snapshot.houses.allSatisfy { $0.householdBudget >= 0 && $0.inventory.allSatisfy { $0.amount >= 0 } })
            }
            #expect(try data(first.snapshot) == data(second.snapshot))
            let deaths = first.world.events.filter { $0.kind == .villagerDeath }.map { event in
                "day\(event.day):" + event.facts.compactMap { $0.text }.joined(separator: "/")
            }
            print("SOAK deaths=\(deaths) marketBuilt=\(first.world.firstMarketBuilt) queenSpent=\(first.world.queenSpent)")
            print("SOAK seed=\(seed) day=\(first.snapshot.day) minute=\(first.world.minute) alive=\(first.snapshot.workers.filter { !$0.isDead }.count) food=\(first.snapshot.houses.map { $0.inventory[0].amount }) queen=\(first.snapshot.queen.food) gameover=\(first.snapshot.isGameOver)")
        }
    }

}
