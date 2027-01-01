import Foundation

/// Stable semantic identities for the two current Walk attractions.
public enum FairWalkAttraction: String, Codable, CaseIterable, Hashable, Sendable {
    case rollerCoaster, carousel
}

public enum FairFoodStallSide: String, Codable, CaseIterable, Hashable, Sendable {
    case west, east
}

struct FairFoodStalls: Codable, Sendable {
    struct Stall: Codable, Sendable {
        let side: FairFoodStallSide
        let id: ID
        let staffID: ID
        var staffWages: Int
    }

    let firstEdition: Int
    var stalls: [Stall]

    var isValid: Bool {
        let ids = stalls.flatMap { [$0.id, $0.staffID] }
        return firstEdition > 0 && stalls.map(\.side) == FairFoodStallSide.allCases &&
            ids.allSatisfy { $0 > 0 } && Set(ids).count == ids.count &&
            stalls.allSatisfy { $0.staffWages >= 0 }
    }
}

public enum FairWalkRideStartError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, fairClosed, missingEdition, admissionRequired
    case siteUnavailable, idExhausted, invalidAttractionState, countOverflow, attractionBusy
}

public enum FairRemoteRideStartError: Error, Equatable, Sendable {
    case invalidVisitor, staleRequest, requestConflict, admissionRequired
    case ride(FairWalkRideStartError)
}

public enum FairRemoteRideFinishError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, notReserved, wrongOwner
}

public enum FairRemoteRideStatus: Equatable, Sendable {
    case active, finished, unknown
}

/// Global entity IDs, retained across editions rather than reused or invented by the UI.
struct FairAttractionIDs: Codable, Sendable {
    let rollerCoaster: ID
    let carousel: ID

    var isValid: Bool { rollerCoaster > 0 && carousel > 0 && rollerCoaster != carousel }

    func id(for attraction: FairWalkAttraction) -> ID {
        switch attraction {
        case .rollerCoaster: return rollerCoaster
        case .carousel: return carousel
        }
    }
}

/// Saved counts for one fair edition (D-876, D-879, D-896). IDs identify
/// individual attractions and stalls, not their kinds.
struct FairEditionStatistics: Codable, Sendable {
    struct Count: Codable, Sendable {
        let id: ID
        var value: Int
    }

    let startDay: Int
    private(set) var attractionVisits: [Count] = []
    private(set) var foodStallSales: [Count] = []

    func isValid() -> Bool {
        func valid(_ counts: [Count]) -> Bool {
            counts.allSatisfy { $0.id > 0 && $0.value > 0 } &&
                zip(counts, counts.dropFirst()).allSatisfy { $0.id < $1.id }
        }
        return startDay > 0 && valid(attractionVisits) && valid(foodStallSales)
    }

    mutating func recordAttractionVisit(id: ID) {
        Self.increment(id: id, counts: &attractionVisits)
    }

    mutating func recordFoodSale(id: ID) {
        Self.increment(id: id, counts: &foodStallSales)
    }

    private static func increment(id: ID, counts: inout [Count]) {
        if let index = counts.firstIndex(where: { $0.id == id }) {
            counts[index].value += 1
        } else {
            counts.append(.init(id: id, value: 1))
            counts.sort { $0.id < $1.id }
        }
    }
}

enum FairStatisticsError: Error, Equatable {
    case fairClosed, missingEdition, invalidID, countOverflow
}

extension FairState {
    /// Call only as part of committing an actual ride start. Each rider and
    /// repeat start is a separate call, even if the ride is later interrupted.
    mutating func recordRideStart(attractionID: ID, day: Int, minute: Int)
        -> Result<Void, FairStatisticsError> {
        recordCount(id: attractionID, day: day, minute: minute, isFood: false)
    }
}

extension GameEngine {
    /// Record one actual local Walk ride start (D-879/D-893), including repeats.
    /// Does not start a ride or validate the visitor's location or crossing.
    /// The caller must serialize this with clock advancement, ensure a real
    /// start, and atomically persist the world before confirming or animating it.
    public func recordLocalFairRideStart(_ attraction: FairWalkAttraction)
        -> Result<Void, FairWalkRideStartError> {
        recordFairRideStarts(attraction, count: 1, requiresLocalAdmission: true)
    }

    /// The caller authenticates the visitor, excludes an active local Walk
    /// ride, validates a real start, and persists before confirming. Replaying a
    /// receipt does not imply the reservation is still active.
    /// This does not authorize fair entry or railway crossing.
    public func recordRemoteFairRideStart(playerID: String, requestID: UUID, day: Int,
                                          attraction: FairWalkAttraction)
        -> Result<Void, FairRemoteRideStartError> {
        let current = world.fairState ?? FairState()
        if let replay = current.replayedRideStart(
            playerID: playerID, requestID: requestID, day: day, attraction: attraction
        ) { return replay }
        guard !world.gameOver else { return .failure(.ride(.gameOver)) }
        guard world.failure == nil else { return .failure(.ride(.simulationFailed)) }
        guard day == world.day else { return .failure(.staleRequest) }
        guard current.hasRemoteAdmission(playerID: playerID, day: day) else {
            return .failure(.admissionRequired)
        }
        guard current.remoteRideReservation == nil else {
            return .failure(.ride(.attractionBusy))
        }
        guard !(world.fairResidentTrips ?? []).contains(where: { $0.phase == .riding }) else {
            return .failure(.ride(.attractionBusy))
        }
        let staged = GameEngine(projecting: world)
        switch staged.recordFairRideStarts(attraction, count: 1) {
        case .success: break
        case .failure(let error): return .failure(.ride(error))
        }
        guard var fair = staged.world.fairState else { return .failure(.ride(.invalidAttractionState)) }
        fair.recordRideReceipt(playerID: playerID, requestID: requestID, day: day, attraction: attraction)
        fair.reserveRemoteRide(playerID: playerID, requestID: requestID, day: day, attraction: attraction)
        staged.world.fairState = fair
        world = staged.world
        return .success(())
    }

