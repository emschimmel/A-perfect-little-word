import Foundation

extension GameEngine {
    func startJourneys(onlyResidentIDs: Set<ID>? = nil, prepareMarkets: Bool = true,
                       planBusDeparture: Bool = true) {
        if prepareMarkets {
            let pending = (world.marketDays ?? []).map { day -> World.MarketDay in
                var old = day
                old.offers = day.offers.filter { offer in
                    world.people.contains {
                        $0.id == offer.sellerID &&
                            (returningMarketSeller($0) ||
                             ($0.job?.kind == .market && $0.job?.finished == true &&
                              ($0.visitorReturningHome == true ||
                               $0.residentBusTrip?.purpose == .home)) ||
                             ($0.job?.kind == .market && $0.newspaperFoodTrip != nil) ||
                             $0.job?.divineMarket != nil)
                    }
                }
                return old
            }.filter { !$0.offers.isEmpty }
            let returning = world.people.indices.filter {
                world.people[$0].job?.kind == .market && world.people[$0].job?.finished == true
            }
                .map { ($0, world.people[$0].job) }
            for (i, _) in returning { world.people[i].job = nil }
            prepareMarketDay()
            for (i, job) in returning { world.people[i].job = job }
            for old in pending {
                if let d = world.marketDays?.firstIndex(where: { $0.buildingID == old.buildingID }) {
                    world.marketDays?[d].offers.append(contentsOf: old.offers)
                    if old.offers.contains(where: { offer in
                        world.people.contains {
                            $0.id == offer.sellerID &&
                                ($0.job?.divineMarket != nil || $0.newspaperFoodTrip != nil)
                        }
                    }), var day = world.marketDays?[d],
                       let market = world.buildings.first(where: { $0.id == day.buildingID }) {
                        recalculateMarketClosing(&day, market: market)
                        world.marketDays?[d] = day
                    }
                } else {
                    var day = old
                    if day.offers.contains(where: { offer in
                        world.people.contains { $0.id == offer.sellerID && $0.job?.divineMarket != nil }
                    }) {
                        day.queenShoppingDone = false
                        day.opened = false
                        day.dynamicStalls = true
                        if let market = world.buildings.first(where: { $0.id == day.buildingID }) {
                            recalculateMarketClosing(&day, market: market)
                            if let outward = route(world.main.position, market.position),
                               let back = route(market.position, world.main.position),
                               queenCanReachFirstMarket(close: day.closeMinute,
                                   outwardMinutes: Int(ceil(outward.minutes)),
                                   returnMinutes: Int(ceil(back.minutes))) {
                                day.queenArrival = day.closeMinute - Balance.queenArrivalBeforeClose
                                day.queenReturn = day.closeMinute - Balance.queenShoppingBeforeClose +
                                    Int(ceil(back.minutes)) + Balance.bridgeTransitionMinutes
                            }
                        }
                    }
                    world.marketDays = (world.marketDays ?? []) + [day]
                }
            }
            world.marketDays?.sort { $0.buildingID < $1.buildingID }
            planQueenMarketDay()
        }
        for i in world.people.indices where world.people[i].job != nil && !world.people[i].isDead &&
            world.people[i].newspaperFoodTrip == nil &&
            world.people[i].residentBusTrip == nil &&
            !(world.people[i].job?.kind == .market && world.people[i].job?.finished == true) &&
            !returningVisitorOrder(world.people[i]) && world.people[i].job?.divineCraft == nil &&
            world.people[i].job?.divineGathering == nil && world.people[i].job?.divineFarm == nil &&
            world.people[i].job?.divineMarket == nil &&
            world.people[i].job?.divineSchool == nil &&
            !(world.people[i].job?.divineConstruction != nil && world.people[i].job?.finished != true) {
            if let onlyResidentIDs, !onlyResidentIDs.contains(world.people[i].id) { continue }
            guard let home = world.houses.first(where: { $0.id == world.people[i].homeID }) else { continue }
            world.people[i].position = home.position
            // D-724: restaurant opens 16:00; workers leave later.
            if world.people[i].job?.kind == .restaurant { continue }
            if let id = world.people[i].job?.buildingID,
               let building = world.buildings.first(where: { $0.id == id }) ?? (world.firstMarketProject?.building.id == id ? world.firstMarketProject?.building : nil) ?? world.constructionProject(id: id)?.building {
                if planBusDeparture,
                   let minute = plannedBusCommuteDeparture(from: home.position, to: building.position) {
                    world.people[i].plannedBusDeparture = .init(day: world.day, minute: minute, workplaceID: id)
                    continue
                }
                send(i, to: building.position, purpose: .workplace)
            }
        }
    }

