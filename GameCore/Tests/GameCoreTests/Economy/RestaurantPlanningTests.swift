import Testing
@testable import GameCore

@Suite struct RestaurantPlanningTests {
    @Test func scarceFoodWithMultipleEmployeesPrioritizesHungryHouseholdAndChoosesCarriers() throws {
        var world = World(seed: 83)
        let restaurantID = world.nextID
        let restaurantPosition = GridPoint(x: 12, y: 10)
        world.buildings.append(.init(id: restaurantID, name: "R", type: .restaurant,
                                     position: restaurantPosition, level: 10))
        world.nextID += 1
        let employees = [world.people[0], world.people[2]]
        for person in employees {
            let index = try #require(world.people.firstIndex { $0.id == person.id })
            world.people[index].skills = [SkillLevel(skill: .cooking, level: 10)]
            world.people[index].job = .init(kind: .restaurant, buildingID: restaurantID, skill: 10)
        }
        for index in world.houses.indices {
            let amount = index == 0 ? 80 : 250
            world.houses[index].food = amount
            world.houses[index].foodInventory =
                FoodInventory(amounts: [.init(kind: .bread, quantity: amount)])
            world.houses[index].budget = 500
        }
        let homeFoodBefore = world.houses.map(\.food)
        let engine = GameEngine(world: world)
        #expect(engine.world.people.filter {
            $0.job?.kind == .restaurant && $0.job?.buildingID == restaurantID
        }.count == 2)
        #expect(engine.world.houses.allSatisfy {
            engine.residentTravelMinutes(from: $0.position, to: restaurantPosition) != nil &&
                engine.residentLatestDeparture(from: $0.position, to: restaurantPosition,
                    earliest: Balance.restaurantOpenMinute, by: Balance.dinnerMinute) != nil
        })
        engine.planRestaurantBreakfast()

        let plan = try #require(engine.world.restaurantBreakfastPlan)
        #expect(plan.bookings.count == 1)
        #expect(plan.bookings[0].houseID == world.houses[0].id)
        #expect(plan.bookings[0].personIDs == [world.people[1].id])
        #expect(plan.contributions.reduce(0) { $0 + $1.amount } == Balance.restaurantFoodPerHousehold)
        #expect(Set(plan.contributions.compactMap(\.carrierID)) == Set(employees.map(\.id)))
        #expect(plan.contributions.allSatisfy { contribution in
            guard let carrierID = contribution.carrierID,
                  let person = world.people.first(where: { $0.id == carrierID }) else { return false }
            return person.homeID == contribution.houseID
        })
        #expect(engine.world.houses.map(\.food) == homeFoodBefore)
    }
}
