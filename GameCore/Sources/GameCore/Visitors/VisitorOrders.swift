import Foundation

/// A deliberately restricted subset of walk-around orders. Unsupported situations
/// are rejected without changing the world; they are not D-530 alternatives.
public enum VisitorOrderError: Error, Codable, Equatable, Sendable {
    case gameOver
    case simulationFailed
    case residentNotFound
    case residentDead
    case householdNotFound
    case alreadyHome
    case alreadyReturningHome
    case outsideSupportedTime
    case unsupportedActivity
    case locationUnavailable
    case homeUnreachable
    case cannotReachHomeBeforeMidnight
    case interruptionFailed
    case invalidCraftReservation
    case scavengerRewardUnavailable

    /// Stable, non-localised reason for the player feedback required by D-528.
    /// The UI maps it to Dutch/English text and must never show success for a
    /// failure. TODO(implementation): D-529/D-530 alternatives are not implemented
    /// (see report); a failed order leaves the resident's activity unchanged.
    public var reasonKey: String { "visitorOrder.\(self)" }
}

/// What a valid "go home" order will do. Produced by the preview without
/// changing the world and returned unchanged by the applied order.
public struct VisitorOrderPlan: Codable, Equatable, Sendable {
    public let residentID: ID
    /// Estimated arrival in minutes from the start of the current day. A value
    /// of `Balance.minutesPerDay` or more means arrival after midnight, on the
    /// next day. Slips on the way may delay it.
    public let estimatedArrivalMinute: Int
    /// True when the resident is expected after today's dinner time. Only a
    /// dinner actually deferred by the engine is served on arrival.
    public let arrivesAfterDinner: Bool
    /// Number of this resident's market offers whose unsold goods are released.
    public let releasedMarketOffers: Int
    /// Unfinished craft reservations returned to the resident's household.
    public let returnedRawInput: Int
    public let returnedNails: Int
    public var queuedUntilBusStop: Bool = false
}

extension GameEngine {
    /// Validate a go-home order without changing anything (no clock, RNG or
    /// state change). Lets the conversation UI disable the control and explain
    /// why (`VisitorOrderError.reasonKey`, D-528).
    public func visitorSendResidentHomePreview(residentID: ID) -> Result<VisitorOrderPlan, VisitorOrderError> {
        if !world.gameOver, world.failure == nil, isFairResidentBusy(residentID) {
            return .failure(.unsupportedActivity)
        }
        if !world.gameOver, world.failure == nil,
           let person = world.people.first(where: { $0.id == residentID }),
           !person.isDead, person.newspaperFoodTrip != nil {
            return .failure(.unsupportedActivity)
        }
        if let person = world.people.first(where: { $0.id == residentID }),
           person.residentBusTrip?.phase == .riding {
            return queuedBusHomePlan(residentID: residentID)
        }
        return stagedVisitorHome(residentID: residentID).map { $0.plan }
    }

    /// Apply only after the conversation closes and time resumes (D-531).
    /// The caller owns conversation/pause state; this method does not advance time.
    ///
    /// Supported: an adult or child already travelling or working in gathering,
    /// farming, selling, crafting, construction, school or an errand,
    /// including supported divine gathering and divine crafting settled under
    /// D-596.
    /// Market reservations are released; proceeds and carried goods settle on
    /// physical arrival. Returns a typed error without mutation otherwise.
    @discardableResult
    public func visitorSendResidentHome(residentID: ID) -> Result<VisitorOrderPlan, VisitorOrderError> {
        let result = executeVisitorSendResidentHome(residentID: residentID)
        if case .success = result {
            world.registerMoodPenalty(personID: residentID)
        }
        return result
    }

