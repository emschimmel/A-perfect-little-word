import Foundation

extension GameEngine {
    /// Create the feast once, before ordinary assignments are cleared. An
    /// absent state on a legacy midnight save is reconstructed deterministically.
    @discardableResult
    func prepareFeastDay() -> Bool {
        guard WorldCalendar.isFeastDay(day: world.day) else { return true }
        if let state = world.feastDayState {
            guard state.day == world.day else {
                world.simulationError = "Saved feast state does not match the current day."
                return false
            }
            return true
        }

        let staged = GameEngine(projecting: world)
        guard staged.prepareFeastDayInPlace() else {
            world.simulationError = staged.world.simulationError ??
                "The feast stalls could not be prepared safely."
            return false
        }
        world = staged.world
        return true
    }

    private func prepareFeastDayInPlace() -> Bool {
        let employees: [FeastDayState.RestaurantEmployee] = world.people
            .filter { !$0.isDead && $0.kind == .adult && $0.job?.kind == .restaurant }
            .compactMap { person in
                guard let restaurantID = person.job?.buildingID,
                      world.buildings.contains(where: {
                          $0.id == restaurantID && $0.type == .restaurant
                      }) else { return nil }
                return .init(restaurantID: restaurantID, personID: person.id)
            }
            .sorted { $0.personID < $1.personID }

        let foodHomes = Set(employees.compactMap { employee in
            world.people.first(where: { $0.id == employee.personID })?.homeID
        })
        // D-748/D-752: return unused restaurant stock immediately unless its
        // carrier is already on a saved homeward trip. That trip keeps the
        // remaining contribution until its physical home arrival.
        if var stocks = world.restaurantStocks {
            for stockIndex in stocks.indices.reversed() {
                for contributionIndex in stocks[stockIndex].contributions.indices.reversed() {
                    let contribution = stocks[stockIndex].contributions[contributionIndex]
                    let isReturningHome = contribution.phase == .toHome &&
                        world.people.first(where: { $0.id == contribution.carrierID }).map {
                            $0.journey?.purpose == .home || $0.residentBusTrip?.purpose == .home
                        } == true
                    if isReturningHome { continue }
                    guard let houseIndex = world.houses.firstIndex(where: { $0.id == contribution.houseID }),
                          addFood(contribution.food, toHouse: houseIndex) else {
                        world.simulationError = "Cannot restore home-reserved restaurant food for house \(contribution.houseID)."
                        return false
                    }
                    stocks[stockIndex].contributions.remove(at: contributionIndex)
                }
                stocks[stockIndex].contributions.removeAll { $0.food.total == 0 }
            }
            stocks.removeAll { $0.contributions.isEmpty }
            world.restaurantStocks = stocks
        }
        world.allRestaurantBreakfastPlans = []
        world.restaurantDinners = nil
        var pending: [(sellerID: ID, kind: FeastDayState.StallKind, offer: World.MarketOffer?)] = []
        for employee in employees {
            var offer: World.MarketOffer?
            // D-754: a food stall uses its employee household's market-reserved
            // surplus, leaving the normal household reserve untouched.
            if let personIndex = world.people.firstIndex(where: { $0.id == employee.personID }),
               let houseIndex = world.houses.firstIndex(where: {
                   $0.id == world.people[personIndex].homeID
               }), marketOfferResource(houseIndex)?.0 == .food {
                if let reserved = reserveMarketOffer(for: personIndex, allowFeast: true) {
                    guard reserved.resource == .food else {
                        world.simulationError = "Food-stall reservation selected a non-food offer."
                        return false
                    }
                    offer = reserved
                }
            }
            if world.failure != nil { return false }
            if var foodOffer = offer {
                foodOffer.price = Balance.feastMealPricePerPerson
                offer = foodOffer
            }
            pending.append((employee.personID,
                            .food(restaurantID: employee.restaurantID), offer))
        }

        // D-753: ordinary market selection already limits sellers to eligible
        // underfunded households. Reuse those outgoing-workday assignments and
        // the normal offer reservation/pricing path; do not select a second
        // seller from a food-stall household.
        let outgoingMarketSellers = world.people.indices.filter { index in
            let person = world.people[index]
            return !person.isDead && person.kind == .adult &&
                person.job?.kind == .market && person.homeID != nil &&
                !world.allMarketOffers.contains(where: { $0.sellerID == person.id })
        }.sorted { world.people[$0].id < world.people[$1].id }

        var selectedHomes = foodHomes
        for personIndex in outgoingMarketSellers {
            guard let homeID = world.people[personIndex].homeID,
                  !selectedHomes.contains(homeID),
                  let houseIndex = world.houses.firstIndex(where: { $0.id == homeID }),
                  marketOfferResource(houseIndex) != nil,
                  let offer = reserveMarketOffer(for: personIndex, allowFeast: true) else {
                if world.failure != nil { return false }
                continue
            }
            selectedHomes.insert(homeID)
            pending.append((world.people[personIndex].id, .goods, offer))
        }

        guard let locations = feastStallLocations(count: pending.count + 2) else {
            world.simulationError = "Not enough safe square and adjacent street locations for every feast stall."
            return false
        }
        let attendeeLocations = locations.prefix(2)
        guard attendeeLocations.allSatisfy({
            if case .square = $0 { return true }
            return false
        }) else {
            world.simulationError = "The feast square has no safe space for the queen and jester."
            return false
        }
        let queenPosition: GridPoint
        let jesterPosition: GridPoint
        if case .square(let queen) = attendeeLocations[0],
           case .square(let jester) = attendeeLocations[1] {
            queenPosition = queen
            jesterPosition = jester
        } else {
            world.simulationError = "Feast attendee positions are invalid."
            return false
        }
        guard world.nextID > 0 else {
            world.simulationError = "Feast stall ID allocation is invalid."
            return false
        }
        var stalls: [FeastDayState.Stall] = []
        for index in pending.indices {
            guard world.nextID < ID.max else {
                world.simulationError = "Feast stall ID allocation is exhausted."
                return false
            }
            let item = pending[index]
            stalls.append(.init(id: world.nextID, sellerID: item.sellerID,
                                kind: item.kind, location: locations[index + 2],
                                offer: item.offer))
            world.nextID += 1
            if case .food = item.kind, var offer = stalls[stalls.count - 1].offer {
                // Food-stall prices are per individual portion (D-754), rather
                // than the ordinary market's per-resource-unit price.
                offer.price = Balance.feastMealPricePerPerson
                stalls[stalls.count - 1].offer = offer
            }
        }
        switch FeastDayState.plan(day: world.day, restaurantEmployees: employees,
                                  stalls: stalls, queenPosition: queenPosition,
                                  jesterPosition: jesterPosition) {
        case .success(let state):
            world.feastDayState = state
            // D-823: feast day gives a whole-day positive boost to celebrating residents.
            // D-823: jester is near residents during feast moments (cheerful boost).
            for person in world.people where !person.isDead {
                world.registerMoodBoost(personID: person.id, durationMinutes: Balance.minutesPerDay)
            }
            world.registerQueenMoodBoost(durationMinutes: Balance.minutesPerDay)
            emit(.feastStarted, severity: .normal, details: [
                .init(key: "day", text: nil, number: world.day, entityID: nil),
                .init(key: "stallCount", text: nil, number: stalls.count, entityID: nil),
            ])
            return true
        case .failure(let error):
            world.simulationError = "Invalid feast-day plan: \(error)."
            return false
        }
    }

