import Foundation
import Testing
@testable import GameCore

@Suite struct FarmItemsTests {
    @Test(arguments: [World.FarmItem.fence, .grindingStone])
    func craftedItemsReachQueenAtMarket(item: World.FarmItem) throws {
        var w = World(seed: 55)
        w.firstMarketEligibleDay = nil
        w.buildings = [
            .init(id: w.nextID, name: "Farm", type: .farmPlants, position: GridPoint(x: 4, y: 1), level: item == .fence ? 12 : 14),
            .init(id: w.nextID + 1, name: "Shop", type: item == .fence ? .woodWorker : .stoneMasonry, position: GridPoint(x: 5, y: 1))
        ]
        w.nextID += 3
        w.houses[0].food = 100; w.houses[0].wood = 10; w.houses[0].stone = 10
        w.people[0].skills = [.init(skill: item == .fence ? .woodWorking : .stoneWorking, level: item.minimumSkill)]
        for i in 1..<w.people.count { w.people[i].isDead = true }
        let e = GameEngine(world: w)
        e.advance(minutes: Balance.dinnerMinute)
        #expect((e.world.houses[0].farmItems ?? []).contains(item))
        let count = e.world.houses[0].farmItems?.count ?? 0
        e.world.houses[0].food = 10
        let market = World.Building(id: e.world.nextID, name: "Market", type: .market, position: GridPoint(x: 6, y: 1))
        e.world.nextID += 1
        e.world.buildings.append(market)
        e.world.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1)
        e.world.people[0].position = market.position
        e.world.people[0].journey = nil
        e.prepareMarketDay()
        let offer = try #require(e.world.marketDay?.offers.first)
        #expect(offer.farmItem == item && offer.price == item.price && offer.remaining == count)
        let encoded = try JSONEncoder().encode(e.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: encoded))
        restored.world.minute = try #require(restored.world.marketDay?.closeMinute) - Balance.queenShoppingBeforeClose
        restored.world.queenMarketTrip = .init(day: restored.world.day, phase: .waiting, marketID: market.id, position: market.position)
        restored.advanceMarketMinute()
        restored.finishQueenMarketMinute()
        for _ in 0..<100 where restored.world.queenMarketTrip?.phase != .done {
            restored.world.minute += 1
            restored.advanceCastleBridge()
            restored.advanceQueenMarketTravel()
        }
        #expect((item == .fence ? restored.world.queenFences : restored.world.queenGrindingStones) > 0)
        restored.settleSeller(0)
        let returned = (restored.world.houses[0].farmItems ?? []).count
        let bought = item == .fence ? restored.world.queenFences : restored.world.queenGrindingStones
        #expect(returned + bought == count)
    }
}