    func executeVisitorSendResidentHome(residentID: ID) -> Result<VisitorOrderPlan, VisitorOrderError> {
        if !world.gameOver, world.failure == nil, isFairResidentBusy(residentID) {
            return .failure(.unsupportedActivity)
        }
        if !world.gameOver, world.failure == nil,
           let person = world.people.first(where: { $0.id == residentID }),
           !person.isDead, person.newspaperFoodTrip != nil {
            return .failure(.unsupportedActivity)
        }
        if let index = world.people.firstIndex(where: { $0.id == residentID }),
           let trip = world.people[index].residentBusTrip {
            if trip.phase == .riding {
                switch queuedBusHomePlan(residentID: residentID) {
                case .failure(let error): return .failure(error)
                case .success(let plan):
                    let skipStopID = currentBusStopID(busIndex: trip.busIndex ?? 0)
                    world.people[index].residentBusTrip?.pendingInstruction = .home
                    world.people[index].residentBusTrip?.pendingSkipStopID = skipStopID
                    world.people[index].residentBusTrip?.pendingRemoteRequestID = nil
                    return .success(plan)
                }
            }
            let staged = GameEngine(projecting: world)
            staged.world.people[index].residentBusTrip = nil
            let result = staged.executeVisitorSendResidentHome(residentID: residentID)
            guard case .success = result, staged.world.failure == nil else {
                if case .failure = result { return result }
                return .failure(.simulationFailed)
            }
            world = staged.world
            return result
        }
        switch stagedVisitorHome(residentID: residentID) {
        case .failure(let error): return .failure(error)
        case .success(let staged):
            let original = world
            world = staged.world
            if world.people.contains(where: { $0.id == residentID && !$0.isDead }),
               case .failure = completeScavengerAction(targetID: residentID, key: "goHome", itemKind: nil) {
                world = original
                return .failure(.scavengerRewardUnavailable)
            }

            return .success(staged.plan)
        }
    }

