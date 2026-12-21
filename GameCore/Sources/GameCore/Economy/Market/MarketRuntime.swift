import Foundation

extension GameEngine {
    func advanceMarketMinute() {
        refreshMarketStalls(force: false)
        if world.minute == Balance.workStartMinute {
            for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) where !world.people[i].isDead && world.people[i].job == nil {
                beginFoodErrand(i)
            }
        }
        for d in 0..<(world.marketDays?.count ?? 0) {
            world.activeMarketDay = d
            advanceMarketDayMinute()
        }
        world.activeMarketDay = nil
    }

    func advanceMarketDayMinute() {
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
                day.offers[i].remaining -= quantity
                day.offers[i].sold += quantity
                day.offers[i].proceeds += price
                recordSellerEarnings(sellerID: day.offers[i].sellerID, amount: price)
                world.queenSpent += price
                world.queenSpentToday += price
                switch day.offers[i].resource {
                case .food:
                    day.queenFood += quantity
                case .wood: day.queenWood += 1
                case .iron: day.queenIron += 1
                case .stone: day.queenStone += 1
                case .luxury:
                    if let tool = day.offers[i].tool { day.queenTools.append(tool) }
                    else if let item = day.offers[i].farmItem { day.queenFarmItems = (day.queenFarmItems ?? []) + [item] }
                    else if let product = day.offers[i].product { adjustProducts(&day.queenProducts, product: product, amount: 1) }
                    else { day.queenBricks += 1 }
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
        guard let day = (world.marketDays ?? []).first(where: { $0.buildingID == marketID }),
              let market = world.buildings.first(where: { $0.id == marketID }),
              time >= Double(Balance.workStartMinute),
              time <= Double(day.closeMinute - Balance.queenShoppingBeforeClose) else { return }
        let sellers = day.offers.compactMap { offer -> (Int, Double)? in
            guard let i = world.people.firstIndex(where: { $0.id == offer.sellerID }),
                  !world.people[i].isDead, world.people[i].job?.kind == .market,
                  world.people[i].job?.finished == false, world.people[i].journey == nil,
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
            else if let product = item.product { addNamedProductToHouse(h, product: product, amount: item.remaining) }
            else { world.houses[h].bricks += item.remaining }
        }
        creditHouseholdBudget(houseID: world.houses[h].id, amount: item.proceeds)
        offer.remaining = 0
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
        let departures: [(Int, Bool)] = (world.marketDays ?? []).flatMap { day in
            day.offers.compactMap { offer in
                guard offer.remaining > 0,
                      let i = world.people.firstIndex(where: { $0.id == offer.sellerID }),
                      !world.people[i].isDead, world.people[i].job?.kind == .market,
                      world.people[i].job?.divineMarket == nil,
                      world.people[i].job?.finished == false,
                      let market = world.buildings.first(where: { $0.id == day.buildingID }) else { return nil }
                let person = world.people[i]
                let failedDeparture = person.journey == nil && person.position != market.position
                let closing = world.minute >= day.closeMinute
                guard failedDeparture || closing else { return nil }
                return (i, person.journey?.purpose == .workplace)
            }
        }.sorted { world.people[$0.0].id < world.people[$1.0].id }

        for (i, returningFromJourney) in departures {
            guard let home = world.houses.first(where: { $0.id == world.people[i].homeID }),
                  let position = world.people[i].position,
                  let path = route(position, home.position) else {
                world.simulationError = "Cannot return interrupted market seller \(world.people[i].id) home"
                return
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
                    var reverse = World.Journey(purpose: .home, points: [journey.points[journey.next]] + path.points)
                    reverse.remainingOnEdge = back
                    homeJourney = reverse
                }
            }
            if homeJourney == nil, path.points.count > 1 {
                homeJourney = World.Journey(purpose: .home, points: path.points)
            }
            let staged = GameEngine(world: world)
            staged.world = world
            guard staged.stageMarketWorkInterruption(residentID: world.people[i].id) else {
                world.simulationError = "Cannot preserve departing seller's market property."
                return
            }
            staged.world.people[i].job?.finished = true
            staged.world.people[i].visitorReturningHome = true
            staged.collectingZeroFractionArrivals = collectingZeroFractionArrivals
            if let homeJourney {
                staged.world.people[i].journey = homeJourney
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
    }

    /// Call before a seller abandons the market task, while their position and
    /// outgoing journey still describe where their reserved goods are.
}
