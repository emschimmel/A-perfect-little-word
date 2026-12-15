import Foundation
import Testing
@testable import GameCore

@Suite struct VisitorGiftDeliveryTests {
    private func travellingWorld() -> World {
        var world = World(seed: 91)
        world.minute = 700
        let home = world.houses[0].position
        let start = GridPoint(x: home.x, y: home.y + 1)
        world.people[0].position = start
        world.people[0].job = .init(kind: .errand, buildingID: nil, skill: 0, finished: true)
        world.people[0].journey = .init(purpose: .home, points: [start, home])
        world.people[0].carriedResource = .stone
        world.people[0].carriedAmount = 3
        let kinds: [VisitorItemKind] = [.food, .wood, .iron, .pencil, .fence, .furniture, .food]
        world.visitorInventory = kinds.enumerated().map { .init(id: world.nextID + ID($0.offset), kind: $0.element) }
        world.nextID += ID(kinds.count)
        return world
    }

    @Test func multipleGiftsSurviveReloadAndDeliverOnceWithOtherCargo() throws {
        let world = travellingWorld()
        let engine = GameEngine(world: world)
        let personID = world.people[0].id
        let items = try #require(engine.visitorInventory)
        let rng = engine.world.rng
        for item in items { try engine.visitorGive(itemID: item.id, residentID: personID).get() }
        #expect(engine.visitorInventory == [])
        #expect(engine.world.people[0].carriedVisitorGifts == items)
        #expect(engine.world.people[0].carriedResource == .stone)
        #expect(engine.world.houses[0].food == world.houses[0].food)
        #expect(engine.world.rng == rng)
        #expect(engine.visitorGive(itemID: items[0].id, residentID: personID).failure == .itemNotFound)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.world.people[0].carriedVisitorGifts == items)
        for _ in 0..<(Int(Balance.walkingMinutesPerHouseWidth) + 3) { restored.world.minute += 1; restored.advanceWorkMinute() }
        let house = restored.world.houses[0]
        #expect(house.food == world.houses[0].food + 2)
        #expect(house.wood == world.houses[0].wood + 1)
        #expect(house.iron == world.houses[0].iron + 1)
        #expect(house.stone == world.houses[0].stone + 3)
        #expect(house.tools.contains(.pencil))
        #expect(house.farmItems?.contains(.fence) == true)
        #expect(house.goods == world.houses[0].goods + 1)
        #expect(house.identifiedGoods?.contains { $0.product == .furniture && $0.quantity == 1 } == true)
        #expect(restored.world.people[0].carriedVisitorGifts == nil)
        #expect(restored.deliverVisitorGifts(for: 0, to: house.id))
        #expect(restored.world.houses[0].food == house.food)
    }

    @Test func deathTransfersMixedGiftsAndSurvivesReloadWithoutDuplication() throws {
        let world = travellingWorld()
        let engine = GameEngine(world: world)
        for item in try #require(engine.visitorInventory) {
            try engine.visitorGive(itemID: item.id, residentID: world.people[0].id).get()
        }
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        restored.handleDeathInventory(0)
        #expect(restored.world.houses[0].food == world.houses[0].food + 2)
        #expect(restored.world.houses[0].wood == world.houses[0].wood + 1)
        #expect(restored.world.houses[0].stone == world.houses[0].stone + 3)
        #expect(restored.world.houses[0].tools.contains(.pencil))
        #expect(restored.world.people[0].carriedVisitorGifts == nil)
        restored.handleDeathInventory(0)
        #expect(restored.world.houses[0].wood == world.houses[0].wood + 1)
    }

    @Test func giftsFollowChangedHouseholdForNormalHomeArrival() throws {
        var world = travellingWorld()
        let oldHome = world.houses[0]
        let newHome = world.houses[1]
        let engine = GameEngine(world: world)
        let item = try #require(engine.visitorInventory?.first { $0.kind == .wood })
        try engine.visitorGive(itemID: item.id, residentID: world.people[0].id).get()
        // Model the existing midnight reassignment, then a journey to the new home.
        engine.world.people[0].homeID = newHome.id
        let start = GridPoint(x: newHome.position.x, y: newHome.position.y + 1)
        engine.world.people[0].position = start
        engine.world.people[0].journey = .init(purpose: .home, points: [start, newHome.position])
        world = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world))
        let restored = GameEngine(world: world)
        for _ in 0..<(Int(Balance.walkingMinutesPerHouseWidth) + 3) { restored.world.minute += 1; restored.advanceWorkMinute() }
        #expect(restored.world.houses[0].wood == oldHome.wood)
        #expect(restored.world.houses[1].wood == newHome.wood + 1)
        #expect(restored.world.people[0].carriedVisitorGifts == nil)
    }

    @Test func overflowAndMissingHouseDoNotLoseOrPartiallyDeliverGifts() throws {
        var world = travellingWorld()
        world.houses[0].wood = Int.max
        let engine = GameEngine(world: world)
        let food = try #require(engine.visitorInventory?.first { $0.kind == .food })
        let wood = try #require(engine.visitorInventory?.first { $0.kind == .wood })
        try engine.visitorGive(itemID: food.id, residentID: world.people[0].id).get()
        try engine.visitorGive(itemID: wood.id, residentID: world.people[0].id).get()
        #expect(!engine.deliverVisitorGifts(for: 0, to: world.houses[0].id))
        #expect(engine.world.houses[0].food == world.houses[0].food)
        #expect(engine.world.people[0].carriedVisitorGifts == [food, wood])
        engine.world.simulationError = nil
        engine.world.people[0].homeID = nil
        engine.handleDeathInventory(0)
        #expect(engine.world.people[0].carriedVisitorGifts == [food, wood])
        #expect(engine.world.simulationError != nil)
    }
}

private extension Result where Failure == VisitorCommerceError {
    var failure: VisitorCommerceError? {
        if case .failure(let error) = self { return error }
        return nil
    }
}
