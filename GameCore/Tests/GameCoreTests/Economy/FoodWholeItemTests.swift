import Foundation
import Testing
@testable import GameCore

@Suite struct FoodWholeItemTests {
    @Test func mealConsumesWholeEggAndDiscardsExcessPoints() throws {
        var food = FoodInventory(amounts: [.init(kind: .eggs, quantity: 10)])
        var rng = SplitMix64(seed: 1)

        let consumed = try #require(food.consumeWholeItems(6, using: &rng))

        #expect(consumed.quantity(of: .eggs) == 10)
        #expect(food.total == 0)
    }

    @Test func transferPreservesWholeItemsAndCompletesExactAmount() throws {
        var food = FoodInventory(amounts: [
            .init(kind: .eggs, quantity: 10), .init(kind: .bread, quantity: 2)
        ])
        var rng = SplitMix64(seed: 2)

        let transferred = try #require(food.transferWholeItems(6, using: &rng))

        #expect(transferred.quantity(of: .eggs) == 5)
        #expect(transferred.quantity(of: .bread) == 1)
        #expect(food.quantity(of: .eggs) == 5)
        #expect(food.quantity(of: .bread) == 1)
    }

    @Test func impossibleTransferAndInvalidStockAreAtomic() {
        let original = FoodInventory(amounts: [.init(kind: .eggs, quantity: 10)])
        var food = original
        var rng = SplitMix64(seed: 3)
        let originalRNG = rng

        #expect(food.transferWholeItems(6, using: &rng) == nil)
        #expect(food == original)
        #expect(rng == originalRNG)

        food = FoodInventory(amounts: [.init(kind: .eggs, quantity: 6)])
        let invalid = food
        #expect(food.consumeWholeItems(1, using: &rng) == nil)
        #expect(food == invalid)
        #expect(rng == originalRNG)
    }

    @Test func legacyEggRemainderBecomesBreadWithoutChangingTotal() throws {
        let legacy = FoodInventory(amounts: [
            .init(kind: .eggs, quantity: 13), .init(kind: .bread, quantity: 2),
            .init(kind: .apple, quantity: 5), .init(kind: .pear, quantity: 10)
        ])

        let normalized = try #require(legacy.normalizingLegacyEggs())

        #expect(normalized.quantity(of: .eggs) == 10)
        #expect(normalized.quantity(of: .bread) == 5)
        #expect(normalized.quantity(of: .apple) == 5)
        #expect(normalized.quantity(of: .pear) == 10)
        #expect(normalized.total == legacy.total)
        #expect(legacy.quantity(of: .eggs) == 13)
    }

    @Test func selectionOnlyPicksAnAffordableWholeItem() throws {
        var stock = FoodInventory(amounts: [
            .init(kind: .eggs, quantity: 5), .init(kind: .bread, quantity: 2)
        ])
        var rng = SplitMix64(seed: 77)
        let first = try #require(stock.takeRandomWholeItem(maximumPoints: 4, using: &rng))
        #expect(first.quantity(of: .bread) == 1)
        #expect(stock.quantity(of: .eggs) == 5)
        let second = try #require(stock.takeRandomWholeItem(maximumPoints: 1, using: &rng))
        #expect(second.quantity(of: .bread) == 1)
        let before = stock
        let beforeRNG = rng
        #expect(stock.takeRandomWholeItem(maximumPoints: 4, using: &rng) == nil)
        #expect(stock == before)
        #expect(rng == beforeRNG)
        let egg = try #require(stock.takeRandomWholeItem(maximumPoints: 5, using: &rng))
        #expect(egg.quantity(of: .eggs) == 5)
        #expect(stock.total == 0)
    }

