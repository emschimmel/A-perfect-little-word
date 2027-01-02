import Foundation

extension GameEngine {
    func recoverGiftedDepartingSellerFailure() {
        guard world.failure == "Cannot preserve departing seller's market property." else { return }
        let giftedSellers = Set(world.people.filter {
            !$0.isDead && $0.job?.kind == .market && !($0.carriedVisitorGifts ?? []).isEmpty
        }.map(\.id))
        let affected = Set(world.allMarketOffers.map(\.sellerID)).intersection(giftedSellers)
        guard !affected.isEmpty else { return }

        let staged = GameEngine(projecting: world)
        staged.world.simulationError = nil
        staged.releaseDepartingMarketSellers()
        guard staged.world.failure == nil,
              !affected.isSubset(of: Set(staged.world.allMarketOffers.map(\.sellerID))) else { return }
        world = staged.world
    }

    func advanceMarketMinute() {
        guard !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) else { return }
        refreshMarketStalls(force: false)
        if world.minute >= Balance.workStartMinute, world.minute < Balance.dinnerMinute {
            for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) where
                !world.people[i].isDead && world.people[i].job == nil &&
                world.people[i].journey == nil && world.people[i].position == nil &&
                world.people[i].divineSleeping != true && !hasOngoingSpecialWork(world.people[i]) &&
                !returningVisitorOrder(world.people[i]) &&
                !world.people.contains(where: {
                    !$0.isDead && $0.homeID == world.people[i].homeID &&
                        $0.job?.kind == .market && $0.shoppedToday
                }) {
                beginFoodErrand(i)
            }
            beginWorkFoodErrands()
            if world.failure != nil { return }
        }
        for d in 0..<(world.marketDays?.count ?? 0) {
            world.activeMarketDay = d
            advanceMarketDayMinute()
        }
        world.activeMarketDay = nil
    }

    func advanceMarketDayMinute() {
        guard !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) else { return }
        if let day = world.marketDay, day.opened != true, world.minute >= Balance.workStartMinute,
           let market = world.buildings.first(where: { $0.id == day.buildingID }),
           day.offers.contains(where: { sellerPresent($0, market: market) }) {
            world.marketDay?.opened = true
            emit(.marketOpened, severity: .normal, details: buildingFacts(market))
        }
        if world.minute == Balance.workStartMinute, let day = world.marketDay {
            buyForWaitingMarketSellers(at: day.buildingID, before: Double(world.minute) + 1)
        }
        guard var day = world.marketDay, let market = world.buildings.first(where: { $0.id == day.buildingID }) else { return }
        if !day.queenShoppingDone, let trip = world.queenMarketTrip,
           trip.day == world.day, trip.phase == .waiting, trip.marketID == day.buildingID,
           world.minute >= day.closeMinute - Balance.queenShoppingBeforeClose,
           world.minute < day.closeMinute,
           let home = route(market.position, world.main.position),
           world.minute + Int(ceil(home.minutes)) + Balance.bridgeTransitionMinutes <= Balance.dinnerMinute {
            world.beginQueenMarketMoodDay()
            day.queenShoppingDone = true
            var units: [(offer: Int, food: FoodKind?)] = []
            for i in day.offers.indices where sellerPresent(day.offers[i], market: market) {
                if day.offers[i].resource == .food {
                    guard let stock = day.offers[i].foodInventory, stock.isValid,
                          stock.total == day.offers[i].remaining,
                          stock.amounts.allSatisfy({ $0.quantity % $0.kind.pointsPerItem == 0 }) else {
                        world.simulationError = "Invalid market food offered to the queen."
                        return
                    }
                    for amount in stock.amounts {
                        units.append(contentsOf: repeatElement((offer: i, food: Optional(amount.kind)),
                                                              count: amount.quantity / amount.kind.pointsPerItem))
                    }
                } else {
                    units.append(contentsOf: repeatElement((offer: i, food: Optional<FoodKind>.none),
                                                          count: day.offers[i].remaining))
                }
            }
            units.shuffle(using: &world.rng)
            if queenPrioritizesMarketFood {
                units = units.filter { day.offers[$0.offer].resource == .food } + units.filter { day.offers[$0.offer].resource != .food }
            }
            if maximumHousingPriority(), let missing = newHouseMaterialShortfall() {
                // Stable partition after the seeded shuffle: residents have
                // already bought, and the queen buys needed inputs first.
                units = units.filter { unit in
                    let i = unit.offer
                    return (day.offers[i].resource == .wood && missing.wood > 0) ||
                    (day.offers[i].resource == .iron && missing.iron > 0) ||
                    (day.offers[i].resource == .stone && missing.stone > 0)
                } + units.filter { unit in
                    let i = unit.offer
                    return !((day.offers[i].resource == .wood && missing.wood > 0) ||
                      (day.offers[i].resource == .iron && missing.iron > 0) ||
                      (day.offers[i].resource == .stone && missing.stone > 0))
                }
            }
            let previousSales = day.offers.map(\.sold)
            let totalBuyableValue = units.reduce(0) { partial, unit in
                let quantity = unit.food?.pointsPerItem ?? 1
                return partial + day.offers[unit.offer].price * quantity
            }
            var queenBoughtValue = 0
            // D-318: every offered unit retains its independent 75% roll.
            for unit in units where world.rng.nextUnit() < Balance.queenPurchaseChance {
                let i = unit.offer
                let quantity = unit.food?.pointsPerItem ?? 1
                let (price, overflow) = day.offers[i].price.multipliedReportingOverflow(by: quantity)
                guard !overflow, !day.offers[i].sold.addingReportingOverflow(quantity).overflow,
                      !day.offers[i].proceeds.addingReportingOverflow(price).overflow,
                      !world.queenSpent.addingReportingOverflow(price).overflow,
                      !world.queenSpentToday.addingReportingOverflow(price).overflow else {
                    world.simulationError = "Market purchase overflow for the queen."
                    return
                }
                if let kind = unit.food {
                    guard var stock = day.offers[i].foodInventory, stock.remove(quantity, of: kind),
                          var queenStock = (day.queenFoodInventory ?? .distributed(day.queenFood))
                            .reconciled(to: day.queenFood),
                          !day.queenFood.addingReportingOverflow(quantity).overflow,
                          queenStock.add(quantity, of: kind) else {
                        world.simulationError = "Cannot settle market food purchased by the queen."
                        return
                    }
                    day.offers[i].foodInventory = stock
                    day.offers[i].foodKind = stock.amounts.count == 1 ? stock.amounts.first?.kind : nil
                    day.queenFoodInventory = queenStock
                }
                var craftedSubtype: CraftedProductSubtype?
                if let product = day.offers[i].product,
                   CraftedProductSubtype.defaultSubtype(for: product) != nil {
                    guard let subtype = day.offers[i].takeCraftedUnit() else {
                        world.simulationError = "Invalid crafted market stock offered to the queen."
                        return
                    }
                    craftedSubtype = subtype
                }
                day.offers[i].remaining -= quantity
                day.offers[i].sold += quantity
                day.offers[i].proceeds += price
                recordSellerEarnings(sellerID: day.offers[i].sellerID, amount: price)
                world.queenSpent += price
                world.queenSpentToday += price
                queenBoughtValue += price
                switch day.offers[i].resource {
                case .food:
                    day.queenFood += quantity
                case .wood: day.queenWood += 1
                case .iron: day.queenIron += 1
                case .stone: day.queenStone += 1
                case .luxury:
                    if let tool = day.offers[i].tool { day.queenTools.append(tool) }
                    else if let item = day.offers[i].farmItem { day.queenFarmItems = (day.queenFarmItems ?? []) + [item] }
                    else if let product = day.offers[i].product { adjustProducts(&day.queenProducts, product: product, amount: 1, subtype: craftedSubtype) }
                    else { day.queenBricks += 1 }
                }
            }
            // D-822: opportunity = queen at market and something left to buy.
            if totalBuyableValue > 0 {
                world.recordQueenMarketOpportunity(bought: queenBoughtValue > 0)
                if world.failure != nil { return }
                let ratio = Double(queenBoughtValue) / Double(totalBuyableValue)
                if queenBoughtValue > 0 {
                    let duration: Int
                    if ratio <= 0.33 { duration = 360 }
                    else if ratio <= 0.66 { duration = 720 }
                    else { duration = Balance.minutesPerDay }
                    world.registerQueenMoodBoost(durationMinutes: duration, replaceDuration: true)
                }
            }
            for i in day.offers.indices where day.offers[i].sold > previousSales[i] {
                emitTrade(day.offers[i], quantity: day.offers[i].sold - previousSales[i], buyer: nil, market: market)
            }
        }
        world.marketDay = day
        departSoldOutSellers()
    }

    // Sellers already present get first opportunity when a new offer arrives.
    // Equal arrival times use the same saved RNG as other simultaneous buyers.
    func buyForWaitingMarketSellers(at marketID: ID, before time: Double) {
        guard !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day),
              let day = (world.marketDays ?? []).first(where: { $0.buildingID == marketID }),
              let market = world.buildings.first(where: { $0.id == marketID }),
              time >= Double(Balance.workStartMinute),
              time <= Double(day.closeMinute - Balance.queenShoppingBeforeClose) else { return }
        let sellers = day.offers.compactMap { offer -> (Int, Double)? in
            guard let i = world.people.firstIndex(where: { $0.id == offer.sellerID }),
                  !world.people[i].isDead, world.people[i].job?.kind == .market,
                  world.people[i].job?.buildingID == marketID,
                  world.people[i].job?.finished == false, world.people[i].journey == nil,
                  world.people[i].residentBusTrip == nil, world.people[i].newspaperFoodTrip == nil,
                  world.people[i].position == market.position else { return nil }
            let arrival = offer.arrivedAt ?? -1
            return arrival < time ? (i, arrival) : nil
        }.sorted { $0.1 == $1.1 ? world.people[$0.0].id < world.people[$1.0].id : $0.1 < $1.1 }
        var first = 0
        while first < sellers.count {
            var end = first + 1
            while end < sellers.count && abs(sellers[end].1 - sellers[first].1) < 1e-9 { end += 1 }
            var tied = sellers[first..<end].map(\.0)
            if tied.count > 1 { tied.shuffle(using: &world.rng) }
            for i in tied where world.people[i].job?.finished == false {
                buyFood(i, returnHome: false, marketTime: time)
            }
            first = end
        }
    }

    func settleMarketOffer(_ offer: inout World.MarketOffer) -> Bool {
        guard let h = world.houses.firstIndex(where: { $0.id == offer.houseID }) else { return false }
        let item = offer
        switch item.resource {
        case .food:
            guard let food = item.foodInventory?.reconciled(to: item.remaining) else {
                world.simulationError = "Cannot restore unsold food inventory for seller \(item.sellerID)."
                return false
            }
            guard addFood(food, toHouse: h) else {
                world.simulationError = "Cannot return unsold food to household \(item.houseID)."
                return false
            }
        case .wood: world.houses[h].wood += item.remaining
        case .iron: world.houses[h].iron += item.remaining
        case .stone: world.houses[h].stone += item.remaining
        case .luxury:
            if let tool = item.tool { world.houses[h].tools.append(contentsOf: repeatElement(tool, count: item.remaining)) }
            else if let farmItem = item.farmItem { world.houses[h].farmItems = (world.houses[h].farmItems ?? []) + Array(repeating: farmItem, count: item.remaining) }
            else if let product = item.product {
                if CraftedProductSubtype.defaultSubtype(for: product) != nil {
                    guard let stock = item.craftedStock() else {
                        world.simulationError = "Cannot restore unsold crafted market inventory."
                        return false
                    }
                    for entry in stock {
                        addNamedProductToHouse(h, product: product, amount: entry.quantity, subtype: entry.subtype)
                    }
                } else {
                    addNamedProductToHouse(h, product: product, amount: item.remaining)
                }
            }
            else { world.houses[h].bricks += item.remaining }
        }
        creditHouseholdBudget(houseID: world.houses[h].id, amount: item.proceeds)
        offer.remaining = 0
        offer.craftedInventory = nil
        offer.productSubtype = nil
        offer.foodInventory = FoodInventory()
        offer.foodKind = nil
        offer.proceeds = 0
        offer.stall = nil
        return true
    }

    func settleSeller(_ i: Int) {
        guard selectMarketDay(for: i), var day = world.marketDay,
              let offer = day.offers.firstIndex(where: { $0.sellerID == world.people[i].id }),
              settleMarketOffer(&day.offers[offer]) else { return }
        world.marketDay = day
        refreshMarketStalls()
    }

    // D-363: an unreachable seller or one still travelling at closing cannot
    // sell. All sellers at a closing market leave together (D-354).
    func releaseDepartingMarketSellers() {
        let feast = WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day)
        // D-817: a newspaper trip owns the traveller and its journey. A
        // market reservation made meanwhile stays intact until they return
        // home; closing marks it for ordinary settlement, not diversion.
        for day in world.marketDays ?? [] where feast || world.minute >= day.closeMinute {
            for offer in day.offers {
                guard let i = world.people.firstIndex(where: { $0.id == offer.sellerID }),
                      !world.people[i].isDead, world.people[i].newspaperFoodTrip != nil,
                      world.people[i].job?.kind == .market,
                      world.people[i].job?.divineMarket == nil else { continue }
                world.people[i].job?.finished = true
                world.people[i].visitorReturningHome = true
            }
        }
        if feast {
            for i in world.people.indices where !world.people[i].isDead &&
                world.people[i].job?.kind == .market &&
                world.people[i].job?.divineMarket == nil &&
                world.people[i].job?.finished == false &&
                world.people[i].newspaperFoodTrip == nil &&
                world.people[i].residentBusTrip != nil {
                world.people[i].job?.finished = true
                world.people[i].visitorReturningHome = true
            }
        }
        let departures: [(Int, Bool)] = (world.marketDays ?? []).flatMap { day in
            day.offers.compactMap { offer in
                guard let i = world.people.firstIndex(where: { $0.id == offer.sellerID }),
                      !world.people[i].isDead, world.people[i].job?.kind == .market,
                      world.people[i].job?.divineMarket == nil,
                      world.people[i].newspaperFoodTrip == nil else { return nil }
                let person = world.people[i]
                guard offer.remaining > 0 || offer.proceeds > 0 ||
                        person.residentBusTrip != nil ||
                        person.visitorReturningHome == true else { return nil }
                let deferred = person.job?.finished == true &&
                    person.visitorReturningHome == true &&
                    person.journey?.purpose != .home &&
                    person.residentBusTrip?.purpose != .home
                guard person.job?.finished == false || deferred else { return nil }
                let market = world.buildings.first(where: { $0.id == day.buildingID })
                guard market != nil || deferred else { return nil }
                let waitingForBus = person.plannedBusDeparture.map {
                    $0.day == world.day && $0.workplaceID == day.buildingID && $0.minute >= world.minute
                } ?? false
                let waitingForDeparture = world.minute < departureMinute &&
                    !earlyDepartureResidentIDs().contains(person.id) &&
                    person.position == nil && person.journey == nil &&
                    person.visitorReturningHome != true
                let failedDeparture = !waitingForBus && person.residentBusTrip == nil &&
                    !waitingForDeparture && person.journey == nil && person.position != market?.position
                let closing = feast || deferred || world.minute >= day.closeMinute
                guard failedDeparture || closing else { return nil }
                return (i, person.journey?.purpose == .workplace)
            }
        }.sorted { world.people[$0.0].id < world.people[$1.0].id }

        for (i, returningFromJourney) in departures {
            // Preserve the original trip and reserved property until the
            // passenger can physically leave it. Finished prevents stale
            // market work after the feast or while awaiting a later round.
            if world.people[i].residentBusTrip != nil {
                world.people[i].job?.finished = true
                world.people[i].visitorReturningHome = true
                continue
            }
            guard let home = world.houses.first(where: { $0.id == world.people[i].homeID }) else {
                world.simulationError = "Cannot return interrupted market seller \(world.people[i].id) home"
                return
            }
            // A seller without a position or journey is still inside their home.
            guard let position = world.people[i].position ??
                    ((feast || world.minute <= departureMinute) && world.people[i].journey == nil
                        ? home.position : nil) else {
                world.simulationError = "Cannot return interrupted market seller \(world.people[i].id) home"
                return
            }
            let path = route(position, home.position)
            let busHome = residentBusPlan(from: position, to: home.position) != nil
            // A route may become available on a later bus round. Do not lose
            // the offer or invent an instantaneous delivery.
            guard path != nil || busHome else {
                world.people[i].job?.finished = true
                world.people[i].visitorReturningHome = true
                continue
            }
            let oldJourney = world.people[i].journey
            var homeJourney: World.Journey?
            if returningFromJourney, let journey = oldJourney, journey.remainingOnEdge > 0,
               journey.next >= 1, journey.next < journey.points.count,
               world.routeTimes(journey).progress > 0 {
                let timing = world.routeTimes(journey)
                guard let duration = timing.steps.first,
                      let back = world.currentPaceEdgeMinutes(max(0, duration - journey.remainingOnEdge),
                                                              onCurrentEdgeOf: journey) else {
                    world.simulationError = "Cannot reverse departing market seller's journey."
                    return
                }
                if back > 0 {
                    guard let path else {
                        world.people[i].job?.finished = true
                        world.people[i].visitorReturningHome = true
                        continue
                    }
                    var reverse = World.Journey(purpose: .home, points: [journey.points[journey.next]] + path.points)
                    reverse.remainingOnEdge = back
                    homeJourney = reverse
                }
            }
            let staged = GameEngine(world: world)
            staged.world = world
            let marketJob = staged.world.people[i].job
            let workedToday = staged.world.people[i].workedToday
            guard staged.stageMarketWorkInterruption(residentID: world.people[i].id) else {
                world.simulationError = "Cannot preserve departing seller's market property."
                return
            }
            staged.world.people[i].job = marketJob
            staged.world.people[i].workedToday = workedToday
            staged.world.people[i].job?.finished = true
            staged.world.people[i].visitorReturningHome = true
            staged.collectingZeroFractionArrivals = collectingZeroFractionArrivals
            if let homeJourney {
                staged.world.people[i].journey = homeJourney
            } else if position != home.position {
                staged.world.people[i].journey = nil
                staged.send(i, to: home.position, purpose: .home)
                guard staged.world.people[i].residentBusTrip != nil ||
                        staged.world.people[i].journey != nil else { continue }
            } else {
                staged.world.people[i].journey = nil
                staged.arriveHome(i, allowErrand: false)
            }
            guard staged.world.failure == nil else {
                world.simulationError = "Cannot deliver departing seller's market property."
                return
            }
            world = staged.world
            pendingZeroFractionArrivals += staged.pendingZeroFractionArrivals
        }
        // A seller may have no offer (for example it was already settled).
        // Once the original trip is over, send their existing carried
        // property home through the ordinary physical-arrival path.
        let offered = Set(world.allMarketOffers.map(\.sellerID))
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            let person = world.people[i]
            guard !person.isDead, person.job?.kind == .market, person.job?.finished == true,
                  person.visitorReturningHome == true, person.residentBusTrip == nil,
                  person.newspaperFoodTrip == nil,
                  !pendingZeroFractionArrivals.contains(person.id),
                  person.journey == nil, !offered.contains(person.id),
                  let position = person.position,
                  let home = world.houses.first(where: { $0.id == person.homeID }) else { continue }
            if position == home.position {
                arriveHome(i, allowErrand: false)
            } else if route(position, home.position) != nil ||
                        residentBusPlan(from: position, to: home.position) != nil {
                send(i, to: home.position, purpose: .home)
            }
            if world.failure != nil { return }
        }
    }

    /// Call before a seller abandons the market task, while their position and
    /// outgoing journey still describe where their reserved goods are.
}
