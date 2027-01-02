import Foundation
import Testing
@testable import GameCore

@Suite struct MarketEggErrandSafetyTests {
    private func fixture() throws -> GameEngine {
        var world = World(seed: 817)
        world.minute = Balance.workStartMinute + 30
        let coop = try #require(world.buildings.first { $0.id == world.coops[0].buildingID })
        let position = GridPoint(x: coop.position.x + 2, y: coop.position.y)
        let market = World.Building(id: world.nextID, name: "Market", type: .market, position: position)
        world.nextID += 1
        world.buildings.append(market)
        let homeID = try #require(world.people[0].homeID)
        let residentID = world.people[0].id
        let minute = world.minute
        world.people[0].position = position
        world.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1,
                                    returnMinute: minute + 120)
        world.people[0].workedToday = true
        world.people[0].carriedResource = .wood
        world.people[0].carriedAmount = 2
        world.marketDays = [.init(buildingID: market.id, closeMinute: minute + 120, offers: [
            .init(sellerID: residentID, houseID: homeID, resource: .wood,
                  remaining: 3, sold: 2, proceeds: 20, price: 10, stall: 1)
        ], queenArrival: nil, queenReturn: nil, dynamicStalls: true)]
        world.coops[0].collections = [.init(id: residentID, minute: minute)]
        return GameEngine(world: world)
    }

    @Test func sellerWithOfferAndPurchasesCannotStartEggErrandEvenAfterReload() throws {
        let engine = try fixture()
        let encoder = JSONEncoder()
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: encoder.encode(engine.world)))
        for item in [engine, replay] {
            item.advanceCoops()
            #expect(item.world.failure == nil)
            #expect(item.world.people[0].workErrand == nil)
            #expect(item.world.people[0].journey == nil)
            #expect(item.world.coops[0].collections.count == 1)
            #expect(item.world.people[0].carriedAmount == 2)
            #expect(item.world.allMarketOffers.first?.remaining == 3)
            #expect(item.world.allMarketOffers.first?.proceeds == 20)
        }
        encoder.outputFormatting = .sortedKeys
        #expect(try encoder.encode(engine.world) == encoder.encode(replay.world))
    }

    @Test func hypotheticalOutboundSellerClosureFailsExplicitlyWithoutLosingProperty() throws {
        let engine = try fixture()
        let person = engine.world.people[0]
        let marketID = try #require(person.job?.buildingID)
        let origin = try #require(person.position)
        let coop = try #require(engine.world.buildings.first { $0.id == engine.world.coops[0].buildingID })
        let day = engine.world.day
        engine.world.people[0].workErrandState = .init(
            day: day, origin: origin, marketID: nil, jobKind: .market,
            workplaceID: marketID, phase: .toCoop, coopID: coop.id
        )
        engine.send(0, to: coop.position, purpose: .eggs, target: coop.id)
        let journey = try #require(engine.world.people[0].journey)
        let edge = try #require(engine.world.routeTimes(journey).steps.first)
        engine.world.people[0].journey?.remainingOnEdge = edge / 2
        let close = engine.world.minute
        engine.world.marketDays?[0].closeMinute = close

        let encoder = JSONEncoder()
        let restored = try JSONDecoder().decode(World.self, from: encoder.encode(engine.world))
        let replay = GameEngine(world: restored)
        for item in [engine, replay] {
            // The currently unreachable state is injected deliberately: until
            // closure is implemented, it must fail rather than lose property.
            item.releaseDepartingMarketSellers()
            #expect(item.world.failure == "Cannot preserve departing seller's market property.")
            #expect(item.world.people[0].journey?.purpose == .eggs)
            #expect(item.world.people[0].journey?.remainingOnEdge == edge / 2)
            #expect(item.world.people[0].carriedAmount == 2)
            #expect(item.world.allMarketOffers.first?.remaining == 3)
            #expect(item.world.allMarketOffers.first?.proceeds == 20)
        }
        encoder.outputFormatting = .sortedKeys
        #expect(try encoder.encode(engine.world) == encoder.encode(replay.world))
    }
}
