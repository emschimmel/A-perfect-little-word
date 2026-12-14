import Foundation
import Testing
@testable import GameCore

@Suite struct VisitorOrderTests {
    private func interruptedWorld(kind: World.WorkKind) throws -> World {
        var world = World(seed: 42)
        world.minute = 600
        let home = try #require(world.houses.first { $0.id == world.people[0].homeID })
        let start = GridPoint(x: home.position.x + 1, y: home.position.y)
        world.people[0].position = start
        world.people[0].job = .init(kind: kind, buildingID: nil, skill: 10)
        return world
    }

    @Test func gatheringReturnSurvivesSaveAndDeliversOnlyOnArrival() throws {
        var world = try interruptedWorld(kind: .wood)
        let houseID = try #require(world.people[0].homeID)
        let before = try #require(world.houses.first { $0.id == houseID }?.wood)
        world.people[0].carriedResource = .wood
        world.people[0].carriedAmount = 10
        let engine = GameEngine(world: world)
        let random = engine.world.rng
        let id = engine.world.people[0].id
        guard case .success = engine.visitorSendResidentHome(residentID: id) else {
            Issue.record("Expected a supported home order")
            return
        }
        #expect(engine.world.minute == 600)
        #expect(engine.world.rng == random)
        #expect(engine.world.houses.first { $0.id == houseID }?.wood == before)
        #expect(engine.world.people[0].carriedAmount == 10)
        let view = try #require(engine.snapshot.workers.first { $0.id == id })
        #expect(view.destination == engine.world.houses.first { $0.id == houseID }?.position)
        #expect(!view.route.isEmpty)
        let data = try JSONEncoder().encode(engine.world)
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: data))
        engine.advance(minutes: 5)
        replay.advance(minutes: 5)
        #expect(engine.world.houses.first { $0.id == houseID }?.wood == before + 10)
        #expect(engine.world.people[0].carriedAmount == 0)
        #expect(engine.world.people[0].position == nil)
        #expect(engine.world.people[0].journey == nil)
        #expect(engine.world.people[0].visitorReturningHome == nil)
        #expect(try JSONEncoder.sorted.encode(engine.world) == JSONEncoder.sorted.encode(replay.world))
    }

    @Test func marketInterruptReleasesGoodsButKeepsProceedsUntilHome() throws {
        var world = try interruptedWorld(kind: .market)
        let house = try #require(world.houses.first { $0.id == world.people[0].homeID })
        let market = try #require(world.buildings.first { $0.type == .market })
        world.people[0].position = market.position
        world.people[0].job?.buildingID = market.id
        world.marketDays = [.init(buildingID: market.id, closeMinute: 900, offers: [
            .init(sellerID: world.people[0].id, houseID: house.id, resource: .wood,
                  remaining: 3, sold: 2, proceeds: 20, price: 10, stall: 0)
        ], queenArrival: nil, queenReturn: nil)]
        let engine = GameEngine(world: world)
        let before = try JSONEncoder.sorted.encode(engine.world)
        let preview = try engine.visitorSendResidentHomePreview(residentID: world.people[0].id).get()
        #expect(preview.releasedMarketOffers == 1)
        #expect(try JSONEncoder.sorted.encode(engine.world) == before)
        guard case .success = engine.visitorSendResidentHome(residentID: world.people[0].id) else {
            Issue.record("Expected a supported market interruption")
            return
        }
        #expect(engine.world.people[0].carriedUpgradeWood == 3)
        #expect(engine.world.allMarketOffers.first?.remaining == 0)
        #expect(engine.world.allMarketOffers.first?.proceeds == 20)
        #expect(engine.world.houses.first { $0.id == house.id }?.budget == house.budget)
        let trip = try #require(engine.route(market.position, house.position))
        engine.advance(minutes: Int(ceil(trip.minutes)) + 1)
        #expect(engine.world.houses.first { $0.id == house.id }?.wood == house.wood + 3)
        #expect(engine.world.houses.first { $0.id == house.id }?.budget == house.budget + 20)
        #expect(engine.world.allMarketOffers.first?.proceeds == 0)
    }

    @Test func farmInterruptionLeavesAccumulatedFoodAtFarm() throws {
        var world = try interruptedWorld(kind: .farm)
        let location = try #require(world.people[0].position)
        world.buildings.append(.init(id: world.nextID, name: "Farm", type: .farmPlants,
                                     position: location, farmStock: 7))
        world.people[0].job?.buildingID = world.nextID
        world.nextID += 1
        let engine = GameEngine(world: world)
        guard case .success = engine.visitorSendResidentHome(residentID: world.people[0].id) else {
            Issue.record("Expected a supported farm interruption")
            return
        }
        engine.advance(minutes: 5)
        #expect(engine.world.buildings.first { $0.type == .farmPlants }?.farmStock == 7)
        #expect(engine.world.people[0].carriedAmount == 0)
    }

    @Test func midEdgeTurnPreservesDistanceAlreadyTravelled() throws {
        var world = try interruptedWorld(kind: .wood)
        let start = try #require(world.people[0].position)
        let next = GridPoint(x: start.x + 1, y: start.y)
        world.people[0].journey = .init(purpose: .target, points: [start, next], remainingOnEdge: 0.75)
        let engine = GameEngine(world: world)
        let duration = try #require(engine.world.routeTimes(engine.world.people[0].journey).steps.first)
        guard case .success = engine.visitorSendResidentHome(residentID: world.people[0].id) else {
            Issue.record("Expected a supported mid-edge interruption")
            return
        }
        let journey = try #require(engine.world.people[0].journey)
        #expect(journey.points.prefix(2) == [next, start])
        #expect(abs(journey.remainingOnEdge - (duration - 0.75)) < 0.00001)
    }

    @Test func unsupportedAndInvalidOrdersAreAtomic() throws {
        var world = try interruptedWorld(kind: .craftWood)
        world.people[0].job?.reservedCraftInput = 10
        let engine = GameEngine(world: world)
        let before = try JSONEncoder.sorted.encode(engine.world)
        if case .failure(let error) = engine.visitorSendResidentHome(residentID: -1) {
            #expect(error == .residentNotFound)
        } else { Issue.record("Expected an unknown resident error") }
        if case .failure(let error) = engine.visitorSendResidentHome(residentID: world.people[0].id) {
            #expect(error == .unsupportedActivity)
        } else { Issue.record("Expected an unsupported activity error") }
        #expect(try JSONEncoder.sorted.encode(engine.world) == before)
    }

    @Test func unrepresentableMarketReleaseRollsBackAtomically() throws {
        var world = try interruptedWorld(kind: .market)
        let houseID = try #require(world.people[0].homeID)
        let market = try #require(world.buildings.first { $0.type == .market })
        world.people[0].position = market.position
        world.people[0].job?.buildingID = market.id
        world.people[0].carriedResource = .wood
        world.people[0].carriedAmount = 1
        world.marketDays = [.init(buildingID: market.id, closeMinute: 900, offers: [
            .init(sellerID: world.people[0].id, houseID: houseID, resource: .food,
                  remaining: 3, proceeds: 20, price: 10, stall: 0)
        ], queenArrival: nil, queenReturn: nil)]
        let engine = GameEngine(world: world)
        let before = try JSONEncoder.sorted.encode(engine.world)
        if case .failure(let error) = engine.visitorSendResidentHomePreview(residentID: world.people[0].id) {
            #expect(error == .interruptionFailed)
        } else { Issue.record("Expected preview to report the interruption failure") }
        #expect(try JSONEncoder.sorted.encode(engine.world) == before)
        if case .failure(let error) = engine.visitorSendResidentHome(residentID: world.people[0].id) {
            #expect(error == .interruptionFailed)
        } else { Issue.record("Expected an atomic interruption failure") }
        #expect(try JSONEncoder.sorted.encode(engine.world) == before)
    }

    @Test func delayedArrivalAfterDinnerIsExcusedAndEatsOnce() throws {
        var world = try interruptedWorld(kind: .wood)
        world.minute = Balance.dinnerMinute - 1
        world.people[0].slipDelayUntil = (world.day - 1) * Balance.minutesPerDay + Balance.dinnerMinute + 5
        let houseID = try #require(world.people[0].homeID)
        let engine = GameEngine(world: world)
        let id = engine.world.people[0].id
        let before = try JSONEncoder.sorted.encode(engine.world)
        let preview = try engine.visitorSendResidentHomePreview(residentID: id).get()
        #expect(try JSONEncoder.sorted.encode(engine.world) == before)
        #expect(preview.arrivesAfterDinner)
        #expect(preview.estimatedArrivalMinute > Balance.dinnerMinute)
        let applied = try engine.visitorSendResidentHome(residentID: id).get()
        #expect(applied == preview)
        let foodBefore = try #require(engine.world.houses.first { $0.id == houseID }?.food)
        let residents = engine.world.people.filter { $0.homeID == houseID && !$0.isDead }
        let portion = engine.world.people[0].kind == .adult
            ? Balance.adultFoodPerDay / Balance.mealsPerDay : Balance.childDinnerFood
        engine.advance(minutes: 120)
        let person = try #require(engine.world.people.first { $0.id == id })
        #expect(person.position == nil)
        #expect(person.missedMeals == 0)
        #expect(person.visitorDeferredDinnerDay == nil)
        #expect(!person.isDead)
        let others = residents.filter { $0.id != id }.reduce(0) {
            $0 + ($1.kind == .adult ? Balance.adultFoodPerDay / Balance.mealsPerDay : Balance.childDinnerFood)
        }
        // Exactly one dinner for the late resident plus the others' dinners.
        let foodAfter = try #require(engine.world.houses.first { $0.id == houseID }?.food)
        #expect(foodAfter == foodBefore - portion - others)
    }

    @Test func ordersOutsideTheWindowOrAfterGameOverAreRefused() throws {
        var world = try interruptedWorld(kind: .wood)
        world.minute = Balance.dinnerMinute
        var engine = GameEngine(world: world)
        let id = world.people[0].id
        if case .failure(let error) = engine.visitorSendResidentHomePreview(residentID: id) {
            #expect(error == .outsideSupportedTime)
            #expect(error.reasonKey == "visitorOrder.outsideSupportedTime")
        } else { Issue.record("Expected a time window failure") }
        world.minute = 600
        world.people[0].isDead = true
        engine = GameEngine(world: world)
        if case .failure(let error) = engine.visitorSendResidentHome(residentID: id) {
            #expect(error == .residentDead)
        } else { Issue.record("Expected a dead resident failure") }
        world.people[0].isDead = false
        world.gameOver = true
        engine = GameEngine(world: world)
        if case .failure(let error) = engine.visitorSendResidentHome(residentID: id) {
            #expect(error == .gameOver)
        } else { Issue.record("Expected a game over failure") }
    }
}

private extension JSONEncoder {
    static var sorted: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }
}
