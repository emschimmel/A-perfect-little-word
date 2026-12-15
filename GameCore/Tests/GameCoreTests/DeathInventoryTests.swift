import Foundation
import Testing
@testable import GameCore

@Suite struct DeathInventoryTests {
    @Test func starvationTransfersPurchasesAndGatheredGoodsOnce() throws {
        var world = World(seed: 333)
        world.minute = Balance.breakfastMinute - 1
        world.houses[0].food = 0
        world.people[0].missedMeals = Balance.fatalMissedMeals - 1
        world.people[0].carriedResource = .food
        world.people[0].carriedAmount = 7
        world.people[0].carriedUpgradeWood = 2
        world.people[0].carriedUpgradeIron = 3
        world.people[0].carriedCraftStone = 4
        world.people[0].carriedBricks = 5
        world.people[0].carriedTools = [.pickaxe]
        world.people[0].carriedFarmItems = [.fence]
        let engine = GameEngine(world: world)
        engine.advance(minutes: 1)
        #expect(engine.world.people[0].isDead)
        #expect(engine.world.houses[0].food == 7)
        #expect(engine.world.houses[0].wood == 2)
        #expect(engine.world.houses[0].iron == 3)
        #expect(engine.world.houses[0].stone == 4)
        #expect(engine.world.houses[0].bricks == 5)
        #expect(engine.world.houses[0].tools == [.pickaxe])
        #expect(engine.world.houses[0].farmItems == [.fence])
        #expect(engine.world.people[0].carriedAmount == 0)
        let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world))
        let resumed = GameEngine(world: restored)
        resumed.handleDeathInventory(0)
        #expect(resumed.world.houses[0].food == 7)
        #expect(resumed.world.houses[0].tools == [.pickaxe])
    }

    @Test func missingHouseDoesNotSilentlyDiscardCarriedGoods() {
        var world = World(seed: 334)
        world.people[0].homeID = nil
        world.people[0].carriedResource = .wood
        world.people[0].carriedAmount = 8
        let engine = GameEngine(world: world)
        engine.handleDeathInventory(0)
        #expect(engine.world.people[0].carriedAmount == 8)
        #expect(engine.world.simulationError != nil)
    }

    @Test func farmItemsAreDeliveredOnArrivalHomeOnce() {
        var world = World(seed: 335)
        world.minute = 700
        let home = world.houses[0].position
        let previous = GridPoint(x: home.x, y: home.y + 1)
        world.people[0].position = previous
        world.people[0].job = .init(kind: .errand, buildingID: nil, skill: 0, finished: true)
        world.people[0].journey = .init(purpose: .home, points: [previous, home])
        world.people[0].carriedFarmItems = [.fence, .grindingStone]
        let engine = GameEngine(world: world)
        for _ in 0..<(Int(Balance.walkingMinutesPerHouseWidth) + 3) { engine.world.minute += 1; engine.advanceWorkMinute() }
        #expect(engine.world.houses[0].farmItems == [.fence, .grindingStone])
        #expect(engine.world.people[0].carriedFarmItems == nil)
    }
}