    func departForPlannedBusCommutes() {
        for i in world.people.indices {
            guard let planned = world.people[i].plannedBusDeparture,
                  planned.day < world.day || (planned.day == world.day && planned.minute <= world.minute) else { continue }
            world.people[i].plannedBusDeparture = nil
            guard planned.day == world.day, !world.people[i].isDead,
                  world.people[i].job?.buildingID == planned.workplaceID,
                  world.people[i].job?.finished == false,
                  world.people[i].journey == nil, world.people[i].residentBusTrip == nil,
                  !hasOngoingSpecialWork(world.people[i]),
                  let home = world.houses.first(where: { $0.id == world.people[i].homeID }),
                  world.people[i].position == home.position else { continue }
            startJourneys(onlyResidentIDs: [world.people[i].id], prepareMarkets: false,
                          planBusDeparture: false)
        }
    }

    func send(_ i: Int, to destination: GridPoint, purpose: World.Journey.Purpose, target: ID? = nil) {
        guard let start = world.people[i].position else { return }
        if world.people[i].residentBusTrip == nil,
           let plan = residentBusPlan(from: start, to: destination) {
            let absoluteDeadline = Double(world.minute) + plan.boardingDeadline
            let daysUntilBoarding = Int(absoluteDeadline / Double(Balance.minutesPerDay))
            world.people[i].residentBusTrip = .init(
                originStopID: plan.originStopID,
                destinationStopID: plan.destinationStopID,
                destination: destination,
                phase: .approaching,
                purpose: purpose,
                targetID: target,
                boardingDay: world.day + daysUntilBoarding,
                boardingMinute: absoluteDeadline - Double(daysUntilBoarding * Balance.minutesPerDay),
                busIndex: plan.busIndex)
            world.people[i].journey = World.Journey(purpose: purpose, points: plan.approach.points, targetID: target)
            return
        }
        guard let path = route(start, destination) else { return }
        world.people[i].journey = World.Journey(purpose: purpose, points: path.points, targetID: target)
    }

    func discover(_ i: Int) {
        guard let position = world.people[i].position, let job = world.people[i].job,
              let kind = job.kind.objectKind else { return }
        // Level-zero divine gatherers use the level-one sight formula without
        // changing their actual skill or the ordinary skill rules.
        let sightSkill = job.visitorGatheringOrder == true
            ? max(job.skill, Balance.minimumWorkSkill) : job.skill
        guard let radius = WorkRules.sightRadius(effectiveSkill: sightSkill) else { return }
        let ids = world.gatherables.filter {
            $0.kind == kind && hypot(Double($0.position.x - position.x), Double($0.position.y - position.y)) <= radius
        }.map(\.id).sorted()
        for id in ids where !world.people[i].knownObjects.contains(id) { world.people[i].knownObjects.append(id) }
        world.people[i].knownObjects.sort()
    }

