import Foundation
import Testing
@testable import GameCore

@Suite struct QueenVisitTests {
    private func scheduledVisit() throws -> GameEngine {
        for seed in 0..<200 {
            let engine = GameEngine(seed: UInt64(seed))
            engine.world.minute = 9 * 60
            engine.advanceQueenVisit()
            if engine.world.queenVisitTrip?.phase == .openingBridge { return engine }
        }
        throw VisitFixtureError.noVisit
    }

    private enum VisitFixtureError: Error { case noVisit }

    @Test func visitTravelsToOccupiedHouseAndReturnsAfterStay() throws {
        let engine = try scheduledVisit()
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        let duration = try #require(engine.world.queenVisitTrip?.duration)
        #expect((30...60).contains(duration))
        var firstArrival: Int?
        var lastInside: Int?
        for minute in 541...1079 {
            for game in [engine, restored] {
                game.world.minute = minute
                game.advanceCastleBridge()
                game.advanceQueenVisit()
                game.advanceQueenCourt()
            }
            if engine.world.queenVisitTrip?.phase == .visiting {
                if firstArrival == nil { firstArrival = minute }
                lastInside = minute
                #expect(engine.snapshot.castle.queenTargetBuildingID == engine.world.queenVisitTrip?.buildingID)
            }
            if engine.world.queenVisitTrip?.phase == .done { break }
        }
        #expect(firstArrival != nil)
        #expect((lastInside ?? 0) - (firstArrival ?? 0) + 1 == duration)
        #expect(engine.world.queenVisitTrip?.phase == .done)
        #expect(engine.world.queenVisitTrip?.position == engine.world.main.position)
        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
        #expect(try encoder.encode(engine.world) == encoder.encode(restored.world))
    }

    @Test func emptyOnArrivalReturnsWithoutVisit() throws {
        let engine = try scheduledVisit()
        let id = try #require(engine.world.queenVisitTrip?.buildingID)
        for i in engine.world.people.indices where engine.world.people[i].homeID == id {
            engine.world.people[i].position = engine.world.main.position
        }
        for minute in 541...1079 {
            engine.world.minute = minute
            engine.advanceCastleBridge()
            engine.advanceQueenVisit()
            #expect(engine.world.queenVisitTrip?.phase != .visiting)
            if engine.world.queenVisitTrip?.phase == .done { break }
        }
        #expect(engine.world.queenVisitTrip?.phase == .done)
        #expect(engine.world.queenVisitTrip?.position == engine.world.main.position)
    }

    @Test func marketTripAtNineTakesPriority() {
        let engine = GameEngine(seed: 55)
        engine.world.minute = 9 * 60
        engine.world.queenMarketTrip = .init(day: engine.world.day, phase: .outbound, marketID: nil,
                                             position: engine.world.main.position)
        engine.advanceQueenVisit()
        #expect(engine.world.queenVisitTrip?.phase == .done)
        #expect(engine.world.queenMarketTrip?.phase == .outbound)
    }

    @Test func occupiedSchoolCanBeVisitedAndShownAsActualDestination() throws {
        let engine = GameEngine(seed: 55)
        let school = try #require(engine.world.buildings.first { $0.type == .school })
        for i in engine.world.people.indices { engine.world.people[i].position = engine.world.main.position }
        engine.world.people[0].position = school.position
        engine.world.people[0].job = .init(kind: .teacher, buildingID: school.id, skill: 1)
        engine.world.minute = 540
        var found = false
        for seed in 0..<200 {
            engine.world.rng = SplitMix64(seed: UInt64(seed))
            engine.world.queenVisitTrip = nil
            engine.world.castleBridge = .init()
            engine.advanceQueenVisit()
            if engine.world.queenVisitTrip?.phase == .openingBridge {
                found = true
                break
            }
        }
        #expect(found)
        #expect(engine.world.queenVisitTrip?.buildingID == school.id)
        for minute in 541...1079 {
            engine.world.minute = minute
            engine.advanceCastleBridge()
            engine.advanceQueenVisit()
            if engine.world.queenVisitTrip?.phase == .visiting { break }
        }
        #expect(engine.world.queenVisitTrip?.phase == .visiting)
        #expect(engine.snapshot.castle.queenTargetBuildingID == school.id)
        #expect(engine.snapshot.castle.queenPosition == nil)
    }

