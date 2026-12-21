/// Explicit integration hooks for D-724/D-725 (restaurants).
/// The caller coordinates staff, customers, travel and table occupancy.
struct RestaurantFoodContribution: Codable, Sendable {
    var houseID: ID
    var amount: Int
    // Chosen by breakfast coordination, not inferred from dictionary order.
    var carrierID: ID? = nil
}

enum RestaurantStockError: Error, Equatable {
    case gameOver, simulationFailed, unavailable, invalidPlan, insufficientFood
    case insufficientMoney, invalidStock, overflow, ambiguousFoodAllocation
}

extension GameEngine {
    /// Reserve explicitly coordinated stock atomically, retaining whole food
    /// items and their original household ownership. No planning is inferred.
    func reserveRestaurantFood(
        restaurantID: ID, employeeIDs: [ID], tablesToSupply: Int,
        contributions: [RestaurantFoodContribution]
    ) -> Result<Void, RestaurantStockError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard !WorldCalendar.isFeastDay(day: world.day),
              let building = world.buildings.first(where: { $0.id == restaurantID && $0.type == .restaurant }),
              !(world.restaurantStocks ?? []).contains(where: { $0.restaurantID == restaurantID }) else {
            return .failure(.unavailable)
        }
        // TODO(design): D-725 grants three tables at level 10, but its room
        // and terrace rules do not locate the third. This stock plan does not
        // assign or imply a physical table location.
        guard building.level >= Balance.starterLevel,
              building.level <= Balance.maximumProductionBuildingLevel,
              tablesToSupply > 0, tablesToSupply <= Balance.restaurantTables(level: building.level),
              !employeeIDs.isEmpty, Set(employeeIDs).count == employeeIDs.count,
              employeeIDs.count <= Balance.workerCapacity(level: building.level),
              !contributions.isEmpty,
              Set(contributions.map(\.houseID)).count == contributions.count,
              contributions.allSatisfy({ $0.amount > 0 }) else { return .failure(.invalidPlan) }
        guard !(world.restaurantStocks ?? []).contains(where: {
            !Set($0.employeeIDs).isDisjoint(with: employeeIDs)
        }) else { return .failure(.unavailable) }
        var employeeHomes = Set<ID>()
        for id in employeeIDs {
            guard let person = world.people.first(where: { $0.id == id }),
                  !person.isDead, person.kind == .adult,
                  skill(person, .cooking) >= Balance.restaurantMinimumCookingLevel,
                  let home = person.homeID, world.houses.contains(where: { $0.id == home }) else {
                return .failure(.invalidPlan)
            }
            employeeHomes.insert(home)
        }
        guard contributions.allSatisfy({ employeeHomes.contains($0.houseID) }) else {
            return .failure(.invalidPlan)
        }
        for contribution in contributions {
            guard let carrierID = contribution.carrierID, employeeIDs.contains(carrierID),
                  let person = world.people.first(where: { $0.id == carrierID }),
                  person.homeID == contribution.houseID, person.journey == nil,
                  person.residentBusTrip == nil,
                  let home = world.houses.first(where: { $0.id == contribution.houseID }),
                  person.position == nil || person.position == home.position else {
                return .failure(.invalidPlan)
            }
        }
        let (required, overflow) = tablesToSupply.multipliedReportingOverflow(by: Balance.restaurantFoodPerHousehold)
        guard !overflow else { return .failure(.overflow) }
        var total = 0
        for contribution in contributions {
            let (next, overflow) = total.addingReportingOverflow(contribution.amount)
            guard !overflow else { return .failure(.overflow) }
            total = next
        }
        guard total >= required else { return .failure(.insufficientFood) }

