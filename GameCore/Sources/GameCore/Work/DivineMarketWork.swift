import Foundation

extension World {
    /// State needed to resume a D-597/D-598 order without reconstructing the
    /// number of minutes worked or the resident's position from the clock.
    struct DivineMarket: Codable, Sendable {
        enum Phase: String, Codable, Sendable {
            case collecting, travelling, working
        }

        var cutoff: Int
        var phase: Phase
        var workedMinutes: Int
    }
}

extension GameEngine {
    /// D-432/D-587: an active divine order reserves one sale place during
    /// pickup and travel. Ordinary sellers occupy places only when actually
    /// assigned a stall. Count IDs, not offers, so a present divine seller
    /// cannot occupy two places in the count.
    func divineMarketOccupancy(_ marketID: ID, excluding residentID: ID) -> Int {
        let ordered = world.people.filter {
            $0.id != residentID && !$0.isDead && $0.job?.kind == .market &&
                $0.job?.buildingID == marketID && $0.job?.finished == false &&
                $0.job?.divineMarket != nil
        }.map(\.id)
        let present = (world.marketDays ?? []).filter { $0.buildingID == marketID }
            .flatMap(\.offers).filter { offer in
                offer.sellerID != residentID && offer.remaining > 0 && offer.stall != nil &&
                    world.people.contains {
                        $0.id == offer.sellerID && !$0.isDead &&
                            $0.job?.kind == .market && $0.job?.finished == false
                    }
            }.map(\.sellerID)
        return Set(ordered + present).count
    }

    /// Prepare a reservation without committing the detached offer. The caller
    /// must attach `offer` to the market day before committing `world`.
    struct DivineMarketPickupStock {
        let world: World
        let offer: World.MarketOffer
    }

    enum DivineMarketPickupResult {
        case stock(DivineMarketPickupStock)
        case noStock
        case failure(String)
    }

    func stagedDivineMarketPickupStock(residentID: ID) -> DivineMarketPickupResult {
        let staged = GameEngine(world: world)
        staged.world = world
        guard staged.world.failure == nil,
              let i = staged.world.people.firstIndex(where: { $0.id == residentID }),
              !staged.world.people[i].isDead,
              staged.world.people[i].job?.kind == .market,
              staged.world.people[i].job?.divineMarket?.phase == .collecting,
              let h = staged.world.houses.firstIndex(where: { $0.id == staged.world.people[i].homeID }),
              staged.world.houses[h].food >= 0, staged.world.houses[h].wood >= 0,
              staged.world.houses[h].iron >= 0, staged.world.houses[h].stone >= 0,
              staged.world.houses[h].bricks >= 0, staged.world.houses[h].goods >= 0,
              staged.world.houses[h].nails >= 0,
              (staged.world.houses[h].identifiedGoods ?? []).allSatisfy({ $0.quantity > 0 }),
              let home = staged.world.houses.first(where: { $0.id == staged.world.people[i].homeID }),
              staged.world.people[i].position == home.position,
              staged.world.people[i].journey == nil,
              !staged.world.allMarketOffers.contains(where: { $0.sellerID == residentID }) else {
            return .failure("Invalid market pickup state for resident \(residentID).")
        }
        guard staged.marketOfferResource(h) != nil else { return .noStock }
        guard let offer = staged.reserveMarketOffer(for: i),
              offer.remaining > 0, offer.proceeds == 0, staged.world.failure == nil,
              staged.world.houses[h].food >= 0, staged.world.houses[h].wood >= 0,
              staged.world.houses[h].iron >= 0, staged.world.houses[h].stone >= 0,
              staged.world.houses[h].bricks >= 0, staged.world.houses[h].goods >= 0,
              staged.world.houses[h].nails >= 0,
              (staged.world.houses[h].identifiedGoods ?? []).allSatisfy({ $0.quantity > 0 }) else {
            return .failure("Cannot reserve market pickup stock for resident \(residentID).")
        }
        return .stock(.init(world: staged.world, offer: offer))
    }

    /// One full unit is the ordinary market workday. Count actual work,
    /// never travel, across day boundaries. A work unit already begun before
    /// the cutoff completes, including D-597's late first unit.
    func advanceDivineMarketWorkClock(_ order: inout World.DivineMarket, now: Int) -> Bool? {
        guard order.phase == .working, order.workedMinutes >= 0,
              Balance.residentWorkdayMinutes > 0 else { return nil }
        let (minutes, overflow) = order.workedMinutes.addingReportingOverflow(1)
        guard !overflow else { return nil }
        order.workedMinutes = minutes
        return now >= order.cutoff && minutes % Balance.residentWorkdayMinutes == 0
    }

