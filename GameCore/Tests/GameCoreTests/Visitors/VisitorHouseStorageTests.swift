import Foundation
import Testing
@testable import GameCore

struct VisitorHouseStorageTests {
    private func failure(_ result: Result<Void, VisitorCommerceError>) -> VisitorCommerceError? {
        if case .failure(let error) = result { return error }
        return nil
    }

    @Test(arguments: VisitorItemKind.allCases)
    func transferRoundTrip(kind: VisitorItemKind) throws {
        var world = World(seed: 42)
        let houseID = world.houses[0].id
        let engine = GameEngine(world: world)
        let original = try #require(engine.world.houses[0].visitorStock)
        let start = original.quantity(of: kind)
        let item = VisitorItem(id: world.nextID, kind: kind)
        world.nextID += 1
        world.visitorInventory = [item]
        engine.world = world
        try engine.visitorDepositHouseStock(houseID: houseID, itemIDs: [item.id]).get()
        #expect(engine.world.houses[0].visitorStock?.quantity(of: kind) == start + 1)
        #expect(engine.snapshot.houses.first { $0.id == houseID }?.visitorHouseStock?.quantity(of: kind) == start + 1)
        try engine.visitorTakeHouseStock(houseID: houseID, kind: kind, quantity: 1).get()
        #expect(engine.world.houses[0].visitorStock?.quantity(of: kind) == start)
        #expect(engine.visitorInventory?.map(\.kind) == [kind])
        let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world))
        #expect(restored.visitorInventory?.map(\.kind) == [kind])
        #expect(restored.houses[0].visitorStock?.quantity(of: kind) == start)
    }

    @Test func invalidTransfersLeaveWorldUnchanged() throws {
        var world = World(seed: 42)
        world.visitorInventory = [.init(id: world.nextID, kind: .food)]
        world.nextID += 1
        let engine = GameEngine(world: world)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let before = try encoder.encode(engine.world)
        #expect(failure(engine.visitorTakeHouseStock(houseID: world.houses[0].id, kind: .food, quantity: Int.max)) == .invalidQuantity)
        #expect(failure(engine.visitorDepositHouseStock(houseID: world.houses[0].id, itemIDs: [world.nextID])) == .itemNotFound)
        #expect(failure(engine.visitorDepositHouseStock(houseID: world.houses[0].id, itemIDs: [world.nextID - 1, world.nextID - 1])) == .invalidQuantity)
        #expect(try encoder.encode(engine.world) == before)
    }

    @Test func houseWithdrawalIDLimitAndValidationOrderAreStable() throws {
        let engine = GameEngine(world: World(seed: 42))
        let houseID = engine.world.houses[0].id
        engine.world.houses[0].wood = 2
        engine.world.visitorInventory = []
        engine.world.nextID = ID.max
        let before = try encodedWorld(engine.world)
        #expect(failure(engine.visitorTakeHouseStock(houseID: houseID, kind: .wood, quantity: 3)) == .invalidQuantity)
        #expect(failure(engine.visitorTakeHouseStock(houseID: houseID, kind: .wood, quantity: 1)) == .arithmeticOverflow)
        #expect(try encodedWorld(engine.world) == before)

        engine.world.nextID = ID.max - 1
        try engine.visitorTakeHouseStock(houseID: houseID, kind: .wood, quantity: 1).get()
        #expect(engine.world.nextID == ID.max)
        #expect(engine.visitorInventory?.map(\.id) == [ID.max - 1])
        #expect(engine.world.houses[0].wood == 1)
    }

    @Test func unidentifiedGoodsRemainUnidentified() throws {
        var world = World(seed: 42)
        world.houses[0].goods = 3
        world.houses[0].identifiedGoods = nil
        let engine = GameEngine(world: world)
        let stock = try #require(engine.snapshot.houses.first { $0.id == world.houses[0].id }?.visitorHouseStock)
        #expect(stock.unidentifiedGoods == 3)
        #expect(stock.quantity(of: .furniture) == 0)
        #expect(failure(engine.visitorTakeHouseStock(houseID: world.houses[0].id, kind: .furniture, quantity: 1)) == .invalidQuantity)
    }
}
