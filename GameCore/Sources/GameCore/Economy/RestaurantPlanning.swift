extension GameEngine {
    /// D-724/D-725: coordinate at breakfast without moving food or people.
    /// Work must activate the plan and perform each physical journey.
    func planRestaurantBreakfast() {
        world.restaurantBreakfastPlan = nil
        guard !world.gameOver, world.failure == nil,
              !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) else { return }
        let restaurants = world.buildings.filter { $0.type == .restaurant }.sorted { $0.id < $1.id }
        // D-725: unclear choice, including multiple restaurants, means home.
        guard restaurants.count == 1, let restaurant = restaurants.first,
              !(world.restaurantStocks ?? []).contains(where: { $0.restaurantID == restaurant.id }) else { return }
        var employees = world.people.filter {
            !$0.isDead && $0.kind == .adult && $0.job?.kind == .restaurant &&
                $0.job?.buildingID == restaurant.id && $0.job?.finished == false &&
                skill($0, .cooking) >= Balance.restaurantMinimumCookingLevel
        }.sorted { $0.id < $1.id }
        let remainingSlots = max(0, Balance.workerCapacity(level: restaurant.level) - employees.count)
        let futureEmployees = afterSchoolRestaurantCandidates(for: restaurant, allowFutureSchoolJobs: true)
            .prefix(remainingSlots).map { world.people[$0] }
        employees.append(contentsOf: futureEmployees)
        guard !employees.isEmpty else { return }

        var candidates: [(booking: World.RestaurantBreakfastPlan.Booking, foodPerResident: Int,
                          travelMinutes: Double)] = []
        let employeeIDs = Set(employees.map(\.id))
        for house in world.houses.sorted(by: { $0.id < $1.id }) {
            let members = world.people.filter {
                !$0.isDead && $0.homeID == house.id && ($0.kind == .adult || $0.kind == .child)
            }
            // Restaurant employees eat free separately from their household.
            let diners = members.filter { !employeeIDs.contains($0.id) }.sorted { $0.id < $1.id }
            guard !diners.isEmpty,
                  diners.allSatisfy({ $0.journey == nil && $0.residentBusTrip == nil &&
                      ($0.position == nil || $0.position == house.position) }) else { continue }
            guard let travel = residentTravelMinutes(from: house.position, to: restaurant.position),
                  travel.isFinite, travel >= 0,
                  residentLatestDeparture(from: house.position, to: restaurant.position,
                      earliest: Balance.restaurantOpenMinute, by: Balance.dinnerMinute) != nil else { continue }
            let (price, overflow) = diners.count.multipliedReportingOverflow(by: Balance.restaurantMealPricePerPerson)
            guard !overflow, house.budget >= price else { continue }
            candidates.append((.init(houseID: house.id, personIDs: diners.map(\.id)),
                               house.food / max(1, members.count), travel))
        }
        candidates.sort {
            if $0.foodPerResident != $1.foodPerResident { return $0.foodPerResident < $1.foodPerResident }
            if $0.travelMinutes != $1.travelMinutes { return $0.travelMinutes < $1.travelMinutes }
            return $0.booking.houseID < $1.booking.houseID
        }
        let priorityGuests = Array(candidates.prefix(Balance.restaurantTables(level: restaurant.level)))
            .map(\.booking)
        guard !priorityGuests.isEmpty else { return }

        struct Donor {
            var houseID: ID
            var carrierID: ID
            var available: Int
            var food: FoodInventory
            var travelMinutes: Double
        }
        var donors: [Donor] = []
        for house in world.houses {
            let carriers = employees.filter { person in
                person.job?.kind == .restaurant &&
                person.homeID == house.id && person.journey == nil && person.residentBusTrip == nil &&
                    (person.position == nil || person.position == house.position)
            }.map(\.id).sorted()
            guard !carriers.isEmpty, let houseIndex = world.houses.firstIndex(where: { $0.id == house.id }),
                  let food = houseFoodInventory(at: houseIndex), food.isValid,
                  let travel = residentTravelMinutes(from: house.position, to: restaurant.position),
                  travel.isFinite, travel >= 0 else { continue }
            let credit = (world.foodWageCredits ?? []).first(where: { $0.houseID == house.id })?.amount ?? 0
            guard credit >= 0, house.food > credit else { continue }
            donors.append(.init(houseID: house.id, carrierID: carriers[0],
                                available: house.food - credit, food: food, travelMinutes: travel))
        }
        donors.sort {
            if $0.travelMinutes != $1.travelMinutes { return $0.travelMinutes < $1.travelMinutes }
            return $0.houseID < $1.houseID
        }
        guard !donors.isEmpty else { return }
        let transferableFood = donors.reduce(0) { total, donor in
            let limit = min(donor.available,
                            Balance.restaurantFoodPerHousehold * priorityGuests.count)
            let amount = (0...limit).reversed().first {
                donor.food.canTransferWholeItems($0)
            } ?? 0
            let (next, overflow) = total.addingReportingOverflow(amount)
            return overflow ? Int.max : next
        }
        let count = min(priorityGuests.count, transferableFood / Balance.restaurantFoodPerHousehold)
        let guests = Array(priorityGuests.prefix(count))
        guard count > 0,
              count <= 2 || world.restaurantTerracePosition(for: restaurant) != nil,
              count <= 4 || restaurant.level >= 20 else { return }
        let (required, overflow) = count.multipliedReportingOverflow(by: Balance.restaurantFoodPerHousehold)
        guard !overflow else { return }
        var needed = required
        var contributions: [RestaurantFoodContribution] = []
        for index in donors.indices where needed > 0 {
            let amount = (0...min(needed, donors[index].available)).reversed().first {
                donors[index].food.canTransferWholeItems($0)
            } ?? 0
            if amount > 0 {
                contributions.append(.init(houseID: donors[index].houseID, amount: amount,
                                            carrierID: donors[index].carrierID))
                needed -= amount
            }
        }
        guard needed == 0 else { return }
        let staged = GameEngine(projecting: world)
        let ids = employees.map(\.id).sorted()
        guard case .success = staged.reserveRestaurantFood(restaurantID: restaurant.id, employeeIDs: ids,
                tablesToSupply: count, contributions: contributions) else { return }
        world.restaurantBreakfastPlan = .init(day: world.day, restaurantID: restaurant.id,
            employeeIDs: ids, contributions: contributions, bookings: guests)
    }

    /// Work calls once, before the first planned carrier leaves home.
    func activateRestaurantBreakfastPlan() -> Result<Void, RestaurantStockError> {
        guard let plan = world.restaurantBreakfastPlan, plan.day == world.day else { return .failure(.unavailable) }
        guard plan.employeeIDs.allSatisfy({ id in world.people.contains {
            $0.id == id && !$0.isDead && $0.job?.kind == .restaurant &&
                $0.job?.buildingID == plan.restaurantID && $0.job?.finished == false
        } }) else { return .failure(.unavailable) }
        return reserveRestaurantFood(restaurantID: plan.restaurantID, employeeIDs: plan.employeeIDs,
            tablesToSupply: plan.bookings.count, contributions: plan.contributions)
    }
}