    func chooseObject(_ i: Int) {
        guard let position = world.people[i].position, let job = world.people[i].job,
              let kind = job.kind.objectKind,
              let home = world.houses.first(where: { $0.id == world.people[i].homeID }) else { return }
        discover(i)
        let known = world.gatherables.filter { $0.kind == kind && world.people[i].knownObjects.contains($0.id) }
        // D-427 Q26: exploration heads towards the nearest unknown object.
        let remaining = max(0, Balance.objectsPerWorkday - world.people[i].collectedToday)
        guard remaining > 0 else { send(i, to: home.position, purpose: .home); return }
        let gathering = known.count >= remaining ||
            (world.people[i].collectedToday > 0 && world.people[i].collectedKind == kind)
        let objects = gathering ? known : world.gatherables.filter { $0.kind == kind && !world.people[i].knownObjects.contains($0.id) }
        let candidates = objects.compactMap { object -> (World.Gatherable, Double)? in
            guard let outward = residentTravelMinutes(from: position, to: object.position,
                                                      departingAt: world.minute),
                  outward.isFinite, outward >= 0,
                  outward <= Double(Balance.dinnerMinute - world.minute) else { return nil }
            let afterGathering = world.minute + Int(ceil(outward)) + Balance.gatheringMinutesPerObject
            guard afterGathering <= Balance.dinnerMinute,
                  let back = residentTravelMinutes(from: object.position, to: home.position,
                                                   departingAt: afterGathering),
                  back.isFinite, back >= 0,
                  Double(afterGathering) + back <= Double(Balance.dinnerMinute) else { return nil }
            return (object, outward)
        }.sorted { $0.1 == $1.1 ? $0.0.id < $1.0.id : $0.1 < $1.1 }
        guard let next = candidates.first else { send(i, to: home.position, purpose: .home); return }
        if gathering {
            recordFarmSettlementWork(i, job: job, qualifies: false)
        }
        send(i, to: next.0.position, purpose: gathering ? .target : .exploration, target: next.0.id)
    }

    /// Settles the collected fraction-0 home arrivals together with market
    /// pickups that arrived at fraction 0 (all pickups when `includeAllPickups`).
    func settlePendingZeroFractionArrivals(includeAllPickups: Bool = false) {
        let ids = pendingZeroFractionArrivals
        pendingZeroFractionArrivals = []
        var events: [(index: Int, elapsed: Double)] = []
        var pickupIDs = Set<ID>()
        for id in ids {
            guard let index = world.people.firstIndex(where: { $0.id == id }) else {
                world.simulationError = "Home arrival resident \(id) is missing."
                return
            }
            events.append((index, 0.0))
        }
        var remaining: [(id: ID, elapsed: Double)] = []
        for pickup in pendingMarketPickups {
            if pickup.elapsed == 0 || includeAllPickups {
                guard let index = world.people.firstIndex(where: { $0.id == pickup.id }) else {
                    world.simulationError = "Market pickup resident \(pickup.id) is missing."
                    return
                }
                events.append((index, pickup.elapsed))
                pickupIDs.insert(pickup.id)
            } else {
                remaining.append(pickup)
            }
        }
        pendingMarketPickups = remaining
        guard !events.isEmpty else { return }
        settleHomeArrivals(events, allowErrand: false, pickups: pickupIDs)
    }