    /// Advances a saved order independently of the ordinary daytime loop.
    @discardableResult
    func advanceDivineMarketMinute(onlyResidentID: ID? = nil) -> [(ID, Double)] {
        let now = (world.day - 1) * Balance.minutesPerDay + world.minute
        let indices = world.people.indices.sorted { world.people[$0].id < world.people[$1].id }
        var sellerArrivals: [(ID, Double)] = []
        for i in indices {
            if let onlyResidentID, world.people[i].id != onlyResidentID { continue }
            guard !world.people[i].isDead, let job = world.people[i].job,
                  !job.finished, var order = job.divineMarket else { continue }
            var arrivalTime = Double(world.minute)
            var arrivalFraction = 0.0
            if var journey = world.people[i].journey {
                guard journey.purpose == .workplace, !delayedBySlip(world.people[i]) else { continue }
                var time = 1.0
                while journey.next < journey.points.count && time > 0 {
                    if journey.remainingOnEdge == 0 {
                        journey.remainingOnEdge = world.journeyStepMinutes(journey, at: journey.next - 1)
                    }
                    let step = min(time, journey.remainingOnEdge)
                    time -= step
                    journey.remainingOnEdge -= step
                    if journey.remainingOnEdge < 1e-10 {
                        journey.remainingOnEdge = 0
                        world.people[i].position = journey.points[journey.next]
                        journey.next += 1
                    }
                }
                if journey.next < journey.points.count {
                    world.people[i].journey = journey
                    continue
                }
                arrivalFraction = 1 - time
                arrivalTime = Double(world.minute) + arrivalFraction
                world.people[i].journey = nil
            }
            switch order.phase {
            case .collecting:
                guard !world.allMarketOffers.contains(where: { $0.sellerID == world.people[i].id }) else {
                    world.simulationError = "Market pickup already has a reservation for resident \(world.people[i].id)."
                    continue
                }
                guard let home = world.houses.first(where: { $0.id == world.people[i].homeID }),
                      let position = world.people[i].position else {
                    world.simulationError = "Market pickup household missing for resident \(world.people[i].id)."
                    continue
                }
                if position != home.position {
                    guard let path = route(position, home.position) else {
                        world.simulationError = "Market pickup household unreachable for resident \(world.people[i].id)."
                        continue
                    }
                    world.people[i].journey = World.Journey(purpose: .workplace, points: path.points)
                    continue
                }
                // D-617: inputs already earned reach the current household as
                // a home arrival, ordered by arrival fraction with all other
                // arrivals; dinner is settled before the stock reservation
                // (`continueMarketPickup`).
                if onlyResidentID == nil {
                    pendingMarketPickups.append((id: world.people[i].id, elapsed: arrivalFraction))
                } else {
                    settleHomeArrivals([(index: i, elapsed: 0)], allowErrand: false,
                                       pickups: [world.people[i].id])
                }
                continue
            case .travelling:
                guard let market = world.buildings.first(where: {
                    $0.id == job.buildingID && $0.type == .market
                }), world.people[i].position == market.position else {
                    world.simulationError = "Market destination missing for resident \(world.people[i].id)."
                    continue
                }

                order.phase = .working
                world.people[i].job?.divineMarket = order
                if world.minute > departureMinute && world.minute <= Balance.dinnerMinute {
                    sellerArrivals.append((world.people[i].id, arrivalTime))
                }
            case .working:
                guard world.buildings.contains(where: {
                    $0.id == job.buildingID && $0.type == .market && $0.position == world.people[i].position
                }), let offer = world.allMarketOffers.first(where: { $0.sellerID == world.people[i].id }),
                    world.allMarketOffers.filter({ $0.sellerID == world.people[i].id }).count == 1 else {
                    world.simulationError = "Market work or its reservation is missing for resident \(world.people[i].id)."
                    continue
                }
                guard let complete = advanceDivineMarketWorkClock(&order, now: now) else {
                    world.simulationError = "Invalid market work clock for resident \(world.people[i].id)."
                    continue
                }
                // D-270/D-287/D-594: even a late unit without a sale counts
                // when actual goods are offered; keep per-calendar-day
                // attribution across midnight and later interruptions.
                if offer.remaining > 0 {
                    var settlement = world.people[i].residentFarmSettlement ??
                        ResidentFarmSettlement(carriedFood: 0, skillWorkDay: world.day, skillWork: [])
                    settlement.recordWork(day: world.day, skill: .trading, qualifies: true,
                                          workplaceID: job.buildingID, kind: .market)
                    world.people[i].residentFarmSettlement = settlement
                    world.people[i].workedToday = true
                    if let b = world.buildings.firstIndex(where: { $0.id == job.buildingID }) {
                        world.buildings[b].marketWorkedDay = world.day
                    }
                }
                world.people[i].job?.divineMarket = order
                guard complete else { continue }
                let id = world.people[i].id
                let staged = GameEngine(world: world)
                staged.world = world
                guard staged.stageMarketWorkInterruption(residentID: id),
                      let home = staged.world.houses.first(where: { $0.id == staged.world.people[i].homeID }),
                      let position = staged.world.people[i].position,
                      let path = staged.route(position, home.position) else {
                    world.simulationError = "Cannot finish market work for resident \(id)."
                    continue
                }
                staged.world.people[i].job?.finished = true
                staged.world.people[i].visitorReturningHome = true
                // D-617: a zero-distance arrival joins the minute's group.
                staged.collectingZeroFractionArrivals = collectingZeroFractionArrivals
                if path.points.count == 1 {
                    staged.arriveHome(i, allowErrand: false)
                } else {
                    staged.world.people[i].journey = World.Journey(purpose: .home, points: path.points)
                }
                guard staged.world.failure == nil else {
                    world.simulationError = "Cannot deliver market work for resident \(id)."
                    continue
                }
                world = staged.world
                pendingZeroFractionArrivals += staged.pendingZeroFractionArrivals
            }
        }
        return sellerArrivals
    }