    @Test func occupiedChickenCoopIsAnEligibleWorkplace() throws {
        let engine = GameEngine(seed: 55)
        let coop = World.Building(id: 800, name: "Coop", type: .chickenCoop,
                                  position: try #require(engine.world.houses.first).position)
        engine.world.buildings.append(coop)
        for i in engine.world.people.indices { engine.world.people[i].position = engine.world.main.position }
        engine.world.people[0].position = coop.position
        engine.world.people[0].job = .init(kind: .errand, buildingID: coop.id, skill: 1)
        engine.world.minute = 540
        for seed in 0..<200 {
            engine.world.rng = SplitMix64(seed: UInt64(seed))
            engine.world.queenVisitTrip = nil
            engine.world.castleBridge = .init()
            engine.advanceQueenVisit()
            if engine.world.queenVisitTrip?.phase == .openingBridge { break }
        }
        #expect(engine.world.queenVisitTrip?.buildingID == coop.id)
    }

    @Test func visitYieldsToAlternativeMarketWhenSelectedMarketSellsOut() throws {
        let engine = GameEngine(seed: 55)
        let home = engine.world.main.position
        let house = try #require(engine.world.houses.first)
        let first = World.Building(id: 800, name: "First", type: .market, position: house.position)
        let second = World.Building(id: 801, name: "Second", type: .market, position: house.position)
        engine.world.buildings.append(contentsOf: [first, second])
        engine.world.minute = 600
        let outward = Int(ceil(try #require(engine.route(home, second.position)).minutes))
        let close = 601 + Balance.queenArrivalBeforeClose + outward + Balance.bridgeTransitionMinutes
        let offer = World.MarketOffer(sellerID: engine.world.people[0].id, houseID: house.id,
                                      resource: .wood, remaining: 1, price: 10)
        engine.world.marketDays = [
            .init(buildingID: first.id, closeMinute: close, offers: []),
            .init(buildingID: second.id, closeMinute: close, offers: [offer])
        ]
        engine.world.queenMarketTrip = .init(day: engine.world.day, phase: .planned,
                                             marketID: first.id, position: home)
        engine.world.queenVisitTrip = .init(day: engine.world.day, phase: .visiting, buildingID: house.id,
                                            position: house.position, duration: 60, visitEnd: 660)
        engine.advanceQueenVisit()
        #expect(engine.world.queenVisitTrip?.phase == .returning)
    }

    @Test func marketTravelReplansWhenBridgeMakesSelectedDepartureTooLate() throws {
        let engine = GameEngine(seed: 55)
        let home = engine.world.main.position
        let house = try #require(engine.world.houses.first)
        let first = World.Building(id: 800, name: "First", type: .market, position: house.position)
        let second = World.Building(id: 801, name: "Second", type: .market, position: house.position)
        engine.world.buildings.append(contentsOf: [first, second])
        engine.world.minute = 600
        let travel = Int(ceil(try #require(engine.route(home, first.position)).minutes))
        let close = 600 + Balance.queenArrivalBeforeClose + travel
        let offer = World.MarketOffer(sellerID: engine.world.people[0].id, houseID: house.id,
                                      resource: .wood, remaining: 1, price: 10)
        engine.world.marketDays = [
            .init(buildingID: first.id, closeMinute: close, offers: [offer]),
            .init(buildingID: second.id, closeMinute: close + 5, offers: [offer])
        ]
        engine.world.queenMarketTrip = .init(day: engine.world.day, phase: .planned,
                                             marketID: first.id, position: home)
        engine.advanceQueenMarketTravel()
        #expect(engine.world.queenMarketTrip?.marketID == second.id)
        #expect(engine.world.queenMarketTrip?.phase == .planned)
    }

    @Test func visitTurnsHomeAtFirstNodeAfterMarketDeadlineChangesMidEdge() throws {
        let engine = GameEngine(seed: 55)
        let home = engine.world.main.position
        let house = try #require(engine.world.houses.first {
            (engine.route(home, $0.position)?.points.count ?? 0) >= 3
        })
        let path = try #require(engine.route(home, house.position))
        let next = path.points[1]
        let market = World.Building(id: 801, name: "Market", type: .market, position: house.position)
        engine.world.buildings.append(market)
        engine.world.minute = 600
        let outward = Int(ceil(try #require(engine.route(home, market.position)).minutes))
        let deadline = engine.world.minute + 1 + Balance.bridgeTransitionMinutes
        let close = deadline + Balance.queenArrivalBeforeClose + outward + Balance.bridgeTransitionMinutes
        engine.world.marketDays = [.init(buildingID: market.id, closeMinute: close, offers: [
            .init(sellerID: engine.world.people[0].id, houseID: house.id, resource: .wood, remaining: 1, price: 10)
        ])]
        engine.world.queenMarketTrip = .init(day: engine.world.day, phase: .planned, marketID: market.id, position: home)
        var journey = World.Journey(purpose: .workplace, points: path.points)
        journey.remainingOnEdge = 0.1
        engine.world.queenVisitTrip = .init(day: engine.world.day, phase: .outbound, buildingID: house.id,
                                            position: home, journey: journey, duration: 30)
        engine.advanceQueenVisit()
        #expect(engine.world.queenVisitTrip?.phase == .returning)
        #expect(engine.world.queenVisitTrip?.position == next)
        #expect(engine.world.queenVisitTrip?.journey?.points.first == next)
    }
}
