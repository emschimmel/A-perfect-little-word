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

    @Test func legacyActiveVisitKeepsItsWalkingProgressAndRemainingStay() throws {
        let engine = GameEngine(seed: 55)
        let house = try #require(engine.world.houses.first)
        let route = try #require(engine.route(engine.world.main.position, house.position))
        #expect(route.points.count > 2)
        engine.world.minute = 550
        engine.world.queenVisitTrip = .init(
            day: engine.world.day,
            phase: .outbound,
            buildingID: house.id,
            position: route.points[1],
            journey: .init(purpose: .workplace, points: route.points,
                           next: 2, remainingOnEdge: 0.4),
            duration: 45,
            visitEnd: 590
        )

        var saved = try #require(JSONSerialization.jsonObject(
            with: JSONEncoder().encode(engine.world)) as? [String: Any])
        var savedVisit = try #require(saved["queenVisitTrip"] as? [String: Any])
        savedVisit.removeValue(forKey: "returnJourney")
        savedVisit.removeValue(forKey: "usesCarriage")
        saved["queenVisitTrip"] = savedVisit
        saved.removeValue(forKey: "castleStable")

        let legacy = try JSONDecoder().decode(
            World.self, from: JSONSerialization.data(withJSONObject: saved))
        let restored = GameEngine(world: legacy)
        let trip = try #require(restored.world.queenVisitTrip)
        #expect(trip.buildingID == house.id)
        #expect(trip.phase == .outbound)
        #expect(trip.usesCarriage == nil)
        #expect(trip.position == route.points[1])
        #expect(trip.journey?.points == route.points)
        #expect(trip.journey?.next == 2)
        #expect(trip.journey?.remainingOnEdge == 0.4)
        #expect(trip.visitEnd == 590)
        #expect(restored.snapshot.castle.carriagePosition == restored.world.main.position)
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

    @Test func nineOClockVisitRollUsesSavedRandomnessOnlyOnce() throws {
        for seed in 0..<32 {
            let engine = GameEngine(seed: 55)
            engine.world.minute = 9 * 60 - 1
            engine.world.rng = SplitMix64(seed: UInt64(seed))
            var expected = engine.world.rng
            let shouldVisit = expected.nextUnit() < 0.5
            let restored = GameEngine(world: try JSONDecoder().decode(
                World.self, from: JSONEncoder().encode(engine.world)))

            for game in [engine, restored] {
                game.advanceQueenVisit()
                #expect(game.world.queenVisitTrip == nil)
                game.world.minute = 9 * 60
                game.advanceQueenVisit()
                #expect((game.world.queenVisitTrip?.phase == .openingBridge) == shouldVisit)
                let trip = try #require(game.world.queenVisitTrip)
                let rng = game.world.rng
                game.advanceQueenVisit()
                #expect(game.world.queenVisitTrip?.buildingID == trip.buildingID)
                #expect(game.world.rng == rng)
            }
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            #expect(try encoder.encode(engine.world) == encoder.encode(restored.world))
        }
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

    @Test(arguments: [BuildingType.farmPlants, .farmAnimals])
    func occupiedFarmsAreEligibleWorkplaces(type: BuildingType) throws {
        let engine = GameEngine(seed: 55)
        let house = try #require(engine.world.houses.first)
        let farm = World.Building(id: 800, name: "Farm", type: type, position: house.position)
        engine.world.buildings.append(farm)
        for i in engine.world.people.indices { engine.world.people[i].position = engine.world.main.position }
        engine.world.people[0].position = farm.position
        engine.world.people[0].job = .init(kind: .farm, buildingID: farm.id, skill: 1)
        engine.world.minute = 540
        for seed in 0..<200 {
            engine.world.rng = SplitMix64(seed: UInt64(seed))
            engine.world.queenVisitTrip = nil
            engine.world.castleBridge = .init()
            engine.advanceQueenVisit()
            if engine.world.queenVisitTrip?.phase == .openingBridge { break }
        }
        #expect(engine.world.queenVisitTrip?.buildingID == farm.id)
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for minute in 541...1079 {
            for game in [engine, replay] {
                game.world.minute = minute
                game.advanceCastleBridge()
                game.advanceQueenVisit()
            }
            if engine.world.queenVisitTrip?.phase == .visiting { break }
        }
        #expect(engine.world.queenVisitTrip?.phase == .visiting)
        #expect(engine.snapshot.castle.queenTargetBuildingID == farm.id)
        #expect(replay.world.queenVisitTrip?.phase == .visiting)
        #expect(replay.world.rng == engine.world.rng)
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

    @Test func visitTurnsHomeAtFirstNodeWhereMarketDeadlineRequiresIt() throws {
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
        let returnJourney = try #require(engine.world.queenVisitTrip?.journey)
        #expect(returnJourney.points.first == path.points[2])
        #expect(returnJourney.points[returnJourney.next - 1] == next)
    }

    @Test func laterMarketClosingReopensInitiallyImpossibleTripAndInterruptsVisit() throws {
        let engine = GameEngine(seed: 55)
        let home = engine.world.main.position
        let house = try #require(engine.world.houses.first)
        let market = World.Building(id: 801, name: "Market", type: .market, position: house.position)
        engine.world.buildings.append(market)
        engine.migrateBusService()
        let outward = Int(ceil(try #require(engine.route(home, market.position)).minutes))
        let back = Int(ceil(try #require(engine.route(house.position, home)).minutes))
        engine.world.minute = 600
        engine.world.marketDays = [.init(buildingID: market.id, closeMinute: 600, offers: [
            .init(sellerID: engine.world.people[0].id, houseID: house.id, resource: .wood, remaining: 1, price: 10)
        ])]
        engine.world.queenMarketTrip = .init(day: engine.world.day, phase: .done, marketID: nil, position: home)
        engine.world.queenVisitTrip = .init(day: engine.world.day, phase: .visiting, buildingID: house.id,
                                            position: house.position, duration: 60, visitEnd: 660)
        engine.advanceQueenVisit()
        #expect(engine.world.queenMarketTrip?.phase == .done)
        #expect(engine.world.queenVisitTrip?.phase == .visiting)

        let deadline = 600 + back + Balance.bridgeTransitionMinutes
        engine.world.marketDays?[0].closeMinute = deadline + Balance.queenArrivalBeforeClose +
            outward + Balance.bridgeTransitionMinutes
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for game in [engine, restored] { game.advanceQueenVisit() }
        #expect(engine.world.queenMarketTrip?.phase == .planned)
        #expect(engine.world.queenMarketTrip?.marketID == market.id)
        #expect(engine.world.queenVisitTrip?.phase == .returning)
        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
        #expect(try encoder.encode(engine.world) == encoder.encode(restored.world))
    }

    @Test func completedMarketIsNotReplannedAfterClosingChanges() throws {
        let engine = GameEngine(seed: 55)
        let house = try #require(engine.world.houses.first)
        let market = World.Building(id: 801, name: "Market", type: .market, position: house.position)
        engine.world.buildings.append(market)
        engine.world.minute = 600
        engine.world.marketDays = [.init(buildingID: market.id, closeMinute: 900, offers: [
            .init(sellerID: engine.world.people[0].id, houseID: house.id, resource: .wood, remaining: 1, price: 10)
        ])]
        engine.world.queenMarketTrip = .init(day: engine.world.day, phase: .done, marketID: nil,
                                             position: engine.world.main.position, visited: [market.id])
        let rng = engine.world.rng
        engine.advanceQueenMarketTravel()
        #expect(engine.world.queenMarketTrip?.phase == .done)
        #expect(engine.world.rng == rng)
    }

    @Test func delayedClosingRetriggersBridgeForReplannedMarketTrip() throws {
        let engine = GameEngine(seed: 55)
        let house = try #require(engine.world.houses.first)
        let home = engine.world.main.position
        let market = World.Building(id: 801, name: "Market", type: .market, position: house.position)
        engine.world.buildings.append(market)
        engine.migrateBusService()
        let travel = Int(ceil(try #require(engine.route(home, market.position)).minutes))
        let departure = 600 + Balance.bridgeTransitionMinutes
        engine.world.minute = 600
        engine.world.marketDays = [.init(buildingID: market.id,
                                         closeMinute: departure + Balance.queenArrivalBeforeClose + travel,
                                         offers: [.init(sellerID: engine.world.people[0].id, houseID: house.id,
                                                        resource: .wood, remaining: 1, price: 10)])]
        engine.world.queenMarketTrip = .init(day: engine.world.day, phase: .planned,
                                             marketID: market.id, position: home)
        engine.advanceQueenMarketTravel()
        #expect(engine.world.castleBridge.state == .opening)
        #expect(engine.world.queenMarketTrip?.bridgeRequested == true)

        let newDeparture = departure + Balance.bridgeOpenMinutes + 5
        engine.world.marketDays?[0].closeMinute = newDeparture + Balance.queenArrivalBeforeClose + travel
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for minute in 601...newDeparture {
            for game in [engine, restored] {
                game.world.minute = minute
                game.advanceCastleBridge()
                game.advanceQueenMarketTravel()
            }
        }
        #expect(engine.world.queenMarketTrip?.phase == .outbound)
        #expect(engine.world.castleBridge.state == .open)
        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
        #expect(try encoder.encode(engine.world) == encoder.encode(restored.world))
    }

    @Test func nextMarketIsClosestReachableUnvisitedMarket() throws {
        let engine = GameEngine(seed: 55)
        let house = try #require(engine.world.houses.first)
        let positions = engine.world.buildings.map(\.position).filter { $0 != house.position }
        let reachable = positions.compactMap { point -> (GridPoint, Double)? in
            guard let route = engine.route(house.position, point),
                  engine.route(point, engine.world.main.position) != nil else { return nil }
            return (point, route.minutes)
        }.sorted { $0.1 < $1.1 }
        #expect(reachable.count >= 3)
        guard reachable.count >= 3 else { return }
        let first = World.Building(id: 800, name: "First", type: .market, position: house.position)
        let alreadyVisited = World.Building(id: 801, name: "Visited", type: .market, position: reachable[0].0)
        let closest = World.Building(id: 802, name: "Closest", type: .market, position: reachable[1].0)
        let farther = World.Building(id: 803, name: "Farther", type: .market, position: reachable[2].0)
        engine.world.buildings.append(contentsOf: [first, alreadyVisited, closest, farther])
        engine.world.minute = 650
        let offer = World.MarketOffer(sellerID: engine.world.people[0].id, houseID: house.id,
                                      resource: .wood, remaining: 1, price: 10)
        engine.world.marketDays = [first, alreadyVisited, closest, farther].map {
            .init(buildingID: $0.id, closeMinute: 800, offers: [offer], queenShoppingDone: $0.id == first.id)
        }
        engine.world.queenMarketTrip = .init(day: engine.world.day, phase: .waiting, marketID: first.id,
                                             position: first.position, visited: [first.id, alreadyVisited.id])
        engine.finishQueenMarketMinute()
        #expect(engine.world.queenMarketTrip?.phase == .outbound)
        #expect(engine.world.queenMarketTrip?.marketID == closest.id)
    }

    @Test func visitRollCoversBothOutcomesWithBoundedDurationAndVariedDestinations() {
        var visits = 0, skips = 0
        var destinations = Set<ID>()
        for seed in 0..<300 {
            let engine = GameEngine(seed: UInt64(seed))
            engine.world.minute = 9 * 60
            engine.advanceQueenVisit()
            guard let trip = engine.world.queenVisitTrip else { continue }
            if trip.phase == .openingBridge {
                visits += 1
                destinations.insert(trip.buildingID ?? -1)
                #expect((30...60).contains(trip.duration))
            } else {
                skips += 1
                #expect(trip.phase == .done && trip.buildingID == nil)
            }
        }
        #expect(visits > 100 && skips > 100)
        #expect(destinations.count > 1)
    }

    @Test func atMostOneVisitAttemptPerDayEvenAfterItEnds() throws {
        let engine = try scheduledVisit()
        for minute in 541...1079 {
            engine.world.minute = minute
            engine.advanceCastleBridge()
            engine.advanceQueenVisit()
        }
        #expect(engine.world.queenVisitTrip?.phase == .done)
        let rng = engine.world.rng
        engine.world.minute = 9 * 60
        engine.advanceQueenVisit()
        #expect(engine.world.queenVisitTrip?.phase == .done)
        #expect(engine.world.rng == rng)
    }
}
