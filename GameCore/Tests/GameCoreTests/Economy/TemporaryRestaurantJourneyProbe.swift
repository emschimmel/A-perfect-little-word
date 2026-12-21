import Foundation
import Testing
@testable import GameCore

@Suite struct TemporaryRestaurantJourneyProbe {
    func fixture() throws -> GameEngine {
        var w = World(seed: 42)
        let restaurantID = w.nextID
        w.nextID += 1
        w.buildings.append(.init(id: restaurantID, name: "R", type: .restaurant,
                                 position: GridPoint(x: 4, y: 4)))
        w.people[0].skills = [SkillLevel(skill: .cooking, level: Balance.restaurantMinimumCookingLevel)]
        w.people[0].job = .init(kind: .restaurant, buildingID: restaurantID, skill: 10,
                               returnMinute: Balance.restaurantCloseMinute)
        for i in [1, 2, 3] { w.people[i].job = nil }
        w.houses[0].food = 250
        w.houses[0].foodInventory = FoodInventory(amounts: [.init(kind: .bread, quantity: 250)])
        w.houses[1].food = 0
        w.houses[1].foodInventory = FoodInventory(amounts: [])
        w.houses[1].budget = 300
        w.minute = 15 * 60
        let e = GameEngine(world: w)
        e.world.restaurantBreakfastPlan = .init(day: w.day, restaurantID: restaurantID,
            employeeIDs: [w.people[0].id],
            contributions: [.init(houseID: w.houses[0].id, amount: 250, carrierID: w.people[0].id)],
            bookings: [.init(houseID: w.houses[1].id, personIDs: [w.people[2].id, w.people[3].id])])
        return e
    }

    @Test func physicalTripsAndReload() throws {
        let e = try fixture()
        while e.world.minute < Balance.restaurantOpenMinute &&
                e.world.restaurantStocks?.first?.contributions.first?.phase != .toRestaurant {
            e.advance(minutes: 1)
        }
        #expect(e.world.restaurantStocks?.first?.contributions.first?.phase == .toRestaurant)
        #expect(e.world.people[0].journey != nil || e.world.people[0].residentBusTrip != nil)
        #expect(e.world.houses[0].food == 0)
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world)))
        for engine in [e, replay] {
            while engine.world.minute < Balance.dinnerMinute &&
                    engine.world.restaurantStocks?.first?.openedDay != engine.world.day {
                engine.advance(minutes: 1)
            }
            #expect(engine.world.restaurantStocks?.first?.contributions.first?.phase == .atRestaurant)
            #expect(engine.world.restaurantStocks?.first?.openedDay == engine.world.day)
            while engine.world.minute <= Balance.dinnerMinute &&
                    engine.world.restaurantBreakfastPlan?.bookings.first?.phase != .dining {
                engine.advance(minutes: 1)
            }
            #expect(engine.world.restaurantBreakfastPlan?.bookings.first?.phase == .dining)
            #expect(engine.world.people[2].position == GridPoint(x: 4, y: 4))
            engine.advance(minutes: Balance.restaurantDinnerDurationMinutes + 1)
            #expect(engine.world.restaurantBreakfastPlan?.bookings.first?.phase == .eaten)
            engine.advance(minutes: 100)
            #expect(engine.world.people[2].position == nil)
            #expect(engine.world.people[3].position == nil)
            #expect(engine.world.people[0].position == GridPoint(x: 4, y: 4))
            engine.advance(minutes: Balance.restaurantCloseMinute - engine.world.minute)
            #expect(engine.world.restaurantStocks?.first?.contributions.first?.phase == .toHome)
            #expect(engine.world.people[0].position != nil)
            engine.advance(minutes: 100)
            #expect(engine.world.people[0].position == nil)
            #expect(engine.world.restaurantStocks?.isEmpty == true)
            #expect(engine.world.houses[0].food == 50)
            #expect(engine.world.failure == nil)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        #expect(try encoder.encode(e.world) == encoder.encode(replay.world))
    }

    @Test func realBreakfastPlannerActivatesAtDeparture() throws {
        let e = try fixture()
        e.world.restaurantBreakfastPlan = nil
        e.planRestaurantBreakfast()
        #expect(e.world.restaurantBreakfastPlan != nil)
        #expect(e.world.restaurantStocks == nil || e.world.restaurantStocks?.isEmpty == true)
        while e.world.minute < Balance.restaurantOpenMinute &&
                e.world.restaurantStocks?.first?.contributions.first?.phase != .toRestaurant {
            e.advance(minutes: 1)
        }
        #expect(e.world.restaurantStocks?.first?.contributions.first?.phase == .toRestaurant)
        #expect(e.world.houses[0].food == 50)
    }

    @Test func guestBusReturnAfterDinnerSurvivesReload() throws {
        let e = GameEngine(seed: 42)
        var third = e.world.houses[0]
        third.id = e.world.nextID
        e.world.nextID += 1
        e.world.houses.append(third)
        let roads = [1, 51, 101].map { GridPoint(x: $0, y: 40) }
        for i in 0..<3 { e.world.houses[i].position = GridPoint(x: roads[i].x, y: 41) }
        e.world.buildings.removeAll()
        let restaurantID = e.world.nextID
        e.world.nextID += 1
        let restaurant = GridPoint(x: 1, y: 39)
        e.world.buildings.append(.init(id: restaurantID, name: "R", type: .restaurant, position: restaurant))
        e.world.roads = (0...101).map { GridPoint(x: $0, y: 40) }
        e.world.busService = .init(station: GridPoint(x: 0, y: 40),
            stationRoad: GridPoint(x: 0, y: 40),
            stops: zip(e.world.houses.prefix(3), roads).map {
                .init(buildingID: $0.0.id, road: $0.1, offsetX: 0, offsetY: 1)
            })
        e.world.people[2].homeID = third.id
        e.world.people[2].position = restaurant
        e.world.people[2].job = nil
        var booking = World.RestaurantBreakfastPlan.Booking(houseID: third.id, personIDs: [e.world.people[2].id])
        booking.phase = .eaten
        e.world.restaurantBreakfastPlan = .init(day: e.world.day, restaurantID: restaurantID,
            employeeIDs: [], contributions: [], bookings: [booking])
        e.world.minute = Balance.dinnerMinute + 1
        #expect(e.residentBusPlan(from: restaurant, to: e.world.houses[2].position) != nil)
        e.advance(minutes: 1)
        #expect(e.world.people[2].residentBusTrip != nil)
        while e.world.minute < Balance.minutesPerDay - 1 &&
                e.world.people[2].residentBusTrip?.phase != .riding {
            e.advance(minutes: 1)
        }
        #expect(e.world.people[2].residentBusTrip?.phase == .riding)
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world)))
        for engine in [e, replay] {
            while engine.world.minute < Balance.minutesPerDay - 1 && engine.world.people[2].position != nil {
                engine.advance(minutes: 1)
            }
            #expect(engine.world.people[2].position == nil)
            #expect(engine.world.people[2].residentBusTrip == nil)
            #expect(engine.world.failure == nil)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        #expect(try encoder.encode(e.world) == encoder.encode(replay.world))
    }
}