    @Test func savedHouseQueenAndCarriedFoodMigrateWithoutChangingTotalsOrRandomness() throws {
        let engine = GameEngine(seed: 91)
        let legacy = FoodInventory(amounts: [
            .init(kind: .eggs, quantity: 13), .init(kind: .bread, quantity: 2)
        ])
        engine.world.houses[0].food = 15
        engine.world.houses[0].foodInventory = legacy
        engine.world.queenFood = 15
        engine.world.queenFoodInventory = legacy
        engine.world.people[0].carriedResource = .food
        engine.world.people[0].carriedAmount = 15
        engine.world.people[0].carriedFoodInventory = legacy
        let day = engine.world.day
        engine.world.people[0].residentFarmSettlement = .init(
            carriedFood: 15, carriedFoodInventory: legacy, skillWorkDay: day,
            skillWork: [])
        let gameplayRNG = engine.world.rng
        let compositionRNG = engine.world.foodCompositionRNG

        engine.world.foodWholeItemMigrationVersion = nil
        engine.migrateFoodInventories()

        #expect(engine.world.failure == nil)
        let house = try #require(engine.world.houses[0].foodInventory)
        let queen = try #require(engine.world.queenFoodInventory)
        let carried = try #require(engine.world.people[0].carriedFoodInventory)
        let settlement = try #require(engine.world.people[0].residentFarmSettlement?.carriedFoodInventory)
        for inventory in [house, queen, carried, settlement] {
            #expect(inventory.quantity(of: .eggs) == 10)
            #expect(inventory.quantity(of: .bread) == 5)
            #expect(inventory.total == 15)
        }
        #expect(engine.world.houses[0].food == 15)
        #expect(engine.world.queenFood == 15)
        #expect(engine.world.people[0].carriedAmount == 15)
        #expect(engine.world.people[0].residentFarmSettlement?.carriedFood == 15)
        #expect(engine.world.rng == gameplayRNG)
        #expect(engine.world.foodCompositionRNG == compositionRNG)
        engine.migrateFoodInventories()
        #expect(engine.world.houses[0].foodInventory == house)
        #expect(engine.world.queenFoodInventory == queen)
        #expect(engine.world.people[0].carriedFoodInventory == carried)
        #expect(engine.world.people[0].residentFarmSettlement?.carriedFoodInventory == settlement)
        let saved = try JSONEncoder().encode(engine.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
        #expect(restored.world.failure == nil)
        #expect(restored.world.houses[0].foodInventory == house)
        #expect(restored.world.queenFoodInventory == queen)
        #expect(restored.world.people[0].carriedFoodInventory == carried)
        #expect(restored.world.people[0].residentFarmSettlement?.carriedFoodInventory == settlement)
        #expect(restored.world.rng == gameplayRNG)
        #expect(restored.world.foodCompositionRNG == compositionRNG)
    }

    @Test func savedMarketStocksMigrateAndKeepTheirRemainingPointTotals() throws {
        let engine = GameEngine(seed: 42)
        let market = try #require(engine.world.buildings.first { $0.type == .market })
        let person = engine.world.people[0]
        let home = try #require(person.homeID)
        let legacy = FoodInventory(amounts: [.init(kind: .eggs, quantity: 13)])
        engine.world.people[0].carriedMarketProperty = .init(
            proceeds: 0, goods: [.init(product: .food, quantity: 13)], foodInventory: legacy)
        engine.world.marketDays = [.init(buildingID: market.id, closeMinute: 900, offers: [
            .init(sellerID: person.id, houseID: home, resource: .food, remaining: 13,
                  price: 2, foodKind: .eggs, foodInventory: legacy)
        ], queenArrival: nil, queenReturn: nil, queenFood: 13, queenFoodInventory: legacy)]
        engine.world.foodWholeItemMigrationVersion = nil
        let rng = engine.world.rng
        let saved = try JSONEncoder().encode(engine.world)

        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))