    /// Second half of a market pickup after the home arrival (goods delivered,
    /// owed dinner settled): restore the market job, reserve the household
    /// stock and send the seller to the market. Runs on the group's staged
    /// engine; returns an error message, or nil on success (or when the pickup
    /// ends without stock). Death and game over are handled by the caller.
    func continueMarketPickup(_ i: Int, job: World.Job, order orderIn: World.DivineMarket) -> String? {
        var order = orderIn
        let id = world.people[i].id
        guard let home = world.houses.first(where: { $0.id == world.people[i].homeID }) else {
            return "Market pickup household missing for resident \(id)."
        }
        world.people[i].job = job
        world.people[i].position = home.position
        world.people[i].visitorReturningHome = nil
        let pickup: DivineMarketPickupStock
        switch stagedDivineMarketPickupStock(residentID: id) {
        case .stock(let stock):
            pickup = stock
        case .noStock:
            world.people[i].divineSleeping = true
            world.people[i].job?.finished = true
            world.people[i].job?.divineMarket = nil
            world.people[i].position = nil
            return nil
        case .failure(let message):
            return message
        }
        world = pickup.world
        guard let marketID = job.buildingID,
              let market = world.buildings.first(where: { $0.id == marketID && $0.type == .market }),
              let path = route(home.position, market.position),
              let back = route(market.position, home.position) else {
            return "Cannot reach market for resident \(id)."
        }
        var days = world.marketDays ?? []
        if let d = days.firstIndex(where: { $0.buildingID == marketID }) {
            days[d].offers.append(pickup.offer)
            if world.minute < days[d].closeMinute {
                recalculateMarketClosing(&days[d], market: market)
            }
        } else {
            var day = World.MarketDay(
                buildingID: marketID,
                closeMinute: Balance.dinnerMinute - Int(ceil(back.minutes)),
                offers: [pickup.offer], queenArrival: nil, queenReturn: nil,
                queenShoppingDone: false
            )
            day.dynamicStalls = true
            if let outward = route(world.main.position, market.position),
               let queenBack = route(market.position, world.main.position),
               queenCanReachFirstMarket(close: day.closeMinute,
                   outwardMinutes: Int(ceil(outward.minutes)),
                   returnMinutes: Int(ceil(queenBack.minutes))) {
                day.queenArrival = day.closeMinute - Balance.queenArrivalBeforeClose
                day.queenReturn = day.closeMinute - Balance.queenShoppingBeforeClose +
                    Int(ceil(queenBack.minutes)) + Balance.bridgeTransitionMinutes
            }
            days.append(day)
            days.sort { $0.buildingID < $1.buildingID }
        }
        world.marketDays = days
        world.activeMarketDay = nil
        reconsiderFirstQueenMarket()
        order.phase = .travelling
        world.people[i].job?.divineMarket = order
        world.people[i].journey = path.points.count > 1
            ? World.Journey(purpose: .workplace, points: path.points) : nil
        return nil
    }

