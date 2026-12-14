/// A deliberately restricted subset of walk-around orders. Unsupported situations
/// are rejected without changing the world; they are not D-530 alternatives.
public enum VisitorOrderError: Error, Equatable, Sendable {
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

    /// Stable, non-localised reason for the player feedback required by D-528.
    /// The UI maps it to Dutch/English text and must never show success for a
    /// failure. TODO(implementation): D-529/D-530 alternatives are not implemented
    /// (see report); a failed order leaves the resident's activity unchanged.
    public var reasonKey: String { "visitorOrder.\(self)" }
}

/// What a valid "go home" order will do. Produced by the preview without
/// changing the world and returned unchanged by the applied order.
public struct VisitorOrderPlan: Equatable, Sendable {
    public let residentID: ID
    /// Estimated arrival in minutes from the start of the current day (at most
    /// `Balance.minutesPerDay`). Slips on the way may delay it.
    public let estimatedArrivalMinute: Int
    /// True when the resident is expected after dinner. They are excused and
    /// eat on arrival (user request for D-527–D-533); not a missed meal.
    public let arrivesAfterDinner: Bool
    /// Number of this resident's market offers whose unsold goods are released.
    public let releasedMarketOffers: Int
    /// Unfinished craft reservations returned to the resident's household.
    public let returnedRawInput: Int
    public let returnedNails: Int
}

extension GameEngine {
    /// Validate a go-home order without changing anything (no clock, RNG or
    /// state change). Lets the conversation UI disable the control and explain
    /// why (`VisitorOrderError.reasonKey`, D-528).
    public func visitorSendResidentHomePreview(residentID: ID) -> Result<VisitorOrderPlan, VisitorOrderError> {
        switch visitorHomePlan(residentID: residentID) {
        case .failure(let error):
            return .failure(error)
        case .success(let planned):
            if planned.releasesMarket {
                // Use the actual release logic on a separate engine, including
                // its carry and reservation checks, without changing this
                // world or consuming its saved RNG.
                let preview = GameEngine(world: world)
                preview.releaseMarketReservation(for: planned.index)
                guard preview.world.failure == nil else { return .failure(.interruptionFailed) }
            }
            return .success(planned.plan)
        }
    }

    /// Apply only after the conversation closes and time resumes (D-531).
    /// The caller owns conversation/pause state; this method does not advance time.
    ///
    /// Supported: an adult or child already travelling or working in gathering,
    /// farming, selling, crafting or an errand, in the ordinary work-travel
    /// window. An unfinished craft returns its reservation (D-579). The
    /// resident may arrive after dinner: they are excused and eat on arrival.
    /// Market reservations are released; proceeds and carried goods settle on
    /// physical arrival. Returns a typed error without mutation otherwise.
    @discardableResult
    public func visitorSendResidentHome(residentID: ID) -> Result<VisitorOrderPlan, VisitorOrderError> {
        switch visitorHomePlan(residentID: residentID) {
        case .failure(let error): return .failure(error)
        case .success(let planned):
            let i = planned.index
            // Release is transactional: a corrupt reservation must not leave a
            // half-interrupted world or discard money or stock.
            let previous = world
            if planned.releasesMarket {
                releaseMarketReservation(for: i)
                if world.failure != nil {
                    world = previous
                    return .failure(.interruptionFailed)
                }
            }
            if let h = planned.refundHouseIndex, let kind = world.people[i].job?.kind {
                switch kind {
                case .craftWood: world.houses[h].wood += planned.plan.returnedRawInput
                case .craftIron: world.houses[h].iron += planned.plan.returnedRawInput
                case .craftStone: world.houses[h].stone += planned.plan.returnedRawInput
                default: break
                }
                world.houses[h].nails += planned.plan.returnedNails
            }
            world.people[i].job?.finished = true
            world.people[i].visitorReturningHome = true
            var journey = World.Journey(purpose: .home, points: planned.path.points)
            if let prefix = planned.reversePrefix {
                journey.points.insert(prefix, at: 0)
                journey.remainingOnEdge = planned.reverseRemaining
            }
            world.people[i].journey = journey
            return .success(planned.plan)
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
        guard world.minute >= departureMinute && world.minute < Balance.dinnerMinute else {
            return .failure(.outsideSupportedTime)
        }
        if person.journey?.purpose == .home { return .failure(.alreadyReturningHome) }
        guard let position = person.position else { return .failure(.alreadyHome) }
        guard let job = person.job else { return .failure(.unsupportedActivity) }
        // The ordinary refund path does not settle completed fractional divine
        // craft work. Do not lose or refund already consumed input.
        guard job.divineCraft == nil else { return .failure(.unsupportedActivity) }
        // Teacher/student and builder interruptions still need a separate
        // settlement path; their daily accounting is tied to the current job.
        guard [.wood, .iron, .stone, .hunting, .plant, .farm, .market, .errand,
               .craftWood, .craftIron, .craftStone].contains(job.kind) else {
            return .failure(.unsupportedActivity)
        }
        var refundHouseIndex: Int?
        var raw = 0, nails = 0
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
        var offerCount = 0
        if job.kind == .market {
            let offers = world.allMarketOffers.filter { $0.sellerID == person.id }
            // A moved seller's proceeds still belong to the old household;
            // routing via that household needs a separate interruption path.
            guard offers.count <= 1, offers.allSatisfy({ $0.houseID == home.id }) else {
                return .failure(.unsupportedActivity)
            }
            offerCount = offers.count
        }
        guard let path = route(position, home.position) else { return .failure(.homeUnreachable) }

        var reversePrefix: GridPoint?
        var reverseRemaining = 0.0
        if let journey = person.journey, journey.remainingOnEdge > 0 {
            guard journey.next >= 1, journey.next < journey.points.count,
                  journey.points[journey.next - 1] == position,
                  let duration = world.routeTimes(journey).steps.first,
                  journey.remainingOnEdge <= duration else { return .failure(.locationUnavailable) }
            reverseRemaining = duration - journey.remainingOnEdge
            if reverseRemaining > 0 { reversePrefix = journey.points[journey.next] }
        }
        let now = (world.day - 1) * Balance.minutesPerDay + world.minute
        let delay = max(0, (person.slipDelayUntil ?? now) - now)
        let arrival = Double(world.minute + delay) + reverseRemaining + path.minutes
        // TODO(design): arrivals that would cross midnight are refused; the
        // resident's meal, day rollover and wages across midnight are unspecified.
        guard arrival <= Double(Balance.minutesPerDay) else {
            return .failure(.cannotReachHomeBeforeMidnight)
        }
        let plan = VisitorOrderPlan(residentID: person.id, estimatedArrivalMinute: Int(arrival.rounded(.up)),
                                    arrivesAfterDinner: arrival > Double(Balance.dinnerMinute),
                                    releasedMarketOffers: offerCount,
                                    returnedRawInput: raw, returnedNails: nails)
        return .success(VisitorHomePlan(index: i, path: path, reversePrefix: reversePrefix,
                                        reverseRemaining: reverseRemaining,
                                        releasesMarket: job.kind == .market,
                                        refundHouseIndex: refundHouseIndex, plan: plan))
    }
}
