/// An opt-in grid-centre movement constraint for resident journeys.
///
/// This rectangle is supplied by the caller and tests line segments of grid
/// centres, not the swept body or the map's sidewalk animation. It does not
/// establish a railway footprint, a clear crossing, a train hold, or permission
/// for LAN movement. By default it applies only to fair groups; the optional
/// wider scope also covers ordinary resident journeys. Visitors, vehicles,
/// animals, the queen and recovery are not covered. After reload it always
/// stops new entry until explicitly reset.
public struct FairResidentMovementBoundary: Codable, Equatable, Sendable {
    public let minimum: GridPoint
    public let maximum: GridPoint
    public var stopsNewEntry: Bool
    private let includesAllResidents: Bool?

    public init(minimum: GridPoint, maximum: GridPoint, stopsNewEntry: Bool,
                includesAllResidents: Bool = false) {
        self.minimum = minimum
        self.maximum = maximum
        self.stopsNewEntry = stopsNewEntry
        self.includesAllResidents = includesAllResidents ? true : nil
    }

    var isValid: Bool { minimum.x <= maximum.x && minimum.y <= maximum.y }

    func contains(_ point: GridPoint) -> Bool {
        (minimum.x...maximum.x).contains(point.x) && (minimum.y...maximum.y).contains(point.y)
    }

    /// Conservative segment/rectangle intersection for the actor's grid centre.
    private func intersects(from: GridPoint, to: GridPoint) -> Bool {
        // Double cannot distinguish every adjacent integer at extreme coordinates.
        // Conservatively stop rather than infer clearance there.
        let exactLimit = 4_503_599_627_370_496.0
        if [from.x, from.y, to.x, to.y, minimum.x, minimum.y, maximum.x, maximum.y]
            .contains(where: { abs(Double($0)) >= exactLimit }) { return true }
        let ax = Double(from.x), ay = Double(from.y)
        let dx = Double(to.x) - ax, dy = Double(to.y) - ay
        var low = 0.0, high = 1.0
        for (start, delta, minimum, maximum) in [
            (ax, dx, Double(self.minimum.x), Double(self.maximum.x)),
            (ay, dy, Double(self.minimum.y), Double(self.maximum.y))
        ] {
            if delta == 0 {
                if start < minimum || start > maximum { return false }
            } else {
                let a = (minimum - start) / delta, b = (maximum - start) / delta
                low = max(low, min(a, b))
                high = min(high, max(a, b))
                if low > high { return false }
            }
        }
        return true
    }

    func stops(_ journey: World.Journey, in world: World) -> Bool {
        guard isValid, stopsNewEntry, (journey.purpose == .fair || includesAllResidents == true),
              journey.next >= 1, journey.next < journey.points.count else { return false }
        let duration = world.journeyStepMinutes(journey, at: journey.next - 1)
        guard duration.isFinite, duration > 0, journey.remainingOnEdge.isFinite,
              journey.remainingOnEdge >= 0, journey.remainingOnEdge <= duration else { return true }
        let from = journey.points[journey.next - 1], to = journey.points[journey.next]
        // Someone already in the rectangle, or partway along an edge, escapes.
        if journey.remainingOnEdge > 0 && journey.remainingOnEdge < duration { return false }
        return !contains(from) && intersects(from: from, to: to)
    }

    /// Suppress the existing one-minute map extrapolation if it could reach a
    /// stopped edge. The saved route and its real timings stay unchanged.
    func preventsInterpolation(_ journey: World.Journey, in world: World) -> Bool {
        guard isValid, stopsNewEntry, (journey.purpose == .fair || includesAllResidents == true),
              journey.next >= 1, journey.next < journey.points.count else { return false }
        var probe = journey
        var minutes = 0.0
        while probe.next < probe.points.count {
            if stops(probe, in: world) { return minutes <= 1 }
            let duration = world.journeyStepMinutes(probe, at: probe.next - 1)
            guard duration.isFinite, duration > 0 else { return true }
            minutes += probe.remainingOnEdge > 0 ? probe.remainingOnEdge : duration
            if minutes > 1 { return false }
            probe.next += 1
            probe.remainingOnEdge = 0
        }
        return false
    }
}

public enum FairResidentMovementBoundaryError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, invalidBoundary, activeTrips, siteUnavailable
}

extension GameEngine {
    /// Configures only the saved fair-resident constraint. Not a crossing grant.
    /// Geometry cannot be replaced or removed during a resident fair trip.
    public func setFairResidentMovementBoundary(_ boundary: FairResidentMovementBoundary?)
        -> Result<Void, FairResidentMovementBoundaryError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard boundary?.isValid != false else { return .failure(.invalidBoundary) }
        let trips = world.fairResidentTrips ?? []
        if !trips.isEmpty, let old = world.fairResidentMovementBoundary {
            guard let boundary, old.minimum == boundary.minimum, old.maximum == boundary.maximum else {
                return .failure(.activeTrips)
            }
        }
        if boundary != nil && world.fairResidentMovementBoundary == nil && !trips.isEmpty {
            guard let site = world.fairSiteReservation else { return .failure(.siteUnavailable) }
            world.fairResidentTrips = trips.map { trip in
                var trip = trip
                trip.movementBoundarySite = site
                return trip
            }
        }
        world.fairResidentMovementBoundary = boundary
        return .success(())
    }
}