    /// D-617: every `.home` arrival of this minute, in chronological order of
    /// arrival fraction (then ID). Arrivals with an exactly equal fraction form
    /// one group: all goods are delivered first (rerouted or forwarded
    /// residents are not arrivals), then owed dinners are served per household
    /// (D-161), then errands begin. The whole group is atomic on a copy.
    func settleHomeArrivals(_ arrivals: [(index: Int, elapsed: Double)], allowErrand: Bool,
                            pickups: Set<ID> = []) {
        guard arrivals.allSatisfy({ world.people.indices.contains($0.index) &&
            $0.elapsed.isFinite && (0...1).contains($0.elapsed) }),
              Set(arrivals.map(\.index)).count == arrivals.count else {
            world.simulationError = "Invalid or duplicate home arrival."
            return
        }
        let ordered = arrivals.sorted {
            $0.elapsed == $1.elapsed ? world.people[$0.index].id < world.people[$1.index].id : $0.elapsed < $1.elapsed
        }
        var first = 0
        while first < ordered.count {
            var end = first + 1
            while end < ordered.count && ordered[end].elapsed == ordered[first].elapsed { end += 1 }
            let staged = GameEngine(world: world)
            staged.world = world
            staged.stagingHomeArrival = true
            var pickupJobs: [ID: World.Job] = [:]
            for event in ordered[first..<end] {
                guard !staged.world.people[event.index].isDead else { continue }
                let personID = staged.world.people[event.index].id
                if pickups.contains(personID), let job = staged.world.people[event.index].job {
                    // Market pickup: deliver inputs like any home arrival; the
                    // market job is restored after the group's dinners.
                    pickupJobs[personID] = job
                    staged.world.people[event.index].visitorReturningHome = true
                }
                staged.arriveHome(event.index, allowErrand: allowErrand, deferDinner: true)
                guard staged.world.failure == nil else {
                    world.simulationError = staged.world.failure
                    return
                }
            }
            // Only residents who really ended at home are arrivals; a reroute
            // to a moved home or a hand-over to another house starts a journey.
            let atHome = ordered[first..<end].map(\.index).filter {
                let person = staged.world.people[$0]
                return person.position == nil && person.journey == nil && !person.isDead &&
                    person.visitorDeferredDinnerDay != nil
            }
            // Movement for the whole minute is already calculated; later
            // arrivals must not be eligible cooks for an earlier meal.
            let laterArrivals = Set(ordered[end...].map { staged.world.people[$0.index].id })
            staged.serveSimultaneousDeferredDinners(atHome, excludingCookingResidents: laterArrivals)
            guard staged.world.failure == nil else {
                world.simulationError = staged.world.failure
                return
            }
            if !staged.world.gameOver {
                // Pickup continuation: only after the dinner is settled, and
                // never for a resident who died on arrival.
                for event in ordered[first..<end] {
                    let i = event.index
                    let person = staged.world.people[i]
                    guard let job = pickupJobs[person.id], let order = job.divineMarket,
                          !person.isDead, person.position == nil, person.journey == nil else { continue }
                    if let message = staged.continueMarketPickup(i, job: job, order: order) {
                        world.simulationError = message
                        return
                    }
                    if staged.world.gameOver { break }
                }
            }
            if !staged.world.gameOver {
                let due = staged.errandDueAfterGroup
                for event in ordered[first..<end] {
                    let person = staged.world.people[event.index]
                    guard due.contains(person.id), !person.isDead,
                          person.position == nil, person.journey == nil else { continue }
                    staged.beginFoodErrand(event.index)
                    guard staged.world.failure == nil else {
                        world.simulationError = staged.world.failure
                        return
                    }
                    staged.beginAfterSchoolGathering(event.index)
                    guard staged.world.failure == nil else {
                        world.simulationError = staged.world.failure
                        return
                    }
                    if staged.world.gameOver { break }
                }
            }
            world = staged.world
            if world.gameOver { return }
            first = end
        }
    }