    /// D-757: after resident meal purchases, the queen makes her usual
    /// independent purchase roll for each item still offered at feast stalls.
    func purchaseFeastGoodsForQueen() {
        guard let feast = world.feastDayState, feast.day == world.day,
              feast.queenGoodsShoppingDone != true else { return }
        let staged = GameEngine(projecting: world)
        guard var activeFeast = staged.world.feastDayState else {
            world.simulationError = "Feast state disappeared during queen shopping."
            return
        }
        activeFeast.queenGoodsShoppingDone = true
        var units: [(stall: Int, food: FoodKind?)] = []
        for stallIndex in activeFeast.stalls.indices.sorted(by: {
            activeFeast.stalls[$0].id < activeFeast.stalls[$1].id
        }) {
            guard case .goods = activeFeast.stalls[stallIndex].kind else { continue }
            guard let offer = activeFeast.stalls[stallIndex].offer,
                  offer.remaining > 0 else { continue }
            if offer.resource == .food {
                guard let stock = offer.foodInventory, stock.isValid,
                      stock.total == offer.remaining,
                      stock.amounts.allSatisfy({
                          $0.quantity % $0.kind.pointsPerItem == 0
                      }) else {
                    world.simulationError = "Invalid feast food offer for stall \(activeFeast.stalls[stallIndex].id)."
                    return
                }
                for amount in stock.amounts {
                    units.append(contentsOf: repeatElement(
                        (stall: stallIndex, food: Optional(amount.kind)),
                        count: amount.quantity / amount.kind.pointsPerItem))
                }
            } else {
                units.append(contentsOf: repeatElement(
                    (stall: stallIndex, food: Optional<FoodKind>.none),
                    count: offer.remaining))
            }
        }
        units.shuffle(using: &staged.world.rng)
        if staged.queenPrioritizesMarketFood {
            units = units.filter { $0.food != nil } + units.filter { $0.food == nil }
        }
        if staged.maximumHousingPriority(), let missing = staged.newHouseMaterialShortfall() {
            units = units.filter { unit in
                guard unit.food == nil,
                      let offer = activeFeast.stalls[unit.stall].offer else { return false }
                return (offer.resource == .wood && missing.wood > 0) ||
                    (offer.resource == .iron && missing.iron > 0) ||
                    (offer.resource == .stone && missing.stone > 0)
            } + units.filter { unit in
                guard unit.food == nil,
                      let offer = activeFeast.stalls[unit.stall].offer else { return true }
                return !((offer.resource == .wood && missing.wood > 0) ||
                         (offer.resource == .iron && missing.iron > 0) ||
                         (offer.resource == .stone && missing.stone > 0))
            }
        }

        for unit in units where staged.world.rng.nextUnit() < Balance.queenPurchaseChance {
            var stall = activeFeast.stalls[unit.stall]
            guard var offer = stall.offer, offer.remaining > 0 else { continue }
            let quantity = unit.food?.pointsPerItem ?? 1
            let (price, priceOverflow) = offer.price.multipliedReportingOverflow(by: quantity)
            let (remaining, remainingOverflow) = offer.remaining.subtractingReportingOverflow(quantity)
            let (sold, soldOverflow) = offer.sold.addingReportingOverflow(quantity)
            let (proceeds, proceedsOverflow) = offer.proceeds.addingReportingOverflow(price)
            let (stallCoins, stallOverflow) = stall.unsettledCoins.addingReportingOverflow(price)
            let (spent, spentOverflow) = staged.world.queenSpent.addingReportingOverflow(price)
            let (spentToday, spentTodayOverflow) =
                staged.world.queenSpentToday.addingReportingOverflow(price)
            guard !priceOverflow, !remainingOverflow, !soldOverflow, !proceedsOverflow,
                  !stallOverflow, !spentOverflow, !spentTodayOverflow,
                  price >= 0, remaining >= 0 else {
                staged.world.simulationError = "Feast queen purchase overflow."
                world.simulationError = staged.world.simulationError
                return
            }

            var craftedSubtype: CraftedProductSubtype?
            if let kind = unit.food {
                guard var stock = offer.foodInventory, stock.remove(quantity, of: kind),
                      let queenStock = (staged.world.queenFoodInventory ??
                        .distributed(staged.world.queenFood)).reconciled(to: staged.world.queenFood),
                      !staged.world.queenFood.addingReportingOverflow(quantity).overflow else {
                    staged.world.simulationError = "Cannot settle feast food bought by the queen."
                    world.simulationError = staged.world.simulationError
                    return
                }
                var updatedQueenStock = queenStock
                guard updatedQueenStock.add(quantity, of: kind) else {
                    staged.world.simulationError = "Cannot update the queen's feast food stock."
                    world.simulationError = staged.world.simulationError
                    return
                }
                offer.foodInventory = stock
                offer.foodKind = stock.amounts.count == 1 ? stock.amounts.first?.kind : nil
                staged.world.queenFoodInventory = updatedQueenStock
                staged.world.queenFood += quantity
            } else if let product = offer.product,
                      CraftedProductSubtype.defaultSubtype(for: product) != nil {
                guard let subtype = offer.takeCraftedUnit() else {
                    staged.world.simulationError = "Invalid crafted feast stock."
                    world.simulationError = staged.world.simulationError
                    return
                }
                craftedSubtype = subtype
            }

            offer.remaining = remaining
            offer.sold = sold
            offer.proceeds = proceeds
            stall.unsettledCoins = stallCoins
            switch offer.resource {
            case .food: break
            case .wood:
                guard !staged.world.queenWood.addingReportingOverflow(1).overflow else {
                    staged.world.simulationError = "Queen feast wood stock overflow."
                    world.simulationError = staged.world.simulationError
                    return
                }
                staged.world.queenWood += 1
            case .iron:
                guard !staged.world.queenIron.addingReportingOverflow(1).overflow else {
                    staged.world.simulationError = "Queen feast iron stock overflow."
                    world.simulationError = staged.world.simulationError
                    return
                }
                staged.world.queenIron += 1
            case .stone:
                guard !staged.world.queenStone.addingReportingOverflow(1).overflow else {
                    staged.world.simulationError = "Queen feast stone stock overflow."
                    world.simulationError = staged.world.simulationError
                    return
                }
                staged.world.queenStone += 1
            case .luxury:
                if let tool = offer.tool {
                    staged.world.queenTools.append(tool)
                } else if let item = offer.farmItem {
                    switch item {
                    case .fence:
                        guard !staged.world.queenFences.addingReportingOverflow(1).overflow else {
                            staged.world.simulationError = "Queen feast fence stock overflow."
                            world.simulationError = staged.world.simulationError
                            return
                        }
                        staged.world.queenFences += 1
                    case .grindingStone:
                        guard !staged.world.queenGrindingStones.addingReportingOverflow(1).overflow else {
                            staged.world.simulationError = "Queen feast grinding-stone stock overflow."
                            world.simulationError = staged.world.simulationError
                            return
                        }
                        staged.world.queenGrindingStones += 1
                    }
                } else if let product = offer.product {
                    if product == .nails {
                        guard !staged.world.queenNails.addingReportingOverflow(1).overflow else {
                            staged.world.simulationError = "Queen feast nail stock overflow."
                            world.simulationError = staged.world.simulationError
                            return
                        }
                        staged.world.queenNails += 1
                    }
                    else {
                        guard !staged.world.queenGoods.addingReportingOverflow(1).overflow else {
                            staged.world.simulationError = "Queen feast luxury stock overflow."
                            world.simulationError = staged.world.simulationError
                            return
                        }
                        staged.world.queenGoods += 1
                        staged.adjustProducts(&staged.world.queenIdentifiedGoods,
                                              product: product, amount: 1,
                                              subtype: craftedSubtype)
                    }
                } else {
                    guard !staged.world.queenBricks.addingReportingOverflow(1).overflow else {
                        staged.world.simulationError = "Queen feast brick stock overflow."
                        world.simulationError = staged.world.simulationError
                        return
                    }
                    staged.world.queenBricks += 1
                }
            }
            if let sellerIndex = staged.world.people.firstIndex(where: { $0.id == offer.sellerID }),
               let earned = staged.world.people[sellerIndex].earnedToday,
               earned.addingReportingOverflow(price).overflow {
                staged.world.simulationError = "Feast seller earnings overflow."
                world.simulationError = staged.world.simulationError
                return
            }
            staged.world.queenSpent = spent
            staged.world.queenSpentToday = spentToday
            staged.recordSellerEarnings(sellerID: offer.sellerID, amount: price)
            let item = offer.tool?.rawValue ?? offer.farmItem?.rawValue ??
                offer.product?.rawValue ?? offer.resource.rawValue
            staged.emit(.marketTrade, severity: .low, details: [
                .init(key: "buyer", text: "queen", number: nil, entityID: nil),
                .init(key: "seller",
                      text: staged.world.people.first(where: { $0.id == offer.sellerID })?.name,
                      number: nil, entityID: offer.sellerID),
                .init(key: "item", text: item, number: nil, entityID: nil),
                .init(key: "quantity", text: nil, number: quantity, entityID: nil),
                .init(key: "price", text: nil, number: price, entityID: nil),
                .init(key: "stall", text: "feastGoods", number: nil,
                      entityID: stall.id),
            ])
            stall.offer = offer
            activeFeast.stalls[unit.stall] = stall
        }
        staged.world.feastDayState = activeFeast
        world = staged.world
    }