        #expect(restored.world.failure == nil)
        let day = try #require(restored.world.marketDays?.first)
        let offer = try #require(day.offers.first)
        let property = try #require(restored.world.people[0].carriedMarketProperty)
        for inventory in [offer.foodInventory, day.queenFoodInventory, property.foodInventory] {
            let food = try #require(inventory)
            #expect(food.quantity(of: .eggs) == 10)
            #expect(food.quantity(of: .bread) == 3)
            #expect(food.total == 13)
        }
        #expect(offer.remaining == 13)
        #expect(offer.foodKind == nil)
        #expect(day.queenFood == 13)
        #expect(property.goods.first?.quantity == 13)
        #expect(restored.world.rng == rng)
    }

    @Test func savedFarmStockMigratesWithoutChangingItsFoodTotal() throws {
        var world = World(seed: 77)
        let id = world.nextID
        world.nextID += 1
        var farm = World.Building(id: id, name: "Farm", type: .farmAnimals,
                                  position: GridPoint(x: 8, y: 1))
        farm.farmType = .chickens
        farm.farmStock = 12
        farm.farmFoodInventory = FoodInventory(amounts: [
            .init(kind: .eggs, quantity: 7), .init(kind: .chickenLegs, quantity: 5)
        ])
        world.buildings.append(farm)
        world.foodWholeItemMigrationVersion = nil
        let rng = world.rng
        let data = try JSONEncoder().encode(world)

        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: data))

        #expect(restored.world.failure == nil)
        let migratedFarm = try #require(restored.world.buildings.first { $0.id == id })
        let food = try #require(migratedFarm.farmFoodInventory)
        #expect(migratedFarm.farmStock == 12)
        #expect(food.quantity(of: .eggs) == 5)
        #expect(food.quantity(of: .bread) == 2)
        #expect(food.quantity(of: .chickenLegs) == 5)
        #expect(restored.world.rng == rng)
    }

    @Test func invalidLegacyStockFailsExplicitlyInsteadOfDiscardingFood() throws {
        var world = World(seed: 77)
        world.houses[0].food = 10
        world.houses[0].foodInventory = FoodInventory(amounts: [
            .init(kind: .eggs, quantity: 5), .init(kind: .eggs, quantity: 5)
        ])
        let encoded = try JSONEncoder().encode(world)

        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: encoded))

        #expect(restored.world.failure != nil)
        #expect(restored.world.houses[0].food == 10)
        #expect(restored.world.houses[0].foodInventory?.amounts.count == 2)
    }

    @Test func missingLegacyCompositionMigratesDeterministicallyForSmallTotals() throws {
        let engine = GameEngine(seed: 52)
        let rng = engine.world.rng
        let compositionRNG = engine.world.foodCompositionRNG
        for quantity in 0...100 {
            engine.world.houses[0].food = quantity
            engine.world.houses[0].foodInventory = nil
            engine.migrateFoodInventories()
            let first = try #require(engine.world.houses[0].foodInventory)
            #expect(first.total == quantity)
            #expect(first.quantity(of: .eggs) % 5 == 0)
            engine.world.houses[0].foodInventory = nil
            engine.migrateFoodInventories()
            #expect(engine.world.houses[0].foodInventory == first)
        }
        #expect(engine.world.rng == rng)
        #expect(engine.world.foodCompositionRNG == compositionRNG)
    }

    @Test func distributedFallbackNeverCreatesPartialEggs() {
        for quantity in 0...100 {
            for offset in -10...10 {
                let food = FoodInventory.distributed(quantity, offset: offset)
                #expect(food.isValid)
                #expect(food.total == quantity)
                #expect(food.quantity(of: .eggs) % 5 == 0)
                #expect(food.quantity(of: .apple) == 0)
                #expect(food.quantity(of: .pear) == 0)
            }
        }
        let maximum = FoodInventory.distributed(Int.max)
        #expect(maximum.isValid)
        #expect(maximum.total == Int.max)
        #expect(maximum.quantity(of: .eggs) % 5 == 0)
    }

    @Test func transfersMatchAllSmallReachableAmounts() {
        for eggs in 0...4 {
            for bread in 0...7 {
                let original = FoodInventory(amounts: [
                    .init(kind: .eggs, quantity: eggs * 5), .init(kind: .bread, quantity: bread)
                ])
                for amount in 0...(original.total + 1) {
                    let possible = (0...eggs).contains { eggCount in
                        let breadNeeded = amount - eggCount * 5
                        return breadNeeded >= 0 && breadNeeded <= bread
                    }
                    for seed in UInt64(0)...3 {
                        var stock = original
                        var rng = SplitMix64(seed: seed)
                        let initialRNG = rng
                        let taken = stock.transferWholeItems(amount, using: &rng)
                        #expect((taken != nil) == possible)
                        if let taken {
                            #expect(taken.total == amount)
                            #expect(taken.quantity(of: .eggs) % 5 == 0)
                            #expect(stock.quantity(of: .eggs) + taken.quantity(of: .eggs) == eggs * 5)
                            #expect(stock.quantity(of: .bread) + taken.quantity(of: .bread) == bread)
                        } else {
                            #expect(stock == original)
                            #expect(rng == initialRNG)
                        }
                    }
                }
            }
        }
    }
}