    struct DivineMarketStart {
        let shortage: Bool
        let returnedRawInput: Int
        let returnedNails: Int
    }

    /// The caller stages interruption and this operation on the same copy.
    func startDivineMarketOrder(
        residentID: ID, marketID: ID
    ) -> Result<DivineMarketStart, ResidentWorkInstructionError> {
        switch prepareDivineMarketOrder(residentID: residentID, marketID: marketID) {
        case .failure(let error): return .failure(error)
        case .success(let setup):
            // Drop preparation's debug scratch frame before advancing into
            // home arrival and stock pickup.
            if setup.arrivesImmediately { advanceDivineMarketMinute(onlyResidentID: residentID) }
            guard world.failure == nil else { return .failure(.simulationFailed) }
            refreshMarketStalls()
            return .success(.init(shortage: world.people[setup.index].divineSleeping == true,
                                  returnedRawInput: setup.raw, returnedNails: setup.nails))
        }
    }

    private func prepareDivineMarketOrder(
        residentID: ID, marketID: ID
    ) -> Result<(index: Int, arrivesImmediately: Bool, raw: Int, nails: Int), ResidentWorkInstructionError> {
        guard let i = world.people.firstIndex(where: { $0.id == residentID }) else {
            return .failure(.residentNotFound)
        }

        guard divineMarketOccupancy(marketID, excluding: residentID) < Balance.marketOfferSlots else {
            return .failure(.workplaceFull)
        }
        let person = world.people[i]
        guard !person.isDead, !person.workedToday, person.schoolAttendedToday != true,
              person.job?.divineConstruction == nil,
              person.visitorReturningHome != true || person.journey?.purpose == .home,
              person.carriedAmount >= 0,
              (person.carriedAmount == 0 && person.carriedResource == nil) ||
                (person.carriedAmount > 0 && person.carriedResource != nil && person.carriedResource != .luxury),
              person.carriedBricks >= 0, (person.carriedUpgradeWood ?? 0) >= 0,
              (person.carriedUpgradeIron ?? 0) >= 0, (person.carriedCraftStone ?? 0) >= 0,
              (person.carriedProducts ?? []).allSatisfy({
                  $0.quantity > 0 &&
                  [.nails, .furniture, .woodDecoration, .ironDecoration, .stoneDecoration].contains($0.product)
              }),
              person.carriedCraftOutputs?.allSatisfy({ Self.validCarriedCraftOutput($0) }) != false,
              !world.allMarketOffers.contains(where: { $0.sellerID == residentID }) else {
            return .failure(.unsupportedInterruption)
        }
        if let old = person.job, !old.finished {
            // Validate the old assignment separately from independently typed
            // cargo, which is delivered physically before reserving stock.
            var validationPerson = person
            validationPerson.carriedAmount = 0
            validationPerson.carriedResource = nil
            validationPerson.carriedTools = []
            validationPerson.carriedBricks = 0
            validationPerson.carriedUpgradeWood = nil
            validationPerson.carriedUpgradeIron = nil
            validationPerson.carriedCraftStone = nil
            validationPerson.carriedFarmItems = nil
            validationPerson.carriedProducts = nil
            validationPerson.carriedVisitorGifts = nil
            validationPerson.visitorReturningHome = nil
            validationPerson.visitorDeferredDinnerDay = nil
            if old.kind == .errand && person.journey?.purpose == .home {
                validationPerson.journey = nil
            }
            guard canInterruptUnstartedResidentWork(validationPerson, job: old) else {
                return .failure(.unsupportedInterruption)
            }
        }
        let plan: DivineMarketPickupPlan
        switch divineMarketPickupPlan(residentID: residentID, marketID: marketID) {
        case .failure(let error): return .failure(error)
        case .success(let value): plan = value
        }
        var raw = 0, nails = 0
        if let old = person.job, !old.finished,
           [.craftWood, .craftIron, .craftStone].contains(old.kind),
           !(stagingDivineCraftInterruption && old.reservedCraftInput == nil && old.reservedNails == nil) {
            guard let h = world.houses.firstIndex(where: { $0.id == person.homeID }),
                  let reserved = old.reservedCraftInput, reserved >= 0,
                  old.kind != .craftWood || old.skill <= Balance.woodworkingNailThreshold ||
                    old.reservedNails != nil else { return .failure(.invalidReservation) }
            raw = reserved
            nails = old.reservedNails ?? 0
            guard nails >= 0, !world.houses[h].nails.addingReportingOverflow(nails).overflow else {
                return .failure(.invalidReservation)
            }
            switch old.kind {
            case .craftWood:
                guard !world.houses[h].wood.addingReportingOverflow(raw).overflow else { return .failure(.invalidReservation) }
                world.houses[h].wood += raw
            case .craftIron:
                guard !world.houses[h].iron.addingReportingOverflow(raw).overflow else { return .failure(.invalidReservation) }
                world.houses[h].iron += raw
            case .craftStone:
                guard !world.houses[h].stone.addingReportingOverflow(raw).overflow else { return .failure(.invalidReservation) }
                world.houses[h].stone += raw
            default: break
            }
            world.houses[h].nails += nails
        }
        let cutoff = (world.day - 1) * Balance.minutesPerDay + Balance.dinnerMinute +
            (world.minute >= Balance.dinnerMinute ? Balance.minutesPerDay : 0)
        var job = World.Job(kind: .market, buildingID: marketID, skill: skill(person, .trading))
        job.divineMarket = .init(cutoff: cutoff, phase: .collecting, workedMinutes: 0)
        world.people[i].job = job
        world.people[i].position = plan.start
        world.people[i].journey = plan.journey
        world.people[i].visitorReturningHome = nil
        world.people[i].divineSleeping = nil
        return .success((i, plan.journey == nil, raw, nails))
    }

