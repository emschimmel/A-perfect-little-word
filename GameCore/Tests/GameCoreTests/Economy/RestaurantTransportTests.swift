import Foundation
import Testing
@testable import GameCore

@Suite struct RestaurantTransportTests {
    private func carrierEngine() throws -> (GameEngine, ID, ID, ID, GridPoint) {
        var world = World(seed: 66)
        let restaurantID = world.nextID
        let restaurantPosition = GridPoint(x: 4, y: 4)
        world.buildings.append(.init(id: restaurantID, name: "R", type: .restaurant,
                                     position: restaurantPosition))
        world.nextID += 1
        let workerID = world.people[0].id
        let houseID = try #require(world.people[0].homeID)
        world.people[0].skills = [SkillLevel(skill: .cooking, level: 10)]
        world.people[0].job = .init(kind: .restaurant, buildingID: restaurantID, skill: 10)
        let houseIndex = try #require(world.houses.firstIndex { $0.id == houseID })
        world.houses[houseIndex].food = 250
        world.houses[houseIndex].foodInventory =
            FoodInventory(amounts: [.init(kind: .bread, quantity: 250)])
        return (GameEngine(world: world), restaurantID, workerID, houseID, restaurantPosition)
    }

    @Test func legacyUnknownLocationDecodesWithoutTeleporting() throws {
        var world = World(seed: 42)
        let restaurantID = world.nextID
        world.buildings.append(.init(id: restaurantID, name: "R", type: .restaurant,
                                     position: GridPoint(x: 4, y: 4)))
        let owner = world.houses[0].id
        let worker = world.people[0].id
        world.restaurantStocks = [.init(day: world.day, restaurantID: restaurantID, employeeIDs: [worker],
            contributions: [.init(houseID: owner, food: FoodInventory(amounts: [.init(kind: .bread, quantity: 200)]))])]
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world)))
        #expect(restored.world.restaurantStocks?.first?.contributions.first?.phase == nil)
        let homeFood = restored.world.houses[0].food
        #expect(restored.returnRestaurantFood(restaurantID: restaurantID).restaurantError == .unavailable)
        #expect(restored.world.houses[0].food == homeFood)
        #expect(restored.world.restaurantStocks?.first?.contributions.first?.food.total == 200)
    }

    @Test func physicalTransportAndSettlementAreAtomic() throws {
        var world = World(seed: 42)
        let restaurantID = world.nextID
        let position = GridPoint(x: 4, y: 4)
        world.buildings.append(.init(id: restaurantID, name: "R", type: .restaurant, position: position))
        world.nextID += 1
        world.people[0].skills = [SkillLevel(skill: .cooking, level: 10)]
        world.people[0].job = .init(kind: .restaurant, buildingID: restaurantID, skill: 10)
        let worker = world.people[0].id
        let owner = try #require(world.people[0].homeID)
        let guest = world.people[2].id
        let buyer = try #require(world.people[2].homeID)
        let ownerIndex = try #require(world.houses.firstIndex { $0.id == owner })
        let buyerIndex = try #require(world.houses.firstIndex { $0.id == buyer })
        world.houses[ownerIndex].food = 250
        world.houses[ownerIndex].foodInventory = FoodInventory(amounts: [.init(kind: .bread, quantity: 250)])
        world.houses[buyerIndex].budget = 100
        world.minute = Balance.dinnerMinute
        let engine = GameEngine(world: world)
        #expect(engine.reserveRestaurantFood(restaurantID: restaurantID, employeeIDs: [worker],
            tablesToSupply: 1, contributions: [.init(houseID: owner, amount: 250)]).restaurantError == .invalidPlan)
        #expect(engine.reserveRestaurantFood(restaurantID: restaurantID, employeeIDs: [worker],
            tablesToSupply: 1, contributions: [.init(houseID: owner, amount: 250, carrierID: worker)]).restaurantSucceeded)
        #expect(engine.beginRestaurantFoodDelivery(restaurantID: restaurantID, carrierID: worker).restaurantSucceeded)
        #expect(engine.returnRestaurantFood(restaurantID: restaurantID).restaurantError == .unavailable)
        #expect(engine.completeRestaurantFoodDelivery(restaurantID: restaurantID, carrierID: worker).restaurantError == .unavailable)
        engine.world.people[0].position = position
        engine.world.people[2].position = position
        #expect(engine.settleRestaurantMeal(restaurantID: restaurantID, houseID: buyer,
            guestIDs: [guest]).restaurantError == .insufficientFood)
        #expect(engine.world.houses[buyerIndex].budget == 100)
        #expect(engine.completeRestaurantFoodDelivery(restaurantID: restaurantID, carrierID: worker).restaurantSucceeded)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.world.restaurantStocks?.first?.contributions.first?.phase == .atRestaurant)
        #expect(engine.settleRestaurantMeal(restaurantID: restaurantID, houseID: buyer, guestIDs: [guest]).restaurantSucceeded)
        #expect(engine.world.houses[buyerIndex].budget == 50)
        #expect(engine.world.houses[ownerIndex].budget == world.houses[ownerIndex].budget + 50)
        #expect(engine.world.restaurantStocks?.first?.contributions.first?.food.total == 50)
        #expect(engine.settleRestaurantMeal(restaurantID: restaurantID, houseID: buyer,
            guestIDs: [guest]).restaurantError == .unavailable)
        #expect(engine.beginRestaurantFoodReturn(restaurantID: restaurantID, carrierID: worker).restaurantSucceeded)
        #expect(engine.completeRestaurantFoodReturn(restaurantID: restaurantID, carrierID: worker).restaurantError == .unavailable)
        engine.world.people[0].position = nil
        #expect(engine.completeRestaurantFoodReturn(restaurantID: restaurantID, carrierID: worker).restaurantSucceeded)
        #expect(engine.world.houses[ownerIndex].food == 50)
        #expect(engine.world.restaurantStocks?.isEmpty == true)
    }

    @Test func presentWorkersSplitIndivisibleCoinsInIDOrder() throws {
        var world = World(seed: 42)
        let restaurantID = world.nextID
        let position = GridPoint(x: 4, y: 4)
        world.buildings.append(.init(id: restaurantID, name: "R", type: .restaurant, position: position, level: 11))
        world.nextID += 1
        for index in [1, 2] {
            var home = world.houses[0]
            home.id = world.nextID
            world.nextID += 1
            world.houses.append(home)
            world.people[index].homeID = home.id
        }
        let employeeIDs = (0...2).map { world.people[$0].id }.sorted()
        let workerHouses = try employeeIDs.map { id in
            try #require(world.people.first { $0.id == id }?.homeID)
        }
        let carrier = world.people[0].id
        let owner = try #require(world.people[0].homeID)
        let guest = world.people[3].id
        let buyer = try #require(world.people[3].homeID)
        let ownerIndex = try #require(world.houses.firstIndex { $0.id == owner })
        let buyerIndex = try #require(world.houses.firstIndex { $0.id == buyer })
        world.houses[ownerIndex].food = 200
        world.houses[ownerIndex].foodInventory = FoodInventory(amounts: [.init(kind: .bread, quantity: 200)])
        world.houses[buyerIndex].budget = 100
        for index in 0...2 {
            world.people[index].skills = [SkillLevel(skill: .cooking, level: 10)]
            world.people[index].job = .init(kind: .restaurant, buildingID: restaurantID, skill: 10)
        }
        world.minute = Balance.dinnerMinute
        let engine = GameEngine(world: world)
        #expect(engine.reserveRestaurantFood(restaurantID: restaurantID, employeeIDs: employeeIDs.reversed(),
            tablesToSupply: 1, contributions: [.init(houseID: owner, amount: 200, carrierID: carrier)]).restaurantSucceeded)
        #expect(engine.beginRestaurantFoodDelivery(restaurantID: restaurantID, carrierID: carrier).restaurantSucceeded)
        for index in 0...3 { engine.world.people[index].position = position }
        #expect(engine.completeRestaurantFoodDelivery(restaurantID: restaurantID, carrierID: carrier).restaurantSucceeded)
        let before = try workerHouses.map { id in try #require(engine.world.houses.first { $0.id == id }?.budget) }
        #expect(engine.settleRestaurantMeal(restaurantID: restaurantID, houseID: buyer, guestIDs: [guest]).restaurantSucceeded)
        let after = try workerHouses.map { id in try #require(engine.world.houses.first { $0.id == id }?.budget) }
        #expect(zip(after, before).map(-) == [17, 17, 16])
        #expect(engine.world.houses[buyerIndex].budget == 50)
        #expect(engine.world.restaurantStocks?.first?.contributions.first?.food.total == 0)
    }

    @Test func savedCarrierFailureReturnsItsContributionToTheSourceHouse() throws {
        let (engine, restaurantID, workerID, houseID, _) = try carrierEngine()
        try engine.reserveRestaurantFood(
            restaurantID: restaurantID, employeeIDs: [workerID], tablesToSupply: 1,
            contributions: [.init(houseID: houseID, amount: 250, carrierID: workerID)]
        ).get()
        try engine.beginRestaurantFoodDelivery(restaurantID: restaurantID, carrierID: workerID).get()

        let savedWorld = try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)
        )
        let restored = GameEngine(world: savedWorld)
        try restored.recoverRestaurantFoodForCarrier(workerID).get()

        let house = try #require(restored.world.houses.first { $0.id == houseID })
        #expect(house.food == 250)
        #expect(house.foodInventory?.total == 250)
        #expect(restored.world.restaurantStocks?.isEmpty == true)
    }

    @Test func restaurantFoodReturnCompletesAfterMidnightAndReload() throws {
        let (engine, restaurantID, workerID, houseID, restaurantPosition) = try carrierEngine()
        try engine.reserveRestaurantFood(
            restaurantID: restaurantID, employeeIDs: [workerID], tablesToSupply: 1,
            contributions: [.init(houseID: houseID, amount: 250, carrierID: workerID)]
        ).get()
        try engine.beginRestaurantFoodDelivery(restaurantID: restaurantID, carrierID: workerID).get()
        engine.world.people[0].position = restaurantPosition
        try engine.completeRestaurantFoodDelivery(restaurantID: restaurantID, carrierID: workerID).get()
        try engine.beginRestaurantFoodReturn(restaurantID: restaurantID, carrierID: workerID).get()
        engine.world.day += 1
        engine.world.minute = 3
        engine.world.people[0].position = nil

        let savedWorld = try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)
        )
        let restored = GameEngine(world: savedWorld)
        try restored.completeRestaurantFoodReturn(restaurantID: restaurantID, carrierID: workerID).get()

        let house = try #require(restored.world.houses.first { $0.id == houseID })
        #expect(house.food == 250)
        #expect(house.foodInventory?.total == 250)
        #expect(restored.world.restaurantStocks?.isEmpty == true)
    }
}

private extension Result where Success == Void, Failure == RestaurantStockError {
    var restaurantSucceeded: Bool { if case .success = self { return true }; return false }
    var restaurantError: RestaurantStockError? { if case .failure(let value) = self { return value }; return nil }
}
