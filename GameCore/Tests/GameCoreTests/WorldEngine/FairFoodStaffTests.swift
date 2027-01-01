import Testing
@testable import GameCore

struct FairFoodStaffTests {
    enum Commitment: CaseIterable { case finished, booking, stock, closedRestaurant }

    @Test(arguments: Commitment.allCases)
    func finishedRestaurantPlanDoesNotBlockFairStaff(commitment: Commitment) throws {
        var world = World(seed: 2)
        world.day = 3 * Balance.daysPerSeason + 1
        world.minute = Balance.dinnerEndMinute + 1
        addFairEligibleResidents(&world)
        let engine = GameEngine(world: world)
        let employee = engine.world.people[0].id
        let homeID = try #require(engine.world.people[0].homeID)
        let home = try #require(engine.world.houses.firstIndex { $0.id == homeID })
        engine.world.people[0].restaurantWorkedDay = world.day - 1
        engine.world.people[0].skills = [SkillLevel(skill: .cooking, level: 10)]
        engine.world.people[0].job = nil
        engine.world.people[0].position = nil
        engine.world.people[0].journey = nil
        engine.world.houses[home].dinner = .init(
            day: world.day, location: .diningRoom, servedPersonIDs: [employee])
        let restaurantID = engine.world.nextID
        engine.world.nextID += 1
        if commitment != .closedRestaurant {
            engine.world.buildings.append(.init(id: restaurantID, name: "R", type: .restaurant,
                                                position: GridPoint(x: 1000, y: 1000)))
        }
        engine.world.restaurantBreakfastPlan = .init(
            day: world.day, restaurantID: restaurantID, employeeIDs: [employee],
            contributions: [], bookings: commitment == .booking || commitment == .closedRestaurant
                ? [.init(houseID: homeID, personIDs: [employee], phase: .dining)]
                : [.init(houseID: homeID, personIDs: [employee], phase: .eaten)])
        if commitment == .stock {
            engine.world.restaurantStocks = [.init(
                day: world.day, restaurantID: restaurantID, employeeIDs: [employee],
                contributions: [.init(houseID: homeID,
                    food: FoodInventory(amounts: [.init(kind: .bread, quantity: 10)]),
                    carrierID: employee, phase: .reservedAtHome)])]
        }

        #expect(engine.setFairResidentSoloEnabled(true))
        engine.startFairRestaurantEmployees()
        #expect(engine.world.failure == nil)
        let staff = (engine.world.fairResidentTrips ?? []).contains {
            $0.adultID == employee && $0.staffSide != nil
        }
        #expect(staff == (commitment == .finished || commitment == .closedRestaurant))
    }
}