    /// D-598: plan the first leg to the resident's household. The household's
    /// sale stock must not be reserved or moved until the resident arrives.
    /// This is deliberately not an order entrypoint: callers must stage the
    /// old activity's interruption and the complete market order atomically.
    struct DivineMarketPickupPlan {
        let residentIndex: Int
        let homeID: ID
        let marketID: ID
        let start: GridPoint
        let journey: World.Journey?
    }

    func divineMarketPickupPlan(
        residentID: ID, marketID: ID
    ) -> Result<DivineMarketPickupPlan, ResidentWorkInstructionError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let i = world.people.firstIndex(where: { $0.id == residentID }) else {
            return .failure(.residentNotFound)
        }
        let person = world.people[i]
        guard !person.isDead else { return .failure(.residentDead) }
        guard let home = world.houses.first(where: { $0.id == person.homeID }) else {
            return .failure(.householdNotFound)
        }
        guard let market = world.buildings.first(where: { $0.id == marketID && $0.type == .market }) else {
            return .failure(.noWorkplace)
        }
        guard person.journey == nil || person.position != nil else {
            return .failure(.unsupportedInterruption)
        }
        let start = person.position ?? home.position
        guard let path = route(start, home.position),
              route(home.position, market.position) != nil else {
            return .failure(.routeUnavailable)
        }

        var journey = path.points.count > 1
            ? World.Journey(purpose: .workplace, points: path.points)
            : nil
        if let prior = person.journey {
            guard prior.next >= 1, prior.next < prior.points.count,
                  prior.points[prior.next - 1] == start,
                  prior.remainingOnEdge.isFinite, prior.remainingOnEdge >= 0,
                  let duration = world.routeTimes(prior).steps.first,
                  duration.isFinite, duration > 0, prior.remainingOnEdge <= duration else {
                return .failure(.unsupportedInterruption)
            }
            if prior.remainingOnEdge > 0 {
                guard let back = world.currentPaceEdgeMinutes(
                    duration - prior.remainingOnEdge, onCurrentEdgeOf: prior
                ) else { return .failure(.unsupportedInterruption) }
                if back > 0 {
                    var reverse = World.Journey(purpose: .workplace,
                                                points: [prior.points[prior.next]] + path.points)
                    reverse.remainingOnEdge = back
                    journey = reverse
                }
            }
        }
        return .success(.init(residentIndex: i, homeID: home.id, marketID: market.id,
                              start: start, journey: journey))
    }
}