    /// Stall spaces are chosen in y/x order: free square cells first, then
    /// unoccupied cells beside both the square and a road.
    private func feastStallLocations(count: Int) -> [FeastDayState.Location]? {
        guard count >= 0 else { return nil }
        if count == 0 { return [] }

        var occupied = Set(world.roads)
        occupied.formUnion(world.squareFootpaths ?? [])
        occupied.formUnion(world.buildings.map(\.position))
        occupied.formUnion(world.gatherables.map(\.position))
        occupied.formUnion(world.cats.map(\.position))
        occupied.formUnion(world.mice.map(\.position))
        occupied.formUnion(world.people.compactMap(\.position))
        occupied.formUnion((world.meadows ?? []).map(\.position))
        occupied.formUnion((world.coops).flatMap { $0.foragingGroups ?? [] }.map(\.position))
        if let service = world.busService { occupied.formUnion(service.stationFootprint) }
        if let hotel = world.hotel { occupied.insert(hotel.position) }

        func ordered(_ points: Set<GridPoint>) -> [GridPoint] {
            points.sorted { $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y }
        }
        func neighbors(of point: GridPoint) -> [GridPoint] {
            let deltas = [(0, -1), (-1, 0), (1, 0), (0, 1)]
            return deltas.compactMap { dx, dy in
                let (x, xOverflow) = point.x.addingReportingOverflow(dx)
                let (y, yOverflow) = point.y.addingReportingOverflow(dy)
                return xOverflow || yOverflow ? nil : GridPoint(x: x, y: y)
            }
        }

        let square = ordered(Set(world.squareCells).subtracting(occupied))
        var locations = square.prefix(count).map(FeastDayState.Location.square)
        if locations.count == count { return locations }
        occupied.formUnion(square)

        let squareCells = Set(world.squareCells)
        let streetCandidates = Set(world.squareCells.flatMap(neighbors(of:)))
            .filter { point in
                !squareCells.contains(point) && !occupied.contains(point) &&
                    neighbors(of: point).contains(where: { world.roads.contains($0) })
            }
        for point in ordered(streetCandidates) {
            locations.append(.street(point))
            occupied.insert(point)
            if locations.count == count { return locations }
        }
        return nil
    }