    /// A replayed start receipt alone is not evidence that the ride is active.
    public func remoteFairRideStatus(playerID: String, requestID: UUID) -> FairRemoteRideStatus {
        world.fairState?.remoteRideStatus(playerID: playerID, requestID: requestID) ?? .unknown
    }

    /// The caller authenticates the owner, establishes that the rider has
    /// actually left, and persists before admitting anyone else.
    public func finishRemoteFairRide(playerID: String, requestID: UUID)
        -> Result<Void, FairRemoteRideFinishError> {
        if remoteFairRideStatus(playerID: playerID, requestID: requestID) == .finished {
            return .success(())
        }
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard var fair = world.fairState else {
            return .failure(.notReserved)
        }
        switch fair.releaseRemoteRide(playerID: playerID, requestID: requestID) {
        case .failure(let error): return .failure(error)
        case .success: break
        }
        world.fairState = fair
        return .success(())
    }

    /// Commits every actual rider start as one transaction.
    func recordFairRideStarts(_ attraction: FairWalkAttraction, count: Int, requiresLocalAdmission: Bool = false)
        -> Result<Void, FairWalkRideStartError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard count > 0 else { return .failure(.invalidAttractionState) }
        guard world.isFairOpen,
              let edition = world.fairEditionStartDay else {
            return .failure(.fairClosed)
        }
        guard var fair = world.fairState,
              fair.editionStartDays.contains(edition),
              fair.editionStatistics.contains(where: { $0.startDay == edition }) else {
            return .failure(.missingEdition)
        }
        guard fair.remoteRideReservation == nil else { return .failure(.attractionBusy) }
        if requiresLocalAdmission {
            guard fair.localVisitorAdmissionDay == world.day else { return .failure(.admissionRequired) }
            guard !(world.fairResidentTrips ?? []).contains(where: { $0.phase == .riding }) else {
                return .failure(.attractionBusy)
            }
        }
        guard case .reserved = fairSiteAvailability() else { return .failure(.siteUnavailable) }

        let nextID = world.nextID
        guard nextID > 0 else { return .failure(.invalidAttractionState) }
        // Historical counters may exist in legacy saves, but must not be
        // silently rebound to a new attraction or overlap the global allocator.
        guard fair.editionStatistics.allSatisfy({ edition in
            (edition.attractionVisits + edition.foodStallSales).allSatisfy { $0.id < nextID }
        }) else { return .failure(.invalidAttractionState) }

        let ids: FairAttractionIDs
        let allocating = fair.attractionIDs == nil
        if let existing = fair.attractionIDs {
            guard existing.isValid, existing.rollerCoaster < nextID, existing.carousel < nextID,
                  fair.editionStatistics.allSatisfy({ edition in
                      edition.foodStallSales.allSatisfy {
                          $0.id != existing.rollerCoaster && $0.id != existing.carousel
                      }
                  }) else { return .failure(.invalidAttractionState) }
            ids = existing
        } else {
            guard nextID <= ID.max - 2 else { return .failure(.idExhausted) }
            ids = FairAttractionIDs(rollerCoaster: nextID, carousel: nextID + 1)
        }
        for _ in 0..<count {
            switch fair.recordRideStart(attractionID: ids.id(for: attraction), day: world.day, minute: world.minute) {
            case .failure(.fairClosed): return .failure(.fairClosed)
            case .failure(.missingEdition): return .failure(.missingEdition)
            case .failure(.invalidID): return .failure(.invalidAttractionState)
            case .failure(.countOverflow): return .failure(.countOverflow)
            case .success: break
            }
        }
        fair.attractionIDs = ids
        if allocating { world.nextID = nextID + 2 }
        world.fairState = fair
        return .success(())
    }
}

extension FairState {
    /// Call only as part of committing a served portion, including free food.
    mutating func recordFoodPortion(stallID: ID, day: Int, minute: Int)
        -> Result<Void, FairStatisticsError> {
        recordCount(id: stallID, day: day, minute: minute, isFood: true)
    }

    func totalAttractionVisits(id: ID) -> Int {
        totalCount(id: id, isFood: false)
    }

    func totalFoodStallSales(id: ID) -> Int {
        totalCount(id: id, isFood: true)
    }

    private func totalCount(id: ID, isFood: Bool) -> Int {
        editionStatistics.reduce(0) { total, edition in
            let counts = isFood ? edition.foodStallSales : edition.attractionVisits
            return total + (counts.first { $0.id == id }?.value ?? 0)
        }
    }

    private mutating func recordCount(id: ID, day: Int, minute: Int, isFood: Bool)
        -> Result<Void, FairStatisticsError> {
        guard WorldCalendar.isFairOpen(day: day, minute: minute),
              let start = WorldCalendar.fairEditionStartDay(day: day),
              editionDecisions.first(where: { $0.startDay == start })?.held != false else {
            return .failure(.fairClosed)
        }
        guard id > 0 else { return .failure(.invalidID) }
        guard let index = editionStatistics.firstIndex(where: { $0.startDay == start }) else {
            return .failure(.missingEdition)
        }
        guard totalCount(id: id, isFood: isFood) < Int.max else { return .failure(.countOverflow) }
        if isFood {
            editionStatistics[index].recordFoodSale(id: id)
        } else {
            editionStatistics[index].recordAttractionVisit(id: id)
        }
        return .success(())
    }
}
