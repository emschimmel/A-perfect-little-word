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
    case cannotReachHomeBeforeDinner
    case interruptionFailed
}

extension GameEngine {
    /// Apply only after the conversation closes and time resumes (D-531).
    /// The caller owns conversation/pause state; this method does not advance time.
    ///
    /// Supported: an adult or child already travelling or working in gathering,
    /// farming, selling or an errand, during the ordinary work-travel window,
    /// when home can be reached by dinner. Market reservations are released;
    /// proceeds and carried goods settle on physical arrival. Returns a typed
    /// error without mutation for unsupported or inconsistent states.
    @discardableResult
    public func visitorSendResidentHome(residentID: ID) -> Result<Void, VisitorOrderError> {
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
        // TODO(design): clarify interrupted craft inputs, teachers/students and
        // builders, late dinner, and exceptional task alternatives (D-524–D-531).
        guard [.wood, .iron, .stone, .hunting, .plant, .farm, .market, .errand].contains(job.kind) else {
            return .failure(.unsupportedActivity)
        }
        if job.kind == .market {
            let offers = world.allMarketOffers.filter { $0.sellerID == person.id }
            // A moved seller's proceeds still belong to the old household;
            // routing via that household needs a separate interruption path.
            guard offers.count <= 1, offers.allSatisfy({ $0.houseID == home.id }) else {
                return .failure(.unsupportedActivity)
            }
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
        guard Double(world.minute + delay) + reverseRemaining + path.minutes <= Double(Balance.dinnerMinute) else {
            return .failure(.cannotReachHomeBeforeDinner)
        }

        // Release is transactional: a corrupt reservation must not leave a
        // half-interrupted world or discard money or stock.
        let previous = world
        if job.kind == .market {
            releaseMarketReservation(for: i)
            if world.failure != nil {
                world = previous
                return .failure(.interruptionFailed)
            }
        }
        world.people[i].job?.finished = true
        world.people[i].visitorReturningHome = true
        var journey = World.Journey(purpose: .home, points: path.points)
        if let reversePrefix {
            journey.points.insert(reversePrefix, at: 0)
            journey.remainingOnEdge = reverseRemaining
        }
        world.people[i].journey = journey
        return .success(())
    }
}