    /// One meal sale funds exactly one meal obligation for exactly one person.
    /// The caller invokes this only when home food cannot cover that resident's
    /// meal; an unavailable or unaffordable stall leaves the home fallback intact.
    /// D-758: try the stall only for an outstanding meal that the household
    /// cannot cover; failed or unaffordable purchases leave home fallback.
    @discardableResult
    func purchaseFeastMeal(buyerID: ID, buyerHouseID: ID?, meal: FeastDayState.Meal,
                           foodPoints: Int, queenBuyer: Bool = false) -> Bool {
        guard let state = world.feastDayState, state.day == world.day,
              !state.hasPurchasedMeal(personID: buyerID, meal: meal),
              foodPoints > 0 else { return false }
        guard world.nextID > 0, world.nextID < ID.max else {
            world.simulationError = "Feast meal purchase ID allocation is exhausted."
            return false
        }

        let staged = GameEngine(projecting: world)
        guard var feast = staged.world.feastDayState,
              var foodRNG = staged.world.foodCompositionRNG else {
            staged.world.simulationError = "Feast meal state is missing its saved food RNG."
            world.simulationError = staged.world.simulationError
            return false
        }
        let price = Balance.feastMealPricePerPerson
        var buyerBudget = queenBuyer ? Int.max :
            staged.world.houses.first(where: { $0.id == buyerHouseID })?.budget ?? 0

        for stallIndex in feast.stalls.indices.sorted(by: {
            feast.stalls[$0].sellerID < feast.stalls[$1].sellerID
        }) {
            guard case .food = feast.stalls[stallIndex].kind,
                  var offer = feast.stalls[stallIndex].offer,
                  offer.resource == .food, offer.remaining >= foodPoints,
                  buyerHouseID == nil || offer.houseID != buyerHouseID,
                  let initialInventory = offer.foodInventory else { continue }
            guard offer.price == price, initialInventory.isValid,
                  initialInventory.total == offer.remaining,
                  initialInventory.amounts.allSatisfy({
                      $0.quantity % $0.kind.pointsPerItem == 0
                  }) else {
                staged.world.simulationError = "Invalid saved food-stall offer for stall \(feast.stalls[stallIndex].id)."
                world.simulationError = staged.world.simulationError
                return false
            }
            guard buyerBudget >= price else { return false }

            var inventory = initialInventory
            var available = inventory
            guard let portion = available.transferWholeItems(foodPoints, using: &foodRNG),
                  portion.total == foodPoints else { continue }
            var reservedFood = inventory
            let purchaseID = staged.world.nextID
            switch feast.purchaseMeal(
                purchaseID: purchaseID, stallID: feast.stalls[stallIndex].id,
                buyerID: buyerID, meal: meal, currentDay: staged.world.day,
                minute: staged.world.minute, portion: portion,
                buyerBudget: &buyerBudget, reservedFood: &reservedFood
            ) {
            case .failure(.insufficientMoney), .failure(.insufficientFood):
                continue
            case .failure(let error):
                staged.world.simulationError = "Feast meal purchase failed: \(error)."
                world.simulationError = staged.world.simulationError
                return false
            case .success:
                let (remaining, remainingOverflow) =
                    offer.remaining.subtractingReportingOverflow(foodPoints)
                let (sold, soldOverflow) = offer.sold.addingReportingOverflow(foodPoints)
                let (proceeds, proceedsOverflow) = offer.proceeds.addingReportingOverflow(price)
                guard !remainingOverflow, !soldOverflow, !proceedsOverflow,
                      remaining >= 0, sold >= 0, proceeds >= 0 else {
                    staged.world.simulationError = "Feast stall settlement overflow."
                    world.simulationError = staged.world.simulationError
                    return false
                }
                inventory = reservedFood
                offer.remaining = remaining
                offer.sold = sold
                offer.proceeds = proceeds
                offer.foodInventory = inventory
                offer.foodKind = inventory.amounts.count == 1
                    ? inventory.amounts.first?.kind : nil
                feast.stalls[stallIndex].offer = offer
                staged.world.feastDayState = feast
                staged.world.foodCompositionRNG = foodRNG
                staged.world.nextID += 1
                if !queenBuyer, let buyerHouseID,
                   let houseIndex = staged.world.houses.firstIndex(where: { $0.id == buyerHouseID }) {
                    staged.world.houses[houseIndex].budget = buyerBudget
                }
                if queenBuyer {
                    let (spent, spentOverflow) = staged.world.queenSpent.addingReportingOverflow(price)
                    let (today, todayOverflow) = staged.world.queenSpentToday.addingReportingOverflow(price)
                    guard !spentOverflow, !todayOverflow else {
                        staged.world.simulationError = "Queen feast purchase overflow."
                        world.simulationError = staged.world.simulationError
                        return false
                    }
                    staged.world.queenSpent = spent
                    staged.world.queenSpentToday = today
                }
                staged.recordSellerEarnings(sellerID: offer.sellerID, amount: price)
                staged.emit(.marketTrade, severity: .low, details: [
                    .init(key: "buyer",
                          text: queenBuyer ? "queen" :
                            staged.world.people.first(where: { $0.id == buyerID })?.name,
                          number: nil, entityID: queenBuyer ? nil : buyerID),
                    .init(key: "seller",
                          text: staged.world.people.first(where: { $0.id == offer.sellerID })?.name,
                          number: nil, entityID: offer.sellerID),
                    .init(key: "item", text: "food", number: nil, entityID: nil),
                    .init(key: "quantity", text: nil, number: foodPoints, entityID: nil),
                    .init(key: "price", text: nil, number: price, entityID: nil),
                    .init(key: "stall", text: "feastFood", number: nil,
                          entityID: feast.stalls[stallIndex].id),
                    .init(key: "meal", text: meal.rawValue, number: nil, entityID: nil),
                ])
                world = staged.world
                if queenBuyer { world.registerQueenMoodBoost(durationMinutes: 360) } // D-822
                return true
            }
        }
        return false
    }

