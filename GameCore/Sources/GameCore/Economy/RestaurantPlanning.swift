extension GameEngine {
    private func householdWantsRestaurant(_ house: World.House) -> Bool {
        let readAdvertisement = world.newspaperIssue.map { issue in
            issue.publicationDay == world.day &&
                !(issue.restaurantAdvertisements ?? []).isEmpty &&
                world.people.contains { !$0.isDead && $0.homeID == house.id && $0.newspaperReadDay == world.day }
        } ?? false
        let recentRestaurantMoodBoost = world.hasActiveRestaurantMoodBoost(houseID: house.id) // D-828
        let chance = min(1.0, Balance.restaurantDiningChance *
            (readAdvertisement ? Balance.newspaperRestaurantChanceMultiplier : 1.0) *
            (recentRestaurantMoodBoost ? Balance.restaurantRecentMoodDiningMultiplier : 1.0))
        var rng = SplitMix64.derived(seed: world.seed ^ 0x5245_5354_4155_5241, world.day, Int(house.id))
        return rng.nextUnit() < chance
    }

    /// D-828: desire to build more restaurants (soft priority bonus).
    func restaurantBuildDesireScore() -> Int {
        let households = world.houses.filter { house in
            let members = world.people.filter { !$0.isDead && $0.homeID == house.id && ($0.kind == .adult || $0.kind == .child) }
            let diners = members.filter { person in
                !(person.job?.kind == .restaurant && person.job?.finished == false)
            }
            guard !diners.isEmpty else { return false }
            let (price, overflow) = diners.count.multipliedReportingOverflow(by: Balance.restaurantMealPricePerPerson)
            return !overflow && house.budget >= price
        }
        let recentHappyHouseholds = households.filter { world.hasActiveRestaurantMoodBoost(houseID: $0.id) }.count
        let restaurants = world.buildings.filter { $0.type == .restaurant }
        let capacity = restaurants.reduce(0) { $0 + Balance.restaurantTables(level: $1.level) }
        let demand = households.count
        var score = recentHappyHouseholds
        if restaurants.isEmpty && demand > 0 { score += demand }
        if !restaurants.isEmpty && demand > capacity { score += demand - capacity }
        // D-828: more not-happy residents => higher priority (soft bonus by % tiers).
        let living = world.people.filter { !$0.isDead && ($0.kind == .adult || $0.kind == .child) }
        if !living.isEmpty {
            let notHappy = living.filter {
                let mood = world.resolvedMood(for: $0)
                return mood == .angry || mood == .neutral
            }.count
            let percent = (notHappy * 100) / living.count
            let moodBonus: Int
            switch percent {
            case 60...: moodBonus = 3
            case 40...59: moodBonus = 2
            case 20...39: moodBonus = 1
            default: moodBonus = 0
            }
            score += moodBonus
        }
        return max(0, score)
    }

    /// D-750: coordinate affordable households, staff and food at breakfast.
    func planRestaurantBreakfast() {
        world.allRestaurantBreakfastPlans = []
        guard !world.gameOver, world.failure == nil,
              !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) else { return }
        let restaurants = world.buildings.filter { $0.type == .restaurant }.sorted { $0.id < $1.id }
        var staff: [ID: [World.Person]] = [:]
        var assigned = Set(world.people.filter {
            !$0.isDead && $0.job?.kind == .restaurant && $0.job?.finished == false
        }.map(\.id))
        for restaurant in restaurants {
            var employees = world.people.filter {
                !$0.isDead && $0.kind == .adult && $0.job?.kind == .restaurant &&
                    $0.job?.buildingID == restaurant.id && $0.job?.finished == false &&
                    skill($0, .cooking) >= Balance.restaurantMinimumCookingLevel
            }.sorted { $0.id < $1.id }
            let slots = max(0, Balance.workerCapacity(level: restaurant.level) - employees.count)
            let future = afterSchoolRestaurantCandidates(for: restaurant, allowFutureSchoolJobs: true)
                .map { world.people[$0] }.filter { !assigned.contains($0.id) }.prefix(slots)
            employees.append(contentsOf: future)
            assigned.formUnion(future.map(\.id))
            if !employees.isEmpty { staff[restaurant.id] = employees }
        }
        let employeeIDs = Set(staff.values.flatMap { $0.map(\.id) })
        let available = restaurants.filter { staff[$0.id] != nil }
        if available.count == 1, let restaurant = available.first, let employees = staff[restaurant.id] {
            if let plan = restaurantBreakfastPlan(for: restaurant, employees: employees,
                                                  employeeIDs: employeeIDs, houseIDs: nil) {
                world.allRestaurantBreakfastPlans = [plan]
            }
            return
        }
        struct Candidate {
            var houseID: ID
            var foodPerResident: Int
            var restaurants: [(id: ID, travel: Double)]
        }
        var candidates: [Candidate] = []
        for house in world.houses {
            guard householdWantsRestaurant(house) else { continue }
            let members = world.people.filter {
                !$0.isDead && $0.homeID == house.id && ($0.kind == .adult || $0.kind == .child)
            }
            let diners = members.filter { !employeeIDs.contains($0.id) }
            guard !diners.isEmpty, diners.allSatisfy({
                $0.journey == nil && $0.residentBusTrip == nil &&
                    ($0.position == nil || $0.position == house.position)
            }) else { continue }
            let (price, overflow) = diners.count.multipliedReportingOverflow(by: Balance.restaurantMealPricePerPerson)
            guard !overflow, house.budget >= price else { continue }
            let choices = available.compactMap { restaurant -> (id: ID, travel: Double)? in
                guard let travel = residentTravelMinutes(from: house.position, to: restaurant.position),
                      travel.isFinite, travel >= 0,
                      residentLatestDeparture(from: house.position, to: restaurant.position,
                          earliest: Balance.restaurantOpenMinute, by: Balance.dinnerMinute) != nil,
                      let employees = staff[restaurant.id],
                      restaurantBreakfastPlan(for: restaurant, employees: employees,
                          employeeIDs: employeeIDs, houseIDs: [house.id]) != nil
                else { return nil }
                return (restaurant.id, travel)
            }.sorted { ($0.travel, $0.id) < ($1.travel, $1.id) }
            guard !choices.isEmpty else { continue }
            candidates.append(.init(houseID: house.id, foodPerResident: house.food / max(1, members.count),
                                    restaurants: choices))
        }
        candidates.sort {
            if $0.foodPerResident != $1.foodPerResident { return $0.foodPerResident < $1.foodPerResident }
            if $0.restaurants[0].travel != $1.restaurants[0].travel {
                return $0.restaurants[0].travel < $1.restaurants[0].travel
            }
            return $0.houseID < $1.houseID
        }
        var selected: [ID: Set<ID>] = [:]
        var accepted: [World.RestaurantBreakfastPlan] = []
        for candidate in candidates {
            var best: (travel: Double, selection: [ID: Set<ID>], plans: [World.RestaurantBreakfastPlan])?
            var ambiguous = false
            for choice in candidate.restaurants {
                if let best, choice.travel > best.travel { break }
                var trial = selected
                trial[choice.id, default: []].insert(candidate.houseID)
                let staged = GameEngine(projecting: world)
                var plans: [World.RestaurantBreakfastPlan] = []
                var valid = true
                for restaurant in available {
                    guard let houses = trial[restaurant.id], !houses.isEmpty,
                          let employees = staff[restaurant.id] else { continue }
                    guard let plan = staged.restaurantBreakfastPlan(for: restaurant, employees: employees,
                        employeeIDs: employeeIDs, houseIDs: houses),
                          plan.bookings.count == houses.count,
                          case .success = staged.reserveRestaurantFood(restaurantID: restaurant.id,
                            employeeIDs: plan.employeeIDs, tablesToSupply: plan.bookings.count,
                            contributions: plan.contributions) else { valid = false; break }
                    plans.append(plan)
                }
                if valid {
                    if best != nil {
                        ambiguous = true
                        break
                    }
                    best = (choice.travel, trial, plans)
                }
            }
            if !ambiguous, let best {
                selected = best.selection
                accepted = best.plans
            }
        }
        world.allRestaurantBreakfastPlans = accepted
    }

    private func restaurantBreakfastPlan(for restaurant: World.Building, employees: [World.Person],
                                         employeeIDs: Set<ID>, houseIDs: Set<ID>?) -> World.RestaurantBreakfastPlan? {
        guard !(world.restaurantStocks ?? []).contains(where: { $0.restaurantID == restaurant.id }) else { return nil }
        var candidates: [(booking: World.RestaurantBreakfastPlan.Booking, foodPerResident: Int,
                          travelMinutes: Double)] = []
        for house in world.houses.sorted(by: { $0.id < $1.id }) {
            guard houseIDs?.contains(house.id) ?? true else { continue }
            guard householdWantsRestaurant(house) else { continue }
            let members = world.people.filter {
                !$0.isDead && $0.homeID == house.id && ($0.kind == .adult || $0.kind == .child)
            }
            let diners = members.filter { !employeeIDs.contains($0.id) }.sorted { $0.id < $1.id }
            guard !diners.isEmpty, diners.allSatisfy({ $0.journey == nil && $0.residentBusTrip == nil &&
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
        let priorityGuests = Array(candidates.prefix(Balance.restaurantTables(level: restaurant.level))).map(\.booking)
        guard !priorityGuests.isEmpty else { return nil }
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
                person.homeID == house.id && person.journey == nil && person.residentBusTrip == nil &&
                    (person.position == nil || person.position == house.position)
            }.map(\.id).sorted()
            guard !carriers.isEmpty, let houseIndex = world.houses.firstIndex(where: { $0.id == house.id }),
                  let food = houseFoodInventory(at: houseIndex), food.isValid,
                  let travel = residentTravelMinutes(from: house.position, to: restaurant.position),
                  travel.isFinite, travel >= 0 else { continue }
            let credit = (world.foodWageCredits ?? []).first(where: { $0.houseID == house.id })?.amount ?? 0
            guard credit >= 0, house.food > credit else { continue }
            donors.append(.init(houseID: house.id, carrierID: carriers[0], available: house.food - credit,
                                food: food, travelMinutes: travel))
        }
        donors.sort { ($0.travelMinutes, $0.houseID) < ($1.travelMinutes, $1.houseID) }
        let transferableFood = donors.reduce(0) { total, donor in
            let limit = min(donor.available, Balance.restaurantFoodPerHousehold * priorityGuests.count)
            let amount = (0...limit).reversed().first { donor.food.canTransferWholeItems($0) } ?? 0
            let (next, overflow) = total.addingReportingOverflow(amount)
            return overflow ? Int.max : next
        }
        let count = min(priorityGuests.count, transferableFood / Balance.restaurantFoodPerHousehold)
        guard count > 0, count <= 2 || world.restaurantTerracePosition(for: restaurant) != nil,
              count <= 4 || restaurant.level >= 20 else { return nil }
        let (required, overflow) = count.multipliedReportingOverflow(by: Balance.restaurantFoodPerHousehold)
        guard !overflow else { return nil }
        var needed = required
        var contributions: [RestaurantFoodContribution] = []
        for donor in donors where needed > 0 {
            let amount = (0...min(needed, donor.available)).reversed().first {
                donor.food.canTransferWholeItems($0)
            } ?? 0
            if amount > 0 {
                contributions.append(.init(houseID: donor.houseID, amount: amount, carrierID: donor.carrierID))
                needed -= amount
            }
        }
        guard needed == 0 else { return nil }
        let ids = employees.map(\.id).sorted()
        let staged = GameEngine(projecting: world)
        guard case .success = staged.reserveRestaurantFood(restaurantID: restaurant.id, employeeIDs: ids,
            tablesToSupply: count, contributions: contributions) else { return nil }
        return .init(day: world.day, restaurantID: restaurant.id, employeeIDs: ids,
                     contributions: contributions, bookings: Array(priorityGuests.prefix(count)))
    }

    func activateRestaurantBreakfastPlan(restaurantID: ID? = nil) -> Result<Void, RestaurantStockError> {
        guard let plan = world.allRestaurantBreakfastPlans.first(where: {
            $0.day == world.day && (restaurantID == nil || $0.restaurantID == restaurantID)
        }) else { return .failure(.unavailable) }
        guard plan.employeeIDs.allSatisfy({ id in world.people.contains {
            $0.id == id && !$0.isDead && $0.job?.kind == .restaurant &&
                $0.job?.buildingID == plan.restaurantID && $0.job?.finished == false
        } }) else { return .failure(.unavailable) }
        return reserveRestaurantFood(restaurantID: plan.restaurantID, employeeIDs: plan.employeeIDs,
            tablesToSupply: plan.bookings.count, contributions: plan.contributions)
    }
}