    /// `deferDinner`: deliver goods but leave dinner and errand pending so a
    /// simultaneous arrival group can settle together (D-617/D-161, see
    /// `settleHomeArrivals`).
    func arriveHome(_ i: Int, allowErrand: Bool = true, deferDinner: Bool = false) {
        if collectingZeroFractionArrivals, !stagingHomeArrival, !deferDinner {
            // D-617: settle with the other fraction-0 arrivals of this minute.
            pendingZeroFractionArrivals.append(world.people[i].id)
            return
        }
        if !stagingHomeArrival {
            let staged = GameEngine(world: world)
            staged.world = world
            staged.stagingHomeArrival = true
            staged.arriveHome(i, allowErrand: allowErrand, deferDinner: deferDinner)
            guard staged.world.failure == nil else {
                world.simulationError = staged.world.failure
                return
            }
            world = staged.world
            errandDueAfterGroup += staged.errandDueAfterGroup
            return
        }
        // A seller may have moved during a return trip. Convert the old offer
        // to carried property before handling arrival at the old destination.
        let sellerID = world.people[i].id
        let sellerHomeID = world.people[i].homeID
        let movedSeller = world.people[i].job?.kind == .market &&
           world.allMarketOffers.contains(where: {
               $0.sellerID == sellerID && $0.houseID != sellerHomeID
           })
        if movedSeller {
            guard stageMarketWorkInterruption(residentID: world.people[i].id) else {
                world.simulationError = "Cannot preserve moved seller's market property on arrival."
                return
            }
            world.people[i].job?.finished = true
            world.people[i].visitorReturningHome = true
        }
        let person = world.people[i]
        // A move can change home while a previously planned return is in
        // progress. Carried market property cannot be delivered at the old
        // destination merely because the saved journey ended there.
        // Any arrival that is not at the CURRENT home position (a move during
        // the trip, also across midnight) continues to the current home instead
        // of vanishing at the old location; this holds with or without carried
        // property, owed dinner or visitor flag. Market sellers with an offer
        // elsewhere were already converted above (movedSeller).
        if let home = world.houses.first(where: { $0.id == person.homeID }),
           let position = person.position, position != home.position {
            guard route(position, home.position) != nil ||
                    residentBusPlan(from: position, to: home.position) != nil else {
                world.simulationError = "Resident cannot continue to the current home: home unreachable."
                return
            }
            send(i, to: home.position, purpose: .home)
            return
        }
        if person.homeID != nil {
            world.applyPendingHouseStorageMoods(personID: person.id)
            if world.failure != nil { return }
        }
        // D-725: the owner's leftovers are delivered only on physical arrival.
        // TODO(design): recovery when a carrier moves away from the owner
        // household, dies, or cannot complete this journey.
        if let stock = (world.restaurantStocks ?? []).first(where: { stock in
            stock.contributions.contains { contribution in
                contribution.carrierID == person.id &&
                    (contribution.phase == .toHome || contribution.phase == .toRestaurant) &&
                    world.houses.contains { $0.id == contribution.houseID &&
                        (person.position == nil || person.position == $0.position) }
            }
        }) {
            if case .failure(let error) = completeRestaurantFoodReturn(
                restaurantID: stock.restaurantID, carrierID: person.id) {
                world.simulationError = "Cannot return restaurant food: \(error)"
                return
            }
        }
        let offerHouse = person.job?.kind == .market ? world.allMarketOffers.first {
            $0.sellerID == person.id && $0.houseID != person.homeID
        }?.houseID : nil
        let deliveryHouse = offerHouse.flatMap { id in
            world.houses.first { $0.id == id && $0.position == person.position }?.id
        } ?? person.homeID
        guard let deliveryIndex = world.houses.firstIndex(where: { $0.id == deliveryHouse }) else {
            world.simulationError = "Resident cannot deliver carried goods without a household."
            return
        }
        guard canDeliverFarmSettlement(i, houseIndex: deliveryIndex) else {
            world.simulationError = "Cannot deliver interrupted farm food for resident \(person.id)."
            return
        }
        guard settleCarriedCraftOutputs(i, houseIndex: deliveryIndex) else {
            world.simulationError = "Cannot deliver interrupted craft output for resident \(person.id)."
            return
        }
        guard deliverVisitorGifts(for: i, to: deliveryHouse) else { return }
        deliverFarmSettlement(i, houseIndex: deliveryIndex)
        guard deliverOrdinaryCarriedProperty(i, houseIndex: deliveryIndex) else {
            world.simulationError = "Cannot deliver carried property for resident \(person.id)."
            return
        }
        guard deliverCarriedMarketProperty(i, houseIndex: deliveryIndex) else {
            world.simulationError = "Cannot deliver carried market property for resident \(person.id)."
            return
        }
        settleSeller(i)
        if deliveryHouse != person.homeID, let home = world.houses.first(where: { $0.id == person.homeID }) {
            world.people[i].job?.finished = true
            send(i, to: home.position, purpose: .home)
            return
        }
        if world.minute < Balance.restaurantCloseMinute,
           person.job?.kind == .restaurant, person.job?.finished == false,
           let plan = world.allRestaurantBreakfastPlans.first(where: {
               $0.day == world.day && $0.restaurantID == person.job?.buildingID
           }),
           plan.contributions.contains(where: {
               $0.carrierID == person.id && $0.houseID == person.homeID
           }),
           ((world.restaurantStocks ?? []).first(where: { $0.restaurantID == plan.restaurantID }).map { stock in
               stock.contributions.contains {
                   $0.carrierID == person.id && $0.houseID == person.homeID && $0.phase == .reservedAtHome
               }
           } ?? true) {
            world.people[i].position = nil
            return
        }
        world.people[i].position = nil
        world.people[i].job?.finished = true
        world.people[i].job?.divineFarm = nil
        world.people[i].job?.divineMarket = nil
        let visitorReturn = world.people[i].visitorReturningHome == true
        world.people[i].visitorReturningHome = nil
        // A later divine order can interrupt a visitor return after dinner.
        // The owed meal survives that order and is served on actual arrival.
        if deferDinner {
            // D-617 group arrival: dinner and errand wait for the group's settlement.
            if allowErrand && !visitorReturn { errandDueAfterGroup.append(world.people[i].id) }
            return
        }
        if world.people[i].visitorDeferredDinnerDay != nil { serveDeferredVisitorDinner(i) }
        // A deferred dinner can fail the simulation, kill the resident or end
        // the game; no errand may start after that.
        guard world.failure == nil, !world.gameOver, !world.people[i].isDead else { return }
        if allowErrand && !visitorReturn {
            beginFoodErrand(i)
            beginAfterSchoolGathering(i)
        }
    }