    /// D-756: unsold stock and proceeds are returned/credited through the same
    /// settlement path as ordinary market offers at the feast's day boundary.
    @discardableResult
    func settleFeastDay() -> Bool {
        guard var feast = world.feastDayState else { return true }
        guard feast.day == world.day else {
            world.simulationError = "Saved feast state does not match the day being settled."
            return false
        }
        let staged = GameEngine(projecting: world)
        for index in feast.stalls.indices.sorted(by: { feast.stalls[$0].id < feast.stalls[$1].id }) {
            guard var offer = feast.stalls[index].offer else {
                if feast.stalls[index].unsettledCoins != 0 {
                    world.simulationError = "Feast stall proceeds have no settlement offer."
                    return false
                }
                continue
            }
            guard offer.sellerID == feast.stalls[index].sellerID,
                  offer.houseID > 0, offer.remaining >= 0,
                  offer.sold >= 0, offer.proceeds >= 0, offer.price >= 0,
                  feast.stalls[index].unsettledCoins >= 0,
                  offer.proceeds == feast.stalls[index].unsettledCoins,
                  staged.settleMarketOffer(&offer) else {
                world.simulationError = staged.world.simulationError ??
                    "Feast stall stock or proceeds could not be settled."
                return false
            }
            feast.stalls[index].offer = nil
            feast.stalls[index].unsettledCoins = 0
        }
        staged.world.feastDayState = nil
        world = staged.world
        return true
    }
}
