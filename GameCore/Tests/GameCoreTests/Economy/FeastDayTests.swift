import Foundation
import Testing
@testable import GameCore

@Suite struct FeastDayTests {
    private func foodStallEngine() throws -> (GameEngine, ID, ID, ID) {
        var world = World(seed: 42)
        world.day = Balance.daysPerSeason
        world.minute = Balance.queenBreakfastMinute
        let restaurantID = world.nextID
        world.buildings.append(.init(id: restaurantID, name: "R", type: .restaurant,
                                     position: GridPoint(x: 4, y: 4)))
        world.nextID += 1
        let sellerID = world.people[0].id
        let sellerHouseID = try #require(world.people[0].homeID)
        world.people[0].skills = [SkillLevel(skill: .cooking, level: 10)]
        world.people[0].job = .init(kind: .restaurant, buildingID: restaurantID, skill: 10)
        let buyerID = world.people[2].id
        let buyerHouseID = try #require(world.people[2].homeID)
        let buyerHouseIndex = try #require(world.houses.firstIndex { $0.id == buyerHouseID })
        world.houses[buyerHouseIndex].budget = 100

        let offer = World.MarketOffer(
            sellerID: sellerID, houseID: sellerHouseID, resource: .food,
            remaining: 200, price: Balance.feastMealPricePerPerson,
            foodKind: .bread,
            foodInventory: FoodInventory(amounts: [.init(kind: .bread, quantity: 200)])
        )
        let stall = FeastDayState.Stall(
            id: world.nextID, sellerID: sellerID,
            kind: .food(restaurantID: restaurantID),
            location: .square(GridPoint(x: 20, y: 20)), offer: offer
        )
        world.nextID += 1
        world.feastDayState = try FeastDayState.plan(
            day: world.day,
            restaurantEmployees: [.init(restaurantID: restaurantID, personID: sellerID)],
            stalls: [stall]
        ).get()
        world.foodCompositionRNG = SplitMix64(seed: world.seed)
        return (GameEngine(world: world), buyerID, buyerHouseID, sellerID)
    }

    @Test func foodStallShortageAndUnaffordableMealsDoNotMutateSavedState() throws {
        let (engine, buyerID, buyerHouseID, sellerID) = try foodStallEngine()
        let houseIndex = try #require(engine.world.houses.firstIndex { $0.id == buyerHouseID })
        #expect(!engine.purchaseFeastMeal(
            buyerID: buyerID, buyerHouseID: buyerHouseID,
            meal: .breakfast, foodPoints: 201
        ))
        #expect(engine.world.houses[houseIndex].budget == 100)
        #expect(engine.world.feastDayState?.stalls.first?.offer?.remaining == 200)
        #expect(engine.world.feastDayState?.mealPurchases.isEmpty == true)

        engine.world.houses[houseIndex].budget = 0
        #expect(!engine.purchaseFeastMeal(
            buyerID: buyerID, buyerHouseID: buyerHouseID,
            meal: .breakfast, foodPoints: 10
        ))
        #expect(engine.world.houses[houseIndex].budget == 0)
        #expect(engine.world.feastDayState?.stalls.first?.offer?.remaining == 200)
        #expect(engine.world.feastDayState?.mealPurchases.isEmpty == true)
        #expect(engine.world.people.first { $0.id == sellerID }?.earnedToday == 0)
    }

    @Test func mealPurchasePersistsAcrossReloadAndCannotBeChargedTwice() throws {
        let (engine, buyerID, buyerHouseID, _) = try foodStallEngine()
        #expect(engine.purchaseFeastMeal(
            buyerID: buyerID, buyerHouseID: buyerHouseID,
            meal: .breakfast, foodPoints: 10
        ))
        let savedWorld = try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)
        )
        let restored = GameEngine(world: savedWorld)
        let houseIndex = try #require(restored.world.houses.firstIndex { $0.id == buyerHouseID })
        #expect(restored.world.houses[houseIndex].budget == 50)
        #expect(restored.world.feastDayState?.mealPurchases.count == 1)
        #expect(restored.world.feastDayState?.stalls.first?.offer?.remaining == 190)
        #expect(restored.world.feastDayState?.stalls.first?.unsettledCoins == 50)

        #expect(!restored.purchaseFeastMeal(
            buyerID: buyerID, buyerHouseID: buyerHouseID,
            meal: .breakfast, foodPoints: 10
        ))
        #expect(restored.world.houses[houseIndex].budget == 50)
        #expect(restored.world.feastDayState?.mealPurchases.count == 1)
        #expect(restored.settleFeastDay())
        #expect(restored.world.feastDayState == nil)
        #expect(restored.world.failure == nil)
    }

    @Test func feastDayStartsAndItsSavedStateSettlesAcrossDayBoundaries() throws {
        var world = World(seed: 15)
        world.day = Balance.daysPerSeason - 1
        world.minute = Balance.minutesPerDay - 1
        let engine = GameEngine(world: world)

        engine.advance(minutes: 1)

        #expect(engine.world.day == Balance.daysPerSeason)
        #expect(engine.world.feastDayState?.day == engine.world.day)
        #expect(engine.world.feastDayState?.queenPosition != nil)
        #expect(engine.world.feastDayState?.jesterPosition != nil)
        #expect(engine.world.newEvents.filter { $0.kind == .feastStarted }.count == 1)

        let reloaded = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)
        ))
        #expect(reloaded.world.feastDayState?.day == engine.world.day)
        reloaded.world.minute = Balance.minutesPerDay - 1
        reloaded.advance(minutes: 1)
        #expect(reloaded.world.day == Balance.daysPerSeason + 1)
        #expect(reloaded.world.feastDayState == nil)
    }
}