    /// Remove an already validated object, including shared D-393 knowledge and
    /// D-62 replenishment bookkeeping. Resident-specific rewards remain separate.
    func removeGatherable(at objectIndex: Int) {
        let object = world.gatherables[objectIndex]
        world.gatherables.remove(at: objectIndex)
        for j in world.people.indices { world.people[j].knownObjects.removeAll { $0 == object.id } }
        if !world.collectedKinds.contains(object.kind) { world.collectedKinds.append(object.kind) }
    }

    func collect(_ i: Int, id: ID) {
        guard let objectIndex = world.gatherables.firstIndex(where: { $0.id == id }),
              let job = world.people[i].job, let kind = job.kind.objectKind,
              world.gatherables[objectIndex].kind == kind else { return }
        let previous = world.people[i].sameDayGatheringDay == world.day
            ? max(world.people[i].collectedToday, world.people[i].sameDayGatheringCount ?? 0)
            : world.people[i].collectedToday
        guard previous >= 0 else {
            world.simulationError = "Invalid daily gathering count for resident \(world.people[i].id)."
            return
        }
        guard previous < Balance.objectsPerWorkday else {
            world.people[i].collectedToday = previous
            return
        }
        let baseYield = kind.fullDayYield / Balance.objectsPerWorkday
        guard let yield = residentWorkOutput(baseYield, person: world.people[i]) else { return }
        guard carryFruit(from: kind == .tree ? world.gatherables[objectIndex].fruitTree : nil, by: i) else {
            world.simulationError = "Cannot record gathered fruit for resident \(world.people[i].id)."
            return
        }
        removeGatherable(at: objectIndex)
        world.people[i].collectedToday = previous + 1
        world.people[i].sameDayGatheringDay = world.day
        world.people[i].sameDayGatheringCount = previous + 1
        world.people[i].collectedKind = kind
        world.people[i].workedToday = true
        recordFarmSettlementWork(i, job: job, qualifies: true)
        if let tool = toolKind(for: job.kind) { useTool(i, kind: tool) }
        world.people[i].carriedResource = kind.resource
        let relevantSkill = skill(world.people[i], job.kind.skill)
        world.refreshOverstockMood(personID: world.people[i].id, homeID: world.people[i].homeID, resource: kind.resource, relevantSkillLevel: relevantSkill)
        if kind.resource == .food {
            let foodKind: FoodKind = kind == .wildAnimal ? .meat : .vegetables
            guard addCarriedFood(yield, of: foodKind, to: i) else {
                world.simulationError = "Cannot record gathered food for resident \(world.people[i].id)."
                return
            }
        } else {
            world.people[i].carriedAmount += yield
        }
        recordDailyProduction(for: i, resource: kind.resource, amount: yield)
        if world.rng.nextUnit() < Balance.chestChance {
            var recipient = EventFact(key: "recipient", text: world.main.name, number: nil, entityID: world.main.id)
            if let h = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }) {
                creditHouseholdBudget(houseID: world.houses[h].id, amount: Balance.chestCoins)
                recipient = EventFact(key: "recipient", text: world.houses[h].name, number: nil, entityID: world.houses[h].id)
            } else { world.queenEarned += Balance.chestCoins }
            emit(.gatheringChest, severity: .normal, person: world.people[i], count: Balance.chestCoins, details: [recipient])
        }
    }

}
