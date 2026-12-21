extension GameEngine {
    // TODO(design): who recovers carried stock if its carrier dies or cannot
    // finish the journey? Keep the saved stock instead of inventing a transfer.
    /// Work owns routes and interruptions. Call before a carrier leaves home;
    /// reservation alone never places the food in the restaurant.
    func beginRestaurantFoodDelivery(restaurantID: ID, carrierID: ID) -> Result<Void, RestaurantStockError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard var stocks = world.restaurantStocks,
              let stockIndex = stocks.firstIndex(where: { $0.restaurantID == restaurantID && $0.day == world.day }),
              let contributionIndex = stocks[stockIndex].contributions.firstIndex(where: { $0.carrierID == carrierID }),
              stocks[stockIndex].contributions[contributionIndex].phase == .reservedAtHome,
              let person = world.people.first(where: { $0.id == carrierID && !$0.isDead }),
              person.job?.kind == .restaurant, person.job?.buildingID == restaurantID,
              person.job?.finished == false, person.journey == nil, person.residentBusTrip == nil,
              let home = world.houses.first(where: { $0.id == stocks[stockIndex].contributions[contributionIndex].houseID }),
              person.position == nil || person.position == home.position else { return .failure(.unavailable) }
        stocks[stockIndex].contributions[contributionIndex].phase = .toRestaurant
        world.restaurantStocks = stocks
        return .success(())
    }

    /// Work calls after the actual workplace arrival, not on departure.
    func completeRestaurantFoodDelivery(restaurantID: ID, carrierID: ID) -> Result<Void, RestaurantStockError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard var stocks = world.restaurantStocks,
              let stockIndex = stocks.firstIndex(where: { $0.restaurantID == restaurantID && $0.day == world.day }),
              let contributionIndex = stocks[stockIndex].contributions.firstIndex(where: { $0.carrierID == carrierID }),
              stocks[stockIndex].contributions[contributionIndex].phase == .toRestaurant,
              let building = world.buildings.first(where: { $0.id == restaurantID && $0.type == .restaurant }),
              let person = world.people.first(where: { $0.id == carrierID && !$0.isDead }),
              person.job?.kind == .restaurant, person.job?.buildingID == restaurantID,
              person.job?.finished == false, person.position == building.position,
              person.journey == nil, person.residentBusTrip == nil else { return .failure(.unavailable) }
        stocks[stockIndex].contributions[contributionIndex].phase = .atRestaurant
        world.restaurantStocks = stocks
        return .success(())
    }

    /// Work calls before sending the owner home with their remaining food.
    func beginRestaurantFoodReturn(restaurantID: ID, carrierID: ID) -> Result<Void, RestaurantStockError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard var stocks = world.restaurantStocks,
              let stockIndex = stocks.firstIndex(where: { $0.restaurantID == restaurantID }),
              let contributionIndex = stocks[stockIndex].contributions.firstIndex(where: { $0.carrierID == carrierID }),
              stocks[stockIndex].contributions[contributionIndex].phase == .atRestaurant,
              let building = world.buildings.first(where: { $0.id == restaurantID && $0.type == .restaurant }),
              let person = world.people.first(where: { $0.id == carrierID && !$0.isDead }),
              person.position == building.position, person.journey == nil, person.residentBusTrip == nil else {
            return .failure(.unavailable)
        }
        stocks[stockIndex].contributions[contributionIndex].phase = .toHome
        world.restaurantStocks = stocks
        return .success(())
    }

    /// Work calls only after the actual home arrival. Cancelled outward trips
    /// may also release their reservation once the carrier returns home.
    func completeRestaurantFoodReturn(restaurantID: ID, carrierID: ID) -> Result<Void, RestaurantStockError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard var stocks = world.restaurantStocks,
              let stockIndex = stocks.firstIndex(where: { $0.restaurantID == restaurantID }),
              let contributionIndex = stocks[stockIndex].contributions.firstIndex(where: { $0.carrierID == carrierID }),
              let phase = stocks[stockIndex].contributions[contributionIndex].phase,
              phase == .toHome || phase == .toRestaurant,
              let person = world.people.first(where: { $0.id == carrierID && !$0.isDead }),
              person.journey == nil, person.residentBusTrip == nil,
              let homeIndex = world.houses.firstIndex(where: {
                  $0.id == stocks[stockIndex].contributions[contributionIndex].houseID
              }),
              person.position == nil || person.position == world.houses[homeIndex].position else {
            return .failure(.unavailable)
        }
        let staged = GameEngine(projecting: world)
        guard staged.addFood(stocks[stockIndex].contributions[contributionIndex].food, toHouse: homeIndex) else {
            return .failure(.invalidStock)
        }
        stocks[stockIndex].contributions.remove(at: contributionIndex)
        if stocks[stockIndex].contributions.isEmpty { stocks.remove(at: stockIndex) }
        staged.world.restaurantStocks = stocks
        world = staged.world
        return .success(())
    }
}
