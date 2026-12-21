/// Explicit integration hooks for D-724/D-725 (restaurants).
/// The caller coordinates staff, customers, travel and table occupancy.
struct RestaurantFoodContribution {
    var houseID: ID
    var amount: Int
}

enum RestaurantStockError: Error, Equatable {
    case gameOver, simulationFailed, unavailable, invalidPlan, insufficientFood
    case insufficientMoney, invalidStock, overflow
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
            reserved.append(.init(houseID: contribution.houseID, food: food))
        }
        // Check the same whole-item allocation used by settlement for every
        // planned household before committing stock or food-composition RNG.
        var preview = reserved
        var previewRNG = staged.world.foodCompositionRNG ?? SplitMix64(seed: staged.world.seed ^ 0x464F_4F44_5459_5045)
        for _ in 0..<tablesToSupply {
            guard let next = restaurantFoodAfterMeal(preview, using: &previewRNG) else {
                return .failure(.insufficientFood)
            }
            preview = next
        }
        var stocks = staged.world.restaurantStocks ?? []
        stocks.append(.init(day: world.day, restaurantID: restaurantID,
                            employeeIDs: employeeIDs.sorted(), contributions: reserved))
        staged.world.restaurantStocks = stocks.sorted { $0.restaurantID < $1.restaurantID }
        world = staged.world
        return .success(())
    }

    /// Atomically consume one household's 200 food and split its payment.
    /// Caller must first establish actual presence, choice, operating hours,
    /// available table and the number of paying household members.
    func settleRestaurantMeal(
        restaurantID: ID, houseID: ID, personCount: Int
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
        guard personCount > 0, !stock.employeeIDs.isEmpty,
              Set(stock.employeeIDs).count == stock.employeeIDs.count,
              Set(stock.contributions.map(\.houseID)).count == stock.contributions.count,
              stock.contributions.allSatisfy({ $0.food.isValid &&
                  $0.food.amounts.allSatisfy { $0.quantity % $0.kind.pointsPerItem == 0 } }) else {
            return .failure(.invalidStock)
        }
        let (price, overflow) = personCount.multipliedReportingOverflow(by: Balance.restaurantMealPricePerPerson)
        guard !overflow else { return .failure(.overflow) }
        guard world.houses[buyer].budget >= price else { return .failure(.insufficientMoney) }

        let staged = GameEngine(projecting: world)
        staged.world.houses[buyer].budget -= price
        let share = price / stock.employeeIDs.count
        let remainder = price % stock.employeeIDs.count
        // User clarification: distribute indivisible coins deterministically.
        // Lowest worker IDs receive the remaining single coins.
        for (offset, id) in stock.employeeIDs.sorted().enumerated() {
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
        guard let updated = restaurantFoodAfterMeal(stock.contributions, using: &rng) else {
            return .failure(.insufficientFood)
        }
        stocks[stockIndex].contributions = updated
        staged.world.restaurantStocks = stocks
        staged.world.foodCompositionRNG = rng
        world = staged.world
        return .success(())
    }

    /// Simulate one exact 200-point meal without touching the world. The
    /// caller commits the returned inventory and RNG together, or neither.
    private func restaurantFoodAfterMeal(
        _ contributions: [World.RestaurantStock.Contribution], using rng: inout SplitMix64
    ) -> [World.RestaurantStock.Contribution]? {
        guard contributions.allSatisfy({ $0.food.isValid &&
            $0.food.amounts.allSatisfy { $0.quantity % $0.kind.pointsPerItem == 0 } }) else { return nil }
        // Find an exact whole-item allocation across households. Stable house-ID
        // order avoids dictionary order and does not invent food.
        // TODO(design): how should consumption be shared between contributors?
        let ordered = contributions.sorted { $0.houseID < $1.houseID }
        let required = Balance.restaurantFoodPerHousehold
        var possible = Array(repeating: Array(repeating: false, count: required + 1), count: ordered.count + 1)
        possible[ordered.count][0] = true
        for index in ordered.indices.reversed() {
            for target in 0...required {
                possible[index][target] = (0...min(target, ordered[index].food.total)).contains {
                    ordered[index].food.canTransferWholeItems($0) && possible[index + 1][target - $0]
                }
            }
        }
        guard possible[0][required] else { return nil }
        var remaining = required
        var updated = ordered
        var nextRNG = rng
        for index in ordered.indices where remaining > 0 {
            guard let amount = (0...min(remaining, ordered[index].food.total)).reversed().first(where: {
                ordered[index].food.canTransferWholeItems($0) && possible[index + 1][remaining - $0]
            }), updated[index].food.transferWholeItems(amount, using: &nextRNG) != nil else {
                return nil
            }
            remaining -= amount
        }
        rng = nextRNG
        return updated
    }

    /// Return all leftovers, or leave every stock untouched if a household no
    /// longer can receive it. A collapsed household's property goes to the
    /// queen (D-331/D-389); collapse should transfer it immediately via the
    /// hook below rather than waiting for this fallback.
    func returnRestaurantFood(restaurantID: ID) -> Result<Void, RestaurantStockError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard var stocks = world.restaurantStocks,
              let stockIndex = stocks.firstIndex(where: { $0.restaurantID == restaurantID }) else {
            return .failure(.unavailable)
        }
        let staged = GameEngine(projecting: world)
        for contribution in stocks[stockIndex].contributions.sorted(by: { $0.houseID < $1.houseID }) {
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