        let staged = GameEngine(projecting: world)
        var reserved: [World.RestaurantStock.Contribution] = []
        for contribution in contributions.sorted(by: { $0.houseID < $1.houseID }) {
            guard let index = staged.world.houses.firstIndex(where: { $0.id == contribution.houseID }) else {
                return .failure(.invalidPlan)
            }
            let credit = (staged.world.foodWageCredits ?? []).first(where: { $0.houseID == contribution.houseID })?.amount ?? 0
            guard credit >= 0, staged.world.houses[index].food >= credit,
                  contribution.amount <= staged.world.houses[index].food - credit,
                  let food = staged.consumeExactFood(contribution.amount, fromHouse: index) else {
                return .failure(.insufficientFood)
            }
            reserved.append(.init(houseID: contribution.houseID, food: food,
                                  carrierID: contribution.carrierID, phase: .reservedAtHome))
        }
        // Check the same whole-item allocation used by settlement for every
        // planned household before committing stock or food-composition RNG.
        var preview = reserved
        var previewRNG = staged.world.foodCompositionRNG ?? SplitMix64(seed: staged.world.seed ^ 0x464F_4F44_5459_5045)
        for _ in 0..<tablesToSupply {
            switch restaurantFoodAllocationAfterMeal(preview, using: &previewRNG) {
            case .success(let next): preview = next
            case .failure(let error): return .failure(error)
            }
        }
        var stocks = staged.world.restaurantStocks ?? []
        stocks.append(.init(day: world.day, restaurantID: restaurantID,
                            employeeIDs: employeeIDs.sorted(), contributions: reserved))
        staged.world.restaurantStocks = stocks.sorted { $0.restaurantID < $1.restaurantID }
        world = staged.world
        return .success(())
    }

    /// Atomically consume one household's 200 food and split its payment.
    /// The caller must establish the breakfast choice, a physical table and
    /// a one-hour stay. This hook verifies presence and settles only once.
    func settleRestaurantMeal(
        restaurantID: ID, houseID: ID, guestIDs: [ID], finishing: Bool = false
    ) -> Result<Void, RestaurantStockError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard var stocks = world.restaurantStocks,
              let stockIndex = stocks.firstIndex(where: { $0.restaurantID == restaurantID && $0.day == world.day }),
              world.buildings.contains(where: { $0.id == restaurantID && $0.type == .restaurant }),
              let buyer = world.houses.firstIndex(where: { $0.id == houseID }) else {
            return .failure(.unavailable)
        }
        let stock = stocks[stockIndex]
        guard !guestIDs.isEmpty, Set(guestIDs).count == guestIDs.count,
              !stock.employeeIDs.isEmpty,
              Set(stock.employeeIDs).count == stock.employeeIDs.count,
              Set(stock.contributions.map(\.houseID)).count == stock.contributions.count,
              stock.contributions.allSatisfy({ $0.food.isValid &&
                  $0.food.amounts.allSatisfy { $0.quantity % $0.kind.pointsPerItem == 0 } }) else {
            return .failure(.invalidStock)
        }
        guard let building = world.buildings.first(where: { $0.id == restaurantID && $0.type == .restaurant }) else {
            return .failure(.unavailable)
        }
        guard !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day),
              world.minute >= Balance.restaurantOpenMinute,
              (world.minute < Balance.restaurantCloseMinute ||
                  (finishing && world.minute == Balance.restaurantCloseMinute)),
              !(stock.servedHouseIDs ?? []).contains(houseID),
              guestIDs.allSatisfy({ id in
                  guard let person = world.people.first(where: { $0.id == id }) else { return false }
                  return !person.isDead && person.homeID == houseID &&
                      (person.kind == .adult || person.kind == .child) &&
                      person.position == building.position && person.journey == nil &&
                      person.residentBusTrip == nil &&
                      !(person.job?.kind == .restaurant && person.job?.finished == false)
              }) else { return .failure(.unavailable) }
        let presentEmployees = world.people.filter { person in
            !person.isDead && person.kind == .adult && person.job?.kind == .restaurant &&
                person.job?.buildingID == restaurantID && person.job?.finished == false &&
                person.position == building.position && person.journey == nil && person.residentBusTrip == nil
        }.map(\.id).sorted()
        guard !presentEmployees.isEmpty else { return .failure(.unavailable) }
        let (price, overflow) = guestIDs.count.multipliedReportingOverflow(by: Balance.restaurantMealPricePerPerson)
        guard !overflow else { return .failure(.overflow) }
        guard world.houses[buyer].budget >= price else { return .failure(.insufficientMoney) }

        let staged = GameEngine(projecting: world)
        staged.world.houses[buyer].budget -= price
        let share = price / presentEmployees.count
        let remainder = price % presentEmployees.count
        // User clarification: distribute indivisible coins deterministically.
        // Lowest worker IDs receive the remaining single coins.
        for (offset, id) in presentEmployees.enumerated() {
            guard let person = staged.world.people.first(where: { $0.id == id }),
                  !person.isDead, let home = person.homeID,
                  let index = staged.world.houses.firstIndex(where: { $0.id == home }) else {
                return .failure(.unavailable)
            }
            let amount = share + (offset < remainder ? 1 : 0)
            let (newBudget, overflow) = staged.world.houses[index].budget.addingReportingOverflow(amount)
            guard staged.world.houses[index].budget >= 0, !overflow else { return .failure(.overflow) }
            staged.world.houses[index].budget = newBudget
        }

        var rng = staged.world.foodCompositionRNG ?? SplitMix64(seed: staged.world.seed ^ 0x464F_4F44_5459_5045)
        let delivered = stock.contributions.filter { $0.phase == .atRestaurant }
        let updated: [World.RestaurantStock.Contribution]
        switch restaurantFoodAllocationAfterMeal(delivered, using: &rng) {
        case .success(let result): updated = result
        case .failure(let error): return .failure(error)
        }
        for contribution in updated {
            guard let index = stocks[stockIndex].contributions.firstIndex(where: { $0.houseID == contribution.houseID }) else {
                return .failure(.invalidStock)
            }
            stocks[stockIndex].contributions[index] = contribution
        }
        stocks[stockIndex].servedHouseIDs = ((stocks[stockIndex].servedHouseIDs ?? []) + [houseID]).sorted()
        staged.world.restaurantStocks = stocks
        staged.world.foodCompositionRNG = rng
        world = staged.world
        return .success(())
    }

    /// Simulate one exact 200-point meal without touching the world. The
    /// caller commits the returned inventory and RNG together, or neither.
    func restaurantFoodAfterMeal(
        _ contributions: [World.RestaurantStock.Contribution], using rng: inout SplitMix64
    ) -> [World.RestaurantStock.Contribution]? {
        try? restaurantFoodAllocationAfterMeal(contributions, using: &rng).get()
    }

    private func restaurantFoodAllocationAfterMeal(
        _ contributions: [World.RestaurantStock.Contribution], using rng: inout SplitMix64
    ) -> Result<[World.RestaurantStock.Contribution], RestaurantStockError> {
        guard contributions.allSatisfy({ $0.food.isValid &&
            $0.food.amounts.allSatisfy { $0.quantity % $0.kind.pointsPerItem == 0 } }),
              Set(contributions.map(\.houseID)).count == contributions.count else {
            return .failure(.invalidStock)
        }
        // TODO(design): how should consumption be shared between contributing
        // households when more than one whole-item allocation is possible?
        // Sort only for deterministic traversal and RNG use, never priority.
        let ordered = contributions.sorted { $0.houseID < $1.houseID }
        let required = Balance.restaurantFoodPerHousehold
        // Count distinct household-amount vectors, capped at two.
        var ways = Array(repeating: Array(repeating: 0, count: required + 1), count: ordered.count + 1)
        ways[ordered.count][0] = 1
        for index in ordered.indices.reversed() {
            for target in 0...required {
                for amount in 0...min(target, ordered[index].food.total)
                    where ordered[index].food.canTransferWholeItems(amount) {
                    ways[index][target] = min(2, ways[index][target] + ways[index + 1][target - amount])
                    if ways[index][target] == 2 { break }
                }
            }
        }
        guard ways[0][required] != 0 else { return .failure(.insufficientFood) }
        guard ways[0][required] == 1 else { return .failure(.ambiguousFoodAllocation) }
        var remaining = required
        var updated = ordered
        var nextRNG = rng
        for index in ordered.indices where remaining > 0 {
            guard let amount = (0...min(remaining, ordered[index].food.total)).first(where: {
                ordered[index].food.canTransferWholeItems($0) && ways[index + 1][remaining - $0] > 0
            }), updated[index].food.transferWholeItems(amount, using: &nextRNG) != nil else {
                return .failure(.invalidStock)
            }
            remaining -= amount
        }
        rng = nextRNG
        return .success(updated)
    }

    /// Cancel stock still reserved at home. Transported and legacy stock
    /// cannot be returned without a known physical location and carrier.
    func returnRestaurantFood(restaurantID: ID) -> Result<Void, RestaurantStockError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard var stocks = world.restaurantStocks,
              let stockIndex = stocks.firstIndex(where: { $0.restaurantID == restaurantID }) else {
            return .failure(.unavailable)
        }
        let staged = GameEngine(projecting: world)
        for contribution in stocks[stockIndex].contributions.sorted(by: { $0.houseID < $1.houseID }) {
            // A reservation still at home can be released without a journey.
            // Unknown old-save or transported stock needs an explicit Work
            // arrival hook; never teleport it back.
            guard contribution.phase == .reservedAtHome else { return .failure(.unavailable) }
            let delivered: Bool
            if let index = staged.world.houses.firstIndex(where: { $0.id == contribution.houseID }) {
                delivered = staged.addFood(contribution.food, toHouse: index)
            } else {
                delivered = staged.addFood(contribution.food)
            }
            guard delivered else {
                return .failure(.invalidStock)
            }
        }
        stocks.remove(at: stockIndex)
        staged.world.restaurantStocks = stocks
        world = staged.world
        return .success(())
    }

    /// D-331: call within the existing staged house-collapse transaction, before
    /// removing the house. Food still at restaurants belongs to that household.
    @discardableResult
    func transferCollapsingHouseRestaurantFood(_ houseID: ID) -> Bool {
        guard world.failure == nil else { return false }
        guard var stocks = world.restaurantStocks else { return true }
        let staged = GameEngine(projecting: world)
        for index in stocks.indices.sorted(by: { stocks[$0].restaurantID < stocks[$1].restaurantID }) {
            for contribution in stocks[index].contributions where contribution.houseID == houseID {
                guard contribution.food.isValid,
                      contribution.food.amounts.allSatisfy({ $0.quantity % $0.kind.pointsPerItem == 0 }),
                      staged.addFood(contribution.food) else {
                    world.simulationError = "Cannot transfer restaurant \(stocks[index].restaurantID) food from collapsing house \(houseID)."
                    return false
                }
            }
            stocks[index].contributions.removeAll { $0.houseID == houseID }
        }
        staged.world.restaurantStocks = stocks
        world = staged.world
        return true
    }
}
