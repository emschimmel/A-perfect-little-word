import Foundation
import Testing
@testable import GameCore

@Suite struct EarlyFoodCommuteTests {
    @Test func seed42MarketSellersTravelBeforeOpeningWhenNeeded() throws {
        var world = GameEngine(seed: 42).world
        world.day = 7
        world.houses[0].food = 120
        world.houses[0].foodInventory = .distributed(120)
        world.houses[1].food = 20
        world.houses[1].foodInventory = .distributed(20)
        for index in world.houses.indices { world.houses[index].iron += 100 }
        let engine = GameEngine(world: world)
        let marketIndex = try #require(engine.world.buildings.firstIndex { $0.type == .market })
        let position = try #require(stride(from: 40, through: 180, by: 10)
            .map { GridPoint(x: $0, y: 11) }
            .first { destination in
                engine.world.houses.allSatisfy {
                    engine.workplaceNeedsEarlyDeparture(from: $0.position, to: destination)
                }
            })
        engine.world.buildings[marketIndex].position = position
        engine.advance(minutes: Balance.workStartMinute - 1)
        let market = try #require(engine.world.buildings.first { $0.type == .market })
        let sellers = engine.world.people.filter { !$0.isDead && $0.job?.kind == .market }

        #expect(!sellers.isEmpty)
        #expect(sellers.allSatisfy { engine.earlyDepartureResidentIDs().contains($0.id) })
        #expect(sellers.allSatisfy { $0.position == market.position })
        #expect(engine.world.marketDay?.opened != true)
        #expect(engine.world.marketDays?.flatMap(\.offers).allSatisfy { $0.sold == 0 } == true)

        engine.advance(minutes: 1)
        #expect(engine.world.marketDay?.opened == true)
    }

    @Test func seed42FoodShortageTrainsAdditionalFoodWorkersWithoutDeathsForThirtyDays() {
        let engine = GameEngine(seed: 42)
        let beginners = Set(engine.world.people.filter { person in
            person.kind == .adult &&
                !person.skills.contains { [.hunting, .farming].contains($0.skill) && $0.level >= Balance.minimumWorkSkill }
        }.map(\.id))
        engine.advance(minutes: 30 * Balance.minutesPerDay)

        #expect(engine.world.people.allSatisfy { !$0.isDead })
        #expect(engine.world.people.contains { person in
            beginners.contains(person.id) &&
                person.skills.contains { [.hunting, .farming].contains($0.skill) && $0.level >= Balance.minimumWorkSkill }
        })
    }

    @Test func villageFoodShortageUsesOneSharedEarlyBreakfastAndReachableHunt() throws {
        var world = GameEngine(seed: 42).world
        let hunter = try #require(world.people.first {
            $0.skills.contains { $0.skill == .hunting && $0.level >= Balance.minimumWorkSkill }
        })
        let hunterHouseID = try #require(hunter.homeID)
        for index in world.houses.indices {
            world.houses[index].food = world.houses[index].id == hunterHouseID ? 40 : 0
            world.houses[index].foodInventory = .init(amounts: [
                .init(kind: .bread, quantity: world.houses[index].food)
            ])
        }

        let engine = GameEngine(world: world)
        let office = try #require(engine.world.buildings.firstIndex { $0.type == .huntingOffice })
        let start = try #require(engine.world.houses.first { $0.id == hunterHouseID }).position
        let position = try #require(stride(from: 40, through: 180, by: 10)
            .map { GridPoint(x: $0, y: start.y) }
            .first { engine.workplaceNeedsEarlyDeparture(from: start, to: $0) })
        engine.world.buildings[office].position = position
        engine.advance(minutes: Balance.earliestHouseholdBreakfastMinute)
        let hunterHouse = try #require(engine.world.houses.first { $0.id == hunterHouseID })
        #expect(engine.world.earlyBreakfastHouseIDs?.contains(hunterHouseID) == true)
        #expect(hunterHouse.food == 30)

        let restoredWorld = try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)
        )
        #expect(restoredWorld.earlyBreakfastHouseIDs?.contains(hunterHouseID) == true)
        let resumed = GameEngine(world: restoredWorld)
        #expect(resumed.world.earlyBreakfastHouseIDs?.contains(hunterHouseID) == true)
        resumed.advance(minutes: Balance.breakfastMinute - Balance.earliestHouseholdBreakfastMinute)
        #expect(resumed.world.houses.first { $0.id == hunterHouseID }?.food == 30)
        #expect(resumed.world.people.contains { $0.job?.kind == .hunting })
        #expect(resumed.world.earlyDepartureResidentIDs?.isEmpty == false)
        #expect(resumed.world.people.contains {
            $0.job?.kind == .hunting && ($0.journey != nil || $0.residentBusTrip != nil)
        })
        resumed.advance(minutes: resumed.departureMinute - Balance.breakfastMinute)
        #expect(resumed.world.people.contains {
            $0.job?.kind == .hunting && $0.position != hunterHouse.position
        })
    }

    @Test func insufficientReachableMarketFoodDoesNotSuppressFoodProduction() throws {
        var world = GameEngine(seed: 42).world
        let source = try #require(world.houses.firstIndex { $0.id == 2 })
        let hungry = try #require(world.houses.firstIndex { $0.id == 3 })
        world.houses[source].food = 45
        world.houses[hungry].food = 7
        let engine = GameEngine(world: world)
        engine.prepareEarlyBreakfastPlan()

        #expect(engine.marketOfferResource(source)?.0 == .food)
        #expect(engine.reachableMarketFoodOfferAmount(source) == 5)
        #expect(engine.villageFoodShortage())

        engine.world.houses[source].food = 60
        #expect(engine.reachableMarketFoodOfferAmount(source) == 20)
        #expect(!engine.villageFoodShortage())
    }
}
