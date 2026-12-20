import Foundation
import Testing
@testable import GameCore

private extension JSONEncoder {
    static var visitorSorted: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }
}

@Suite struct VisitorCommerceTests {
    private func failure(_ result: Result<Void, VisitorCommerceError>) -> VisitorCommerceError? {
        if case .failure(let error) = result { return error }
        return nil
    }

    private func marketWorld() throws -> World {
        var world = World(seed: 42)
        world.minute = 600
        let market = try #require(world.buildings.first { $0.type == .market })
        let home = try #require(world.people[0].homeID)
        world.people[0].position = market.position
        world.people[0].job = .init(kind: .market, buildingID: market.id, skill: 10)
        world.marketDays = [.init(buildingID: market.id, closeMinute: 900, offers: [
            .init(sellerID: world.people[0].id, houseID: home, resource: .wood,
                  remaining: 2, price: 11, stall: 0)
        ], queenArrival: nil, queenReturn: nil)]
        return world
    }

    @Test func purchaseAndGiftPersistSeparatelyAndSettleOnArrival() throws {
        let original = try marketWorld()
        let market = try #require(original.marketDays?.first?.buildingID)
        let seller = original.people[0].id
        let home = try #require(original.houses.first { $0.id == original.people[0].homeID })
        let receiver = original.people[2]
        let receiverHome = try #require(original.houses.first { $0.id == receiver.homeID })
        let engine = GameEngine(world: original)
        let rng = engine.world.rng
        let first = try engine.visitorBuy(marketID: market, stall: 0, sellerID: seller, expectedItem: .wood, expectedPrice: 11).get()
        #expect(first.id == original.nextID)
        #expect(first.kind == .wood)
        #expect(engine.world.rng == rng)
        #expect(try engine.visitorMarketOffers(marketID: market).get().first?.remaining == 1)
        #expect(engine.world.allMarketOffers.first?.proceeds == 11)
        #expect(engine.world.houses.first { $0.id == home.id }?.budget == home.budget)
        #expect(engine.world.events.last?.facts.contains { $0.key == "buyer" && $0.text == "visitor" } == true)

        let data = try JSONEncoder().encode(engine.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: data))
        #expect(restored.visitorInventory == [first])
        let second = try restored.visitorBuy(marketID: market, stall: 0, sellerID: seller, expectedItem: .wood, expectedPrice: 11).get()
        #expect(second.id != first.id)
        #expect(restored.world.allMarketOffers.first?.remaining == 0)
        #expect(restored.world.people[0].journey?.purpose == .home)
        #expect(restored.snapshot.markets.first { $0.id == market }?.stalls.allSatisfy { $0.sellerID != seller } == true)
        #expect(restored.world.allMarketOffers.first?.proceeds == 22)
        try restored.visitorGive(itemID: first.id, residentID: receiver.id).get()
        #expect(restored.visitorInventory == [second])
        #expect(restored.world.houses.first { $0.id == receiverHome.id }?.wood == receiverHome.wood + 1)
        let marketPosition = try #require(restored.world.buildings.first { $0.id == market }?.position)
        let travel = try #require(restored.route(marketPosition, home.position))
        restored.advance(minutes: Int(ceil(travel.minutes)) + 1)
        #expect(restored.world.houses.first { $0.id == home.id }?.budget == home.budget + 22)
        #expect(restored.world.allMarketOffers.first?.proceeds == 0)
        let again = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(restored.world)))
        #expect(again.visitorInventory == [second])
    }

    @Test func failedRequestsNeverMutateState() throws {
        var world = try marketWorld()
        world.people[2].position = GridPoint(x: 0, y: 0)
        let engine = GameEngine(world: world)
        let market = try #require(world.marketDays?.first?.buildingID)
        let item = try engine.visitorBuy(marketID: market, stall: 0, sellerID: world.people[0].id, expectedItem: .wood, expectedPrice: 11).get()
        let before = try JSONEncoder.visitorSorted.encode(engine.world)
        #expect(engine.visitorBuy(marketID: market, stall: 1, sellerID: world.people[0].id, expectedItem: .wood, expectedPrice: 11) == .failure(.offerUnavailable))
        #expect(engine.visitorBuy(marketID: market, stall: 0, sellerID: world.people[0].id, expectedItem: .wood, expectedPrice: 10) == .failure(.offerUnavailable))
        #expect(failure(engine.visitorGive(itemID: -1, residentID: world.people[2].id)) == .itemNotFound)
        #expect(engine.visitorMarketOffers(marketID: -1) == .failure(.marketNotFound))
        #expect(try JSONEncoder.visitorSorted.encode(engine.world) == before)
    }

    @Test func selectedGiftIDsPreserveValidationOrderAndAtomicity() throws {
        var world = try marketWorld()
        let id = world.nextID
        world.visitorInventory = [.init(id: id, kind: .wood), .init(id: id + 1, kind: .wood)]
        world.nextID += 2
        let engine = GameEngine(world: world)
        let residentID = world.people[2].id
        let houseID = world.houses[0].id

        engine.world.gameOver = true
        let gameOverState = try encodedWorld(engine.world)
        #expect(failure(engine.visitorGive(itemIDs: [], residentID: residentID)) == .invalidQuantity)
        #expect(failure(engine.visitorGive(itemIDs: [id, id], residentID: residentID)) == .invalidQuantity)
        #expect(failure(engine.visitorDepositHouseStock(houseID: houseID, itemIDs: [id, id])) == .gameOver)
        #expect(try encodedWorld(engine.world) == gameOverState)

        engine.world.gameOver = false
        let before = try encodedWorld(engine.world)
        #expect(failure(engine.visitorGive(itemIDs: [id, id + 2], residentID: residentID)) == .itemNotFound)
        #expect(failure(engine.visitorDepositHouseStock(houseID: houseID, itemIDs: [])) == .invalidQuantity)
        #expect(try encodedWorld(engine.world) == before)
        try engine.visitorGive(itemIDs: [id, id + 1], residentID: residentID).get()
        #expect(engine.visitorInventory == [])
    }

    @Test func legacyInventoryRequiresExplicitInitialization() throws {
        let world = try marketWorld()
        let data = try JSONEncoder().encode(world)
        var json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        json.removeValue(forKey: "visitorInventory")
        let legacy = try JSONDecoder().decode(World.self, from: JSONSerialization.data(withJSONObject: json))
        let engine = GameEngine(world: legacy)
        let market = try #require(world.marketDays?.first?.buildingID)
        #expect(engine.visitorInventory == nil)
        #expect(engine.visitorBuy(marketID: market, stall: 0, sellerID: world.people[0].id, expectedItem: .wood, expectedPrice: 11) == .failure(.inventoryUnavailable))
        try engine.initializeLegacyVisitorInventory().get()
        #expect(engine.visitorInventory == [])
        #expect(failure(engine.initializeLegacyVisitorInventory()) == .inventoryAlreadyInitialized)
    }

    @Test func overflowAndInvalidOffersAreAtomic() throws {
        var world = try marketWorld()
        let market = try #require(world.marketDays?.first?.buildingID)
        world.marketDays?[0].offers[0].proceeds = Int.max
        let engine = GameEngine(world: world)
        let before = try JSONEncoder.visitorSorted.encode(engine.world)
        #expect(engine.visitorBuy(marketID: market, stall: 0, sellerID: world.people[0].id, expectedItem: .wood, expectedPrice: 11) == .failure(.arithmeticOverflow))
        #expect(try JSONEncoder.visitorSorted.encode(engine.world) == before)
        engine.world.marketDays?[0].offers[0].proceeds = 0
        engine.world.marketDays?[0].offers[0].tool = .gun
        let invalid = try JSONEncoder.visitorSorted.encode(engine.world)
        #expect(engine.visitorMarketOffers(marketID: market) == .failure(.invalidOffer))
        #expect(engine.visitorBuy(marketID: market, stall: 0, sellerID: world.people[0].id, expectedItem: .wood, expectedPrice: 11) == .failure(.invalidOffer))
        #expect(try JSONEncoder.visitorSorted.encode(engine.world) == invalid)
    }

    @Test func marketPurchaseReservesItemAndEventIDsAtLimit() throws {
        let engine = GameEngine(world: try marketWorld())
        let market = try #require(engine.world.marketDays?.first?.buildingID)
        let seller = engine.world.people[0].id
        engine.world.nextID = ID.max - 1
        let before = try encodedWorld(engine.world)
        #expect(engine.visitorBuy(marketID: market, stall: 0, sellerID: seller,
                                  expectedItem: .wood, expectedPrice: 11) == .failure(.arithmeticOverflow))
        #expect(try encodedWorld(engine.world) == before)

        engine.world.nextID = ID.max - 2
        let item = try engine.visitorBuy(marketID: market, stall: 0, sellerID: seller,
                                         expectedItem: .wood, expectedPrice: 11).get()
        #expect(item.id == ID.max - 2)
        #expect(engine.world.events.last?.id == ID.max - 1)
        #expect(engine.world.nextID == ID.max)
    }

    @Test(arguments: VisitorItemKind.allCases.filter { $0 != .wool })
    func purchasesAndGiftsEveryNamedKind(kind: VisitorItemKind) throws {
        var world = try marketWorld()
        let market = try #require(world.marketDays?.first?.buildingID)
        let seller = world.people[0].id
        let receiver = world.people[2]
        let h = try #require(world.houses.firstIndex { $0.id == receiver.homeID })
        if let resource = ResourceKind(rawValue: kind.rawValue), resource != .luxury {
            world.marketDays?[0].offers[0].resource = resource
        } else {
            world.marketDays?[0].offers[0].resource = .luxury
            if let tool = World.ToolKind(rawValue: kind.rawValue) { world.marketDays?[0].offers[0].tool = tool }
            else if let item = World.FarmItem(rawValue: kind.rawValue) { world.marketDays?[0].offers[0].farmItem = item }
            else if kind != .bricks { world.marketDays?[0].offers[0].product = World.SoldProduct(rawValue: kind.rawValue) }
        }
        let engine = GameEngine(world: world)
        #expect(try engine.visitorMarketOffers(marketID: market).get().first?.item == kind)
        let bought = try engine.visitorBuy(marketID: market, stall: 0, sellerID: seller, expectedItem: kind, expectedPrice: 11).get()
        #expect(engine.world.events.last?.facts.contains { $0.key == "item" && $0.text == kind.rawValue } == true)
        try engine.visitorGive(itemID: bought.id, residentID: receiver.id).get()
        let house = engine.world.houses[h]
        switch kind {
        case .food: #expect(house.food == world.houses[h].food + 1)
        case .wood: #expect(house.wood == world.houses[h].wood + 1)
        case .iron: #expect(house.iron == world.houses[h].iron + 1)
        case .stone: #expect(house.stone == world.houses[h].stone + 1)
        case .bricks: #expect(house.bricks == world.houses[h].bricks + 1)
        case .nails: #expect(house.nails == world.houses[h].nails + 1)
        case .wool: Issue.record("Wool is inventory-only, not a market item.")
        case .shovel, .pencil, .pickaxe, .gun: #expect(house.tools.last?.rawValue == kind.rawValue)
        case .fence, .grindingStone: #expect(house.farmItems?.last?.rawValue == kind.rawValue)
        case .furniture, .woodDecoration, .ironDecoration, .stoneDecoration:
            #expect(house.identifiedGoods?.contains { $0.product.rawValue == kind.rawValue && $0.quantity == 1 } == true)
            #expect(house.goods == world.houses[h].goods + 1)
        }
        #expect(engine.visitorInventory == [])
    }

    @Test func secondMarketPurchaseKeepsOtherMarketsAndActiveSelection() throws {
        var world = try marketWorld()
        let first = try #require(world.marketDays?.first)
        let originalMarket = try #require(world.buildings.first { $0.id == first.buildingID })
        var otherMarket = originalMarket
        otherMarket.id = world.nextID
        world.nextID += 1
        world.buildings.append(otherMarket)
        world.people[1].position = otherMarket.position
        world.people[1].job = .init(kind: .market, buildingID: otherMarket.id, skill: 10)
        let seller = world.people[1].id
        let home = try #require(world.people[1].homeID)
        world.marketDays?.append(.init(buildingID: otherMarket.id, closeMinute: 900, offers: [
            .init(sellerID: seller, houseID: home, resource: .food, remaining: 1, price: 10, stall: 1)
        ], queenArrival: nil, queenReturn: nil))
        world.activeMarketDay = 0
        let engine = GameEngine(world: world)
        _ = try engine.visitorBuy(marketID: otherMarket.id, stall: 1, sellerID: seller, expectedItem: .food, expectedPrice: 10).get()
        #expect(engine.world.activeMarketDay == 0)
        #expect(engine.world.marketDays?[0].offers[0].remaining == 2)
        #expect(engine.world.marketDays?[1].offers[0].remaining == 0)
        #expect(engine.world.people[1].journey?.purpose == .home)
    }

    @Test func visitorBuysFruitAsOneFivePointItem() throws {
        var world = try marketWorld()
        let market = try #require(world.marketDays?.first?.buildingID)
        let seller = world.people[0].id
        let home = try #require(world.people[0].homeID)
        world.marketDays?[0].offers = [
            .init(sellerID: seller, houseID: home, resource: .food,
                  remaining: 5, price: 2, stall: 0)
        ]
        world.marketDays?[0].offers[0].foodInventory =
            FoodInventory(amounts: [.init(kind: .apple, quantity: 5)])
        world.marketDays?[0].offers[0].foodKind = .apple
        let engine = GameEngine(world: world)
        let item = try engine.visitorBuy(marketID: market, stall: 0, sellerID: seller,
                                         expectedItem: .food, expectedPrice: 2).get()
        #expect(item.foodKind == .apple)
        #expect(item.foodPoints == 5)
        #expect(engine.world.allMarketOffers.first?.remaining == 0)
        #expect(engine.world.allMarketOffers.first?.sold == 5)
        #expect(engine.world.allMarketOffers.first?.proceeds == 10)
        let restored = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.visitorInventory?.first == item)
    }
}
