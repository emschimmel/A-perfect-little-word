import Testing
@testable import GameCore

@Suite struct ConstructionTests {
    @Test func householdPaysAndBuilderCompletesUpgrade() {
        var w = World(seed: 8)
        w.firstMarketEligibleDay = nil
        w.houses[0].wood = 20; w.houses[0].iron = 10; w.houses[0].bricks = 10
        let e = GameEngine(world: w)
        let project = e.prepareConstruction(for: e.world.people[0])!
        #expect(project.payerHouseID == w.houses[0].id)
        #expect(e.world.houses[0].budget == 180)
        #expect(e.world.houses[0].wood == 0 && e.world.houses[0].iron == 0 && e.world.houses[0].bricks == 0)
        e.world.people[0].job = .init(kind: .builder, buildingID: project.building.id, skill: 5)
        e.world.people[0].workedToday = true
        e.finishConstructionDay()
        #expect(e.world.houses[0].level == 1)
        e.finishConstructionDay()
        #expect(e.world.houses[0].level == 2)
        #expect(e.world.constructionProject == nil)
    }

    @Test func queenBuildsHouseAtRoadFrontage() {
        var w = World(seed: 12)
        w.queenWood = 10; w.queenIron = 5; w.queenStone = 5
        let e = GameEngine(world: w)
        let p = e.prepareConstruction(for: e.world.people[0])!
        #expect(p.isNew && p.building.type == .house)
        #expect(e.world.queenSpent == 10)
        let pos = p.building.position
        #expect(e.world.roads.contains { abs($0.x - pos.x) + abs($0.y - pos.y) == 1 })
        e.world.people[0].job = .init(kind: .builder, buildingID: p.building.id, skill: 5)
        e.world.people[0].workedToday = true
        e.finishConstructionDay()
        #expect(e.world.houses.contains { $0.id == p.building.id })
    }

    @Test func projectIsWorkedAndCompletedByEngine() {
        var w = World(seed: 8)
        w.firstMarketEligibleDay = nil
        w.queenWood = 10; w.queenIron = 5; w.queenStone = 5
        let e = GameEngine(world: w)
        e.advance(minutes: Balance.breakfastMinute)
        #expect(e.world.people.contains { $0.job?.kind == .builder })
        #expect(e.world.constructionProject != nil)
        e.advance(minutes: Balance.minutesPerDay - e.world.minute)
        #expect(e.world.houses.count == 3)
        #expect(e.world.constructionProject == nil)
    }
    @Test func householdBuysUpgradeBricks() {
        var w = World(seed: 9)
        w.houses[0].level = 3; w.houses[0].bricks = 2
        w.houses[1].food = 40; w.houses[1].budget = 700
        w.people[2].skills = []
        let market = World.Building(id: w.nextID, name: "Market", type: .market, position: GridPoint(x: 4, y: 1))
        w.buildings.append(market); w.nextID += 1
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1)
        w.people[0].position = market.position
        let e = GameEngine(world: w)
        e.prepareMarketDay()
        e.world.people[2].position = market.position
        e.buyFood(2)
        #expect(e.world.people[2].carriedBricks == 2)
        #expect(e.world.houses[1].budget == 100)
        #expect(e.world.marketDay?.offers.first?.remaining == 0)
    }
    @Test func farmUpgradeRequiresFixedFence() {
        var w = World(seed: 9)
        w.houses[0].level = 3
        w.buildings = [
            .init(id: w.nextID, name: "Mill", type: .stoneMasonry, position: GridPoint(x: 4, y: 1), level: 20),
            .init(id: w.nextID + 1, name: "Forge", type: .forge, position: GridPoint(x: 5, y: 1), level: 20),
            .init(id: w.nextID + 2, name: "Wood", type: .woodWorker, position: GridPoint(x: 6, y: 1), level: 20),
            .init(id: w.nextID + 3, name: "Farm", type: .farmPlants, position: GridPoint(x: 7, y: 1), level: 12),
            .init(id: w.nextID + 4, name: "Barn", type: .farmAnimals, position: GridPoint(x: 8, y: 1), level: 20)
        ]
        w.nextID += 5
        w.queenWood = 200; w.queenIron = 100; w.queenBricks = 100
        let e = GameEngine(world: w)
        #expect(e.prepareConstruction(for: e.world.people[0]) == nil)
        e.world.queenFences = 1
        let project = e.prepareConstruction(for: e.world.people[0])
        #expect(project?.targetLevel == 13)
        #expect(e.world.queenFences == 0)
    }
    @Test func newWorkplaceOpensAfterCompletion() {
        var w = World(seed: 8)
        w.houses[0].level = 3
        w.queenWood = 10; w.queenIron = 5; w.queenStone = 5
        let e = GameEngine(world: w)
        let p = e.prepareConstruction(for: e.world.people[0])!
        #expect(p.isNew && p.building.type != .house)
        #expect(!e.world.buildings.contains { $0.id == p.building.id })
        e.world.people[0].job = .init(kind: .builder, buildingID: p.building.id, skill: 5)
        e.world.people[0].workedToday = true
        e.finishConstructionDay()
        #expect(e.world.buildings.contains { $0.id == p.building.id })
    }
    @Test func idleProgressIsLostAndRequiresRepayment() {
        var w = World(seed: 12)
        w.queenWood = 20; w.queenIron = 10; w.queenStone = 10
        let e = GameEngine(world: w)
        _ = e.prepareConstruction(for: e.world.people[0])!
        e.world.constructionProject?.workUnits = 50
        e.finishConstructionDay(); e.finishConstructionDay()
        #expect(e.world.constructionProject?.needsRestartPayment == true)
        #expect(e.world.constructionProject?.workUnits == 0)
        _ = e.prepareConstruction(for: e.world.people[0])
        #expect(e.world.queenSpent == 20)
        #expect(e.world.constructionProject?.needsRestartPayment == false)
    }
}
