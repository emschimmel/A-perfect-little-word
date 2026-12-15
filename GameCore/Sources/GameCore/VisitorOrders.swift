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
    /// True when the resident is expected after today's dinner time. Only a
    /// dinner actually deferred by the engine is served on arrival.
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
        stagedVisitorHome(residentID: residentID).map { $0.plan }
    }

    /// Apply only after the conversation closes and time resumes (D-531).
    /// The caller owns conversation/pause state; this method does not advance time.
    ///
    /// Supported: an adult or child already travelling or working in gathering,
    /// farming, selling, crafting or an errand, including supported divine
    /// gathering and unstarted divine crafting. An unfinished craft returns
    /// its reservation (D-579).
    /// Market reservations are released; proceeds and carried goods settle on
    /// physical arrival. Returns a typed error without mutation otherwise.
    @discardableResult
    public func visitorSendResidentHome(residentID: ID) -> Result<VisitorOrderPlan, VisitorOrderError> {
        switch stagedVisitorHome(residentID: residentID) {
        case .failure(let error): return .failure(error)
        case .success(let staged):
            world = staged.world
            return .success(staged.plan)
        }
    }

    /// Run exactly the same interruption on an isolated copy for preview and
    /// execution. Initializer migrations must not become part of this action.
    private func stagedVisitorHome(residentID: ID) -> Result<(plan: VisitorOrderPlan, world: World), VisitorOrderError> {
        let staged = GameEngine(world: world)
        staged.world = world
        switch staged.visitorHomePlan(residentID: residentID) {
        case .failure(let error): return .failure(error)
        case .success(let planned):
            let i = planned.index
            if planned.releasesMarket {
                staged.releaseMarketReservation(for: i)
                guard staged.world.failure == nil else { return .failure(.interruptionFailed) }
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
            staged.world.people[i].journey = journey
            return .success((planned.plan, staged.world))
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
        // TODO(design): how do D-579's unfinished-unit refund and D-588's
        // already credited fractional divine-craft output interact?
        if let craft = job.divineCraft {
            guard [.craftWood, .craftIron, .craftStone].contains(job.kind),
                  !job.finished, craft.completedUnits == 0,
                  (craft.workedMinutes ?? 0) == 0, (craft.creditedOutput ?? 0) == 0,
                  craft.minutesRemaining == 0 || craft.minutesRemaining == Balance.residentCraftTaskMinutes
            else { return .failure(.unsupportedActivity) }
        }
        if job.divineGathering != nil {
            guard !job.finished, job.kind.objectKind != nil, job.divineCraft == nil else {
                return .failure(.unsupportedActivity)
            }
        }
        // Divine farm output has separate settlement state; do not interrupt it
        // through the ordinary D-507 farm-stock path.
        guard job.divineFarm == nil else { return .failure(.unsupportedActivity) }
        // Teacher/student and builder interruptions still need a separate
        // settlement path; their daily accounting is tied to the current job.
        guard [.wood, .iron, .stone, .hunting, .plant, .farm, .market, .errand,
               .craftWood, .craftIron, .craftStone].contains(job.kind) else {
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
            // A moved seller's proceeds still belong to the old household;
            // routing via that household needs a separate interruption path.
            guard offers.count <= 1, offers.allSatisfy({ $0.houseID == home.id && $0.remaining >= 0 && $0.proceeds >= 0 }),
                  offers.allSatisfy({ canReleaseVisitorMarketOffer($0, person: person, home: home) }) else {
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
                  journey.stepMinutes == nil,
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
        let now = (world.day - 1) * Balance.minutesPerDay + world.minute
        let delay = max(0, (person.slipDelayUntil ?? now) - now)
        let arrival = Double(world.minute + delay) + reverseRemaining + path.minutes
        // TODO(design): arrivals that would cross midnight are refused; the
        // resident's meal, day rollover and wages across midnight are unspecified.
        guard arrival <= Double(Balance.minutesPerDay) else {
            return .failure(.cannotReachHomeBeforeMidnight)
        }
        // Breakfast currently credits ordinary residents regardless of their
        // physical location, so do not introduce a new journey across it.
        if world.minute < Balance.breakfastMinute && arrival > Double(Balance.breakfastMinute) {
            return .failure(.outsideSupportedTime)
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

    /// releaseMarketReservation uses checked-by-caller integer additions.
    /// Validate them before invoking it, including on the preview copy.
    private func canReleaseVisitorMarketOffer(_ offer: World.MarketOffer, person: World.Person, home: World.House) -> Bool {
        let amount = offer.remaining
        guard amount > 0 else { return true }
        func fits(_ current: Int) -> Bool {
            current >= 0 && !current.addingReportingOverflow(amount).overflow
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
                    return fits(home.goods) && fits(home.identifiedGoods?.first(where: { $0.product == product })?.quantity ?? 0)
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
                return fits(person.carriedProducts?.first(where: { $0.product == product })?.quantity ?? 0)
            }
            return fits(person.carriedBricks)
        }
    }
}
