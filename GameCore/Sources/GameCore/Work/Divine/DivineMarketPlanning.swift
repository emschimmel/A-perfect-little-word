import Foundation

extension GameEngine {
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