    private func queuedBusHomePlan(residentID: ID) -> Result<VisitorOrderPlan, VisitorOrderError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let index = world.people.firstIndex(where: { $0.id == residentID }) else {
            return .failure(.residentNotFound)
        }
        guard !world.people[index].isDead else { return .failure(.residentDead) }
        guard let stop = nextResidentBusStop(busIndex: world.people[index].residentBusTrip?.busIndex ?? 0), stop.minutes.isFinite,
              stop.minutes >= 0, stop.minutes < Double(Balance.minutesPerDay - world.minute) else {
            return .failure(.locationUnavailable)
        }
        let staged = GameEngine(projecting: world)
        staged.world.people[index].position = stop.point
        staged.world.people[index].residentBusTrip = nil
        staged.world.people[index].journey = nil
        staged.world.minute += Int(ceil(stop.minutes))
        return staged.stagedVisitorHome(residentID: residentID).map {
            var plan = $0.plan
            plan.queuedUntilBusStop = true
            return plan
        }
    }

    /// Run exactly the same interruption on an isolated copy for preview and
    /// execution. Initializer migrations must not become part of this action.
    private func stagedVisitorHome(residentID: ID) -> Result<(plan: VisitorOrderPlan, world: World), VisitorOrderError> {
        var staged = GameEngine(world: world)
        staged.world = world
        guard let initial = world.people.first(where: { $0.id == residentID }) else {
            return .failure(.residentNotFound)
        }

        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard !initial.isDead else { return .failure(.residentDead) }
        if initial.journey?.purpose == .home { return .failure(.alreadyReturningHome) }
        guard initial.position != nil else { return .failure(.alreadyHome) }
        if initial.journey?.purpose == .shopping || initial.journey?.purpose == .eggs {
            guard staged.stageOutboundErrandInterruption(residentID: residentID) else {
                return .failure(.unsupportedActivity)
            }
        }
        var interruptedRaw = 0, interruptedNails = 0
        if let person = staged.world.people.first(where: { $0.id == residentID }),
           let job = person.job, !job.finished,
           job.kind == .teacher || job.kind == .student {
            guard staged.stageSchoolInterruption(residentID: residentID),
                  staged.world.failure == nil else {
                return .failure(.interruptionFailed)
            }
        }
        if let person = staged.world.people.first(where: { $0.id == residentID }),
           person.job?.kind == .builder, person.job?.divineConstruction == nil {
            guard staged.stageOrdinaryBuilderInterruption(residentID: residentID) else {
                return .failure(.unsupportedActivity)
            }
        }
        if let person = staged.world.people.first(where: { $0.id == residentID }),
           person.job?.divineConstruction != nil, person.job?.finished != true {
            if person.journey?.purpose == .home { return .failure(.alreadyReturningHome) }
            if person.position == nil { return .failure(.alreadyHome) }
            guard staged.stageDivineConstructionInterruption(residentID: residentID) else {
                return .failure(.unsupportedActivity)
            }
        }
        guard let index = staged.world.people.firstIndex(where: { $0.id == residentID }) else {
            return .failure(.residentNotFound)
        }
        let attended = staged.world.people[index].schoolAttendedToday
        let deferredDinner = staged.world.people[index].visitorDeferredDinnerDay
        staged.world.people[index].schoolAttendedToday = false
        staged.world.people[index].visitorDeferredDinnerDay = nil
        if let interruption = staged.stageOrderInterruption(
            residentID: residentID, allowIndependentCargo: true
        ) {
            guard case .success(let settlement) = interruption else {
                return .failure(.unsupportedActivity)
            }
            staged = settlement.engine
            interruptedRaw = settlement.returnedRawInput
            interruptedNails = settlement.returnedNails
            // Staged work is already accounted for; a clean craft job has no
            // reservation to refund a second time.
            if staged.stagingDivineCraftInterruption {
                staged.world.people[index].job?.finished = true
            }
        }
        staged.world.people[index].schoolAttendedToday = attended
        staged.world.people[index].visitorDeferredDinnerDay = deferredDinner
        switch staged.visitorHomePlan(residentID: residentID) {
        case .failure(let error): return .failure(error)
        case .success(let planned):
            let i = planned.index
            if planned.releasesMarket {
                let gifts = staged.world.people[i].carriedVisitorGifts
                let dinner = staged.world.people[i].visitorDeferredDinnerDay
                let attended = staged.world.people[i].schoolAttendedToday
                staged.world.people[i].carriedVisitorGifts = nil
                staged.world.people[i].visitorDeferredDinnerDay = nil
                staged.world.people[i].schoolAttendedToday = false
                guard staged.stageMarketWorkInterruption(residentID: residentID),
                      staged.world.failure == nil else { return .failure(.interruptionFailed) }
                staged.world.people[i].carriedVisitorGifts = gifts
                staged.world.people[i].visitorDeferredDinnerDay = dinner
                staged.world.people[i].schoolAttendedToday = attended
            }
            if let h = planned.refundHouseIndex, let kind = staged.world.people[i].job?.kind {
                switch kind {
                case .craftWood: staged.world.houses[h].wood += planned.plan.returnedRawInput
                case .craftIron: staged.world.houses[h].iron += planned.plan.returnedRawInput
                case .craftStone: staged.world.houses[h].stone += planned.plan.returnedRawInput
                default: break
                }
                staged.world.houses[h].nails += planned.plan.returnedNails
                staged.world.people[i].job?.reservedCraftInput = nil
                staged.world.people[i].job?.reservedNails = nil
            }
            staged.world.people[i].job?.divineCraft = nil
            staged.world.people[i].job?.divineGathering = nil
            staged.world.people[i].job?.finished = true
            staged.world.people[i].visitorReturningHome = true
            staged.world.people[i].visitorDeferredWork = nil
            var journey = World.Journey(purpose: .home, points: planned.path.points)
            if let prefix = planned.reversePrefix {
                journey.points.insert(prefix, at: 0)
                journey.remainingOnEdge = planned.reverseRemaining
            }
            if journey.points.count == 1 {
                staged.world.people[i].journey = nil
                staged.arriveHome(i, allowErrand: false)
                guard staged.world.failure == nil else { return .failure(.interruptionFailed) }
            } else {
                staged.world.people[i].journey = journey
            }
            let (returnedRawInput, rawOverflow) =
                planned.plan.returnedRawInput.addingReportingOverflow(interruptedRaw)
            let (returnedNails, nailsOverflow) =
                planned.plan.returnedNails.addingReportingOverflow(interruptedNails)
            guard !rawOverflow, !nailsOverflow else {
                return .failure(.invalidCraftReservation)
            }
            let resultPlan = VisitorOrderPlan(
                residentID: planned.plan.residentID,
                estimatedArrivalMinute: planned.plan.estimatedArrivalMinute,
                arrivesAfterDinner: planned.plan.arrivesAfterDinner,
                releasedMarketOffers: planned.plan.releasedMarketOffers,
                returnedRawInput: returnedRawInput,
                returnedNails: returnedNails
            )
            return .success((resultPlan, staged.world))
        }
    }

    /// D-679 uses the existing atomic settlement without a scavenger reward.
    func cancelPregnantResidentOrder(_ residentID: ID) -> Bool {
        guard let person = world.people.first(where: { $0.id == residentID }),
              let job = person.job, !job.finished else { return true }
        let isDivine = job.divineCraft != nil || job.divineGathering != nil ||
            job.divineFarm != nil || job.divineMarket != nil ||
            job.divineConstruction != nil || job.divineSchool != nil
        guard isDivine else { return true }
        let isReturningHome = person.journey?.purpose == .home
        let isAlreadyHome = person.homeID != nil && person.position == nil && person.journey == nil
        if isReturningHome || isAlreadyHome {
            guard let index = world.people.firstIndex(where: { $0.id == residentID }) else {
                world.simulationError = "Cannot find an active work order at pregnancy start."
                return false
            }
            let staged = GameEngine(world: world)
            staged.world = world
            staged.world.people[index].visitorReturningHome = nil
            if staged.world.people[index].job?.divineCraft != nil,
               staged.interruptDivineCraft(
                   residentIndex: index, allowIndependentCargo: true,
                   allowHomewardJourney: isReturningHome, allowAtHome: isAlreadyHome
               ) == nil {
                world.simulationError = "Cannot safely settle an active craft order at pregnancy start."
                return false
            }
            if staged.world.people[index].job?.divineMarket != nil,
               staged.world.allMarketOffers.contains(where: { $0.sellerID == residentID }),
               !staged.stageMarketWorkInterruption(residentID: residentID) {
                world.simulationError = "Cannot safely settle an active market order at pregnancy start."
                return false
            }
            guard let stagedIndex = staged.world.people.firstIndex(where: { $0.id == residentID }) else {
                world.simulationError = "Cannot find an active work order at pregnancy start."
                return false
            }
            staged.world.people[stagedIndex].job?.divineCraft = nil
            staged.world.people[stagedIndex].job?.divineGathering = nil
            staged.world.people[stagedIndex].job?.divineFarm = nil
            staged.world.people[stagedIndex].job?.divineMarket = nil
            staged.world.people[stagedIndex].job?.divineConstruction = nil
            staged.world.people[stagedIndex].job?.divineSchool = nil
            staged.world.people[stagedIndex].job?.finished = true
            staged.world.people[stagedIndex].visitorReturningHome = isReturningHome ? true : nil
            if isAlreadyHome {
                guard let home = staged.world.houses.first(where: {
                    $0.id == staged.world.people[stagedIndex].homeID
                }) else {
                    world.simulationError = "Cannot find household for an active work order at pregnancy start."
                    return false
                }
                staged.world.people[stagedIndex].position = home.position
                staged.arriveHome(stagedIndex, allowErrand: false)
                guard staged.world.failure == nil else {
                    world.simulationError = staged.world.failure ?? "Cannot settle goods at pregnancy start."
                    return false
                }
            }
            world = staged.world
            return true
        }
        switch stagedVisitorHome(residentID: residentID) {
        case .success(let result):
            world = result.world
            return true
        case .failure:
            world.simulationError = "Cannot safely cancel an active work order at pregnancy start."
            return false
        }
    }

    private struct VisitorHomePlan {
        let index: Int
        let path: GridRoute.Route
        let reversePrefix: GridPoint?
        let reverseRemaining: Double
        let releasesMarket: Bool
        let refundHouseIndex: Int?
        let plan: VisitorOrderPlan
    }

    private func visitorHomePlan(residentID: ID) -> Result<VisitorHomePlan, VisitorOrderError> {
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
        if person.journey?.purpose == .home { return .failure(.alreadyReturningHome) }
        guard let position = person.position else { return .failure(.alreadyHome) }
        guard let job = person.job else { return .failure(.unsupportedActivity) }
        if job.divineGathering != nil {
            guard !job.finished, job.kind.objectKind != nil, job.divineCraft == nil else {
                return .failure(.unsupportedActivity)
            }
        }
        // Divine farm output has separate settlement state; do not interrupt it
        // through the ordinary D-507 farm-stock path.
        guard job.divineFarm == nil else { return .failure(.unsupportedActivity) }
        guard [.wood, .iron, .stone, .hunting, .plant, .farm, .market, .errand,
               .craftWood, .craftIron, .craftStone, .builder, .teacher, .student].contains(job.kind) else {
            return .failure(.unsupportedActivity)
        }
        var refundHouseIndex: Int?
        var raw = 0, nails = 0
        if [.craftWood, .craftIron, .craftStone].contains(job.kind), job.finished,
           job.reservedCraftInput != nil || job.reservedNails != nil {
            return .failure(.invalidCraftReservation)
        }
        if [.craftWood, .craftIron, .craftStone].contains(job.kind), !job.finished {
            // A legacy or inconsistent reservation must never be guessed.
            guard !person.workedToday,
                  let h = world.houses.firstIndex(where: { $0.id == home.id }),
                  let reserved = job.reservedCraftInput, reserved > 0,
                  job.reservedNails != nil || job.kind != .craftWood ||
                    job.skill <= Balance.woodworkingNailThreshold else {
                return .failure(.invalidCraftReservation)
            }
            raw = reserved
            nails = job.reservedNails ?? 0
            let stock: Int
            switch job.kind {
            case .craftWood: stock = world.houses[h].wood
            case .craftIron: stock = world.houses[h].iron
            case .craftStone: stock = world.houses[h].stone
            default: return .failure(.invalidCraftReservation)
            }
            guard nails >= 0, !stock.addingReportingOverflow(raw).overflow,
                  !world.houses[h].nails.addingReportingOverflow(nails).overflow else {
                return .failure(.invalidCraftReservation)
            }
            refundHouseIndex = h
        }
        let offers = world.allMarketOffers.filter { $0.sellerID == person.id }
        var offerCount = 0
        if job.kind == .market {
            let collecting = job.divineMarket?.phase == .collecting
            let unreserved = offers.isEmpty && !person.workedToday &&
                (job.divineMarket == nil || collecting)
            guard (offers.count == 1 || unreserved),
                  offers.allSatisfy({ $0.remaining >= 0 && $0.proceeds >= 0 }) else {
                return .failure(.unsupportedActivity)
            }
            offerCount = offers.count
        } else if !offers.isEmpty {
            // Arrival settles offers based on seller ID, not only job kind.
            return .failure(.unsupportedActivity)
        }
        guard let path = route(position, home.position) else { return .failure(.homeUnreachable) }

        var reversePrefix: GridPoint?
        var reverseRemaining = 0.0
        if let journey = person.journey {
            guard journey.next >= 1, journey.next < journey.points.count,
                  journey.points[journey.next - 1] == position,
                  // D-595: saved per-step minutes (journeyStepMinutes) are honoured;
                  // the reverse is a new route at the current pace.
                  journey.remainingOnEdge.isFinite, journey.remainingOnEdge >= 0,
                  let duration = world.routeTimes(journey).steps.first,
                  duration.isFinite, duration > 0,
                  journey.remainingOnEdge <= duration else { return .failure(.locationUnavailable) }
            if journey.remainingOnEdge > 0 {
                // D-595: turning back is a new route at the current pace.
                guard let reverse = world.currentPaceEdgeMinutes(duration - journey.remainingOnEdge,
                                                                 onCurrentEdgeOf: journey) else {
                    return .failure(.locationUnavailable)
                }
                reverseRemaining = reverse
                if reverseRemaining > 0 { reversePrefix = journey.points[journey.next] }
            }
        }
        let (dayMinutes, dayOverflow) = (world.day - 1).multipliedReportingOverflow(by: Balance.minutesPerDay)
        let (now, nowOverflow) = dayMinutes.addingReportingOverflow(world.minute)
        guard !dayOverflow, !nowOverflow else { return .failure(.homeUnreachable) }
        var delay = 0.0
        if let slip = person.slipDelayUntil {
            let (difference, differenceOverflow) = slip.subtractingReportingOverflow(now)
            guard !differenceOverflow else { return .failure(.homeUnreachable) }
            delay = Double(max(0, difference))
        }
        let arrival = Double(world.minute) + delay + reverseRemaining + path.minutes
        // A return may take any length: the engine carries finished returning
        // residents (`visitorReturningHome`, as for market sellers under D-363)
        // through every day rollover with journey and carried property, serves an
        // owed dinner on physical arrival, and settles a still-owed dinner as
        // missed when the next meal starts without arrival (see `meal`).
        // `cannotReachHomeBeforeMidnight` is therefore no longer returned; the
        // case stays only so the exhaustive UI mapping keeps compiling.
        guard arrival.isFinite, let estimatedArrival = Int(exactly: arrival.rounded(.up)) else {
            return .failure(.homeUnreachable)
        }
        let plan = VisitorOrderPlan(residentID: person.id, estimatedArrivalMinute: estimatedArrival,
                                    arrivesAfterDinner: arrival > Double(Balance.dinnerMinute),
                                    releasedMarketOffers: offerCount,
                                    returnedRawInput: raw, returnedNails: nails)
        return .success(VisitorHomePlan(index: i, path: path, reversePrefix: reversePrefix,
                                        reverseRemaining: reverseRemaining,
                                        releasesMarket: job.kind == .market && !offers.isEmpty,
                                        refundHouseIndex: refundHouseIndex, plan: plan))
    }

    /// releaseMarketReservation uses checked-by-caller integer additions.
    /// Validate them before invoking it, including on the preview copy.
    func canReleaseVisitorMarketOffer(_ offer: World.MarketOffer, person: World.Person, home: World.House) -> Bool {
        let amount = offer.remaining
        guard amount > 0 else { return true }
        func fits(_ current: Int, adding quantity: Int? = nil) -> Bool {
            current >= 0 && !current.addingReportingOverflow(quantity ?? amount).overflow
        }
        let atHome = (person.position == nil || person.position == home.position) &&
            (person.journey == nil ||
             (person.journey?.next == 1 && world.routeTimes(person.journey).progress == 0))
        if atHome {
            switch offer.resource {
            case .food: return fits(home.food)
            case .wood: return fits(home.wood)
            case .iron: return fits(home.iron)
            case .stone: return fits(home.stone)
            case .luxury:
                if offer.tool != nil || offer.farmItem != nil { return true }
                if let product = offer.product {
                    if product == .nails { return fits(home.nails) }
                    guard fits(home.goods), let stock = offer.craftedStock() else { return false }
                    return stock.allSatisfy { item in
                        fits(home.identifiedGoods?.first(where: { $0.key == item.key })?.quantity ?? 0,
                             adding: item.quantity)
                    }
                }
                return fits(home.bricks)
            }
        }
        switch offer.resource {
        case .food:
            return (person.carriedAmount == 0 || person.carriedResource == .food) && fits(person.carriedAmount)
        case .wood: return fits(person.carriedUpgradeWood ?? 0)
        case .iron: return fits(person.carriedUpgradeIron ?? 0)
        case .stone: return fits(person.carriedCraftStone ?? 0)
        case .luxury:
            if offer.tool != nil || offer.farmItem != nil { return true }
            if let product = offer.product {
                guard CraftedProductSubtype.defaultSubtype(for: product) != nil else {
                    return fits(person.carriedProducts?.first(where: { $0.product == product })?.quantity ?? 0)
                }
                guard let stock = offer.craftedStock() else { return false }
                return stock.allSatisfy { item in
                    fits(person.carriedProducts?.first(where: { $0.key == item.key })?.quantity ?? 0,
                         adding: item.quantity)
                }
            }
            return fits(person.carriedBricks)
        }
    }
}
