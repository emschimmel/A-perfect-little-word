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
        let employees = world.people.filter {
            !$0.isDead && $0.kind == .adult && $0.job?.kind == .restaurant &&
                $0.job?.buildingID == restaurant.id && $0.job?.finished == false &&
                skill($0, .cooking) >= Balance.restaurantMinimumCookingLevel
        }.sorted { $0.id < $1.id }
        guard !employees.isEmpty else { return }

        var guests: [World.RestaurantBreakfastPlan.Booking] = []
        for house in world.houses.sorted(by: { $0.id < $1.id }) {
            // TODO(design): when should a household with food elect to dine out,
            // and which household has priority if places are scarce?
            guard house.food == 0 else { continue }
            let members = world.people.filter {
                !$0.isDead && $0.homeID == house.id && ($0.kind == .adult || $0.kind == .child)
            }
            // Restaurant employees eat free separately from their household.
            let employeeIDs = Set(employees.map(\.id))
            let diners = members.filter { !employeeIDs.contains($0.id) }.sorted { $0.id < $1.id }
            guard !diners.isEmpty,
                  diners.allSatisfy({ $0.journey == nil && $0.residentBusTrip == nil &&
                      ($0.position == nil || $0.position == house.position) }) else { continue }
            let (price, overflow) = diners.count.multipliedReportingOverflow(by: Balance.restaurantMealPricePerPerson)
            guard !overflow, house.budget >= price else { continue }
            guests.append(.init(houseID: house.id, personIDs: diners.map(\.id)))
        }
        // TODO(design): choose household priority when demand exceeds tables
        // or the food that employees can contribute. Do not select a subset.
        let count = guests.count
        guard count > 0, count <= Balance.restaurantTables(level: restaurant.level) else { return }
        // D-725: two tables per room. The current snapshot can identify the
        // ground floor and terrace, but not a further floor. Do not book a
        // subset when the level-10 third table or the fifth table has no
        // representable location.
        let beyondGroundFloor = guests.dropFirst().dropFirst()
        guard beyondGroundFloor.isEmpty || world.restaurantTerracePosition(for: restaurant) != nil,
              beyondGroundFloor.dropFirst().dropFirst().isEmpty else { return }

        struct Donor {
            var houseID: ID
            var carrierIDs: [ID]
            var available: Int
            var food: FoodInventory
        }
        var donors: [Donor] = []
        for house in world.houses.sorted(by: { $0.id < $1.id }) {
            let carriers = employees.filter { person in
                person.homeID == house.id && person.journey == nil && person.residentBusTrip == nil &&
                    (person.position == nil || person.position == house.position)
            }.map(\.id)
            guard !carriers.isEmpty, let houseIndex = world.houses.firstIndex(where: { $0.id == house.id }),
                  let food = houseFoodInventory(at: houseIndex), food.isValid else { continue }
            let credit = (world.foodWageCredits ?? []).first(where: { $0.houseID == house.id })?.amount ?? 0
            guard credit >= 0, house.food > credit else { continue }
            donors.append(.init(houseID: house.id, carrierIDs: carriers,
                                available: house.food - credit, food: food))
        }
        guard !donors.isEmpty else { return }
        let (required, overflow) = count.multipliedReportingOverflow(by: Balance.restaurantFoodPerHousehold)
        guard !overflow else { return }
        // Count exact whole-item contribution vectors, capped at two. A
        // unique vector needs no donor-priority rule; ambiguous ones must wait.
        // TODO(design): how should food contributions and carriers be chosen?
        var ways = Array(repeating: Array(repeating: 0, count: required + 1), count: donors.count + 1)
        ways[donors.count][0] = 1
        for index in donors.indices.reversed() {
            for target in 0...required {
                for amount in 0...min(target, donors[index].available)
                    where donors[index].food.canTransferWholeItems(amount) {
                    ways[index][target] = min(2, ways[index][target] + ways[index + 1][target - amount])
                    if ways[index][target] == 2 { break }
                }
            }
        }
        guard ways[0][required] == 1 else { return }
        var needed = required
        var contributions: [RestaurantFoodContribution] = []
        for index in donors.indices where needed > 0 {
            guard let amount = (0...min(needed, donors[index].available)).first(where: {
                donors[index].food.canTransferWholeItems($0) && ways[index + 1][needed - $0] > 0
            }) else { return }
            if amount > 0 {
                guard donors[index].carrierIDs.count == 1, let carrier = donors[index].carrierIDs.first else { return }
                contributions.append(.init(houseID: donors[index].houseID, amount: amount, carrierID: carrier))
                needed -= amount
            }
        }
        guard needed == 0 else { return }
        // TODO(design): with several meals and contributing households, the
        // per-meal consumption split is undecided even if the total is unique.
        guard count == 1 || contributions.count == 1 else { return }
        let staged = GameEngine(projecting: world)
        let ids = employees.map(\.id)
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
