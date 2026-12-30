/// An opt-in grid-centre movement constraint for resident journeys.
///
/// This rectangle is supplied by the caller and tests line segments of grid
/// centres, not the swept body or the map's sidewalk animation. It does not
/// establish a railway footprint, a clear crossing, a train hold, or permission
/// for LAN movement. By default it applies only to fair groups; the optional
/// wider scope also covers ordinary resident journeys. Animal movement may be
/// constrained separately. Visitors, vehicles, the queen and recovery are not
/// covered. After reload it always stops new entry until explicitly reset.
public struct FairResidentMovementBoundary: Codable, Equatable, Sendable {
    public let minimum: GridPoint
    public let maximum: GridPoint
    public var stopsNewEntry: Bool
    private let includesAllResidents: Bool?
    private let includesAnimals: Bool?

    public init(minimum: GridPoint, maximum: GridPoint, stopsNewEntry: Bool,
                includesAllResidents: Bool = false, includesAnimals: Bool = false) {
        self.minimum = minimum
        self.maximum = maximum
        self.stopsNewEntry = stopsNewEntry
        self.includesAllResidents = includesAllResidents ? true : nil
        self.includesAnimals = includesAnimals ? true : nil
    }

    var isValid: Bool { minimum.x <= maximum.x && minimum.y <= maximum.y }

    func contains(_ point: GridPoint) -> Bool {
        (minimum.x...maximum.x).contains(point.x) && (minimum.y...maximum.y).contains(point.y)
    }

    /// Conservative segment/rectangle intersection for the actor's grid centre.
    fileprivate func intersects(from: GridPoint, to: GridPoint) -> Bool {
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

    fileprivate var observesAllResidents: Bool {
        isValid && stopsNewEntry && coversAllResidents
    }

    fileprivate var coversAllResidents: Bool { includesAllResidents == true }
    fileprivate var coversAnimals: Bool { includesAnimals == true }
    var stopsAnimals: Bool { isValid && stopsNewEntry && coversAnimals }

    func stopsAnimal(from: GridPoint, to: GridPoint, remaining: Double, duration: Double) -> Bool {
        guard stopsAnimals else { return false }
        guard remaining.isFinite, remaining >= 0, duration.isFinite, duration > 0,
              remaining <= duration else { return true }
        if remaining > 0 && remaining < duration { return false }
        return !contains(from) && intersects(from: from, to: to)
    }
}

public enum FairResidentMovementBoundaryError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, invalidBoundary, activeTrips, occupiedOrUncertain, siteUnavailable
}

extension GameEngine {
    /// Reports resident grid centres and in-progress edges in a closed,
    /// all-resident boundary. Nil means the observation is incomplete.
    /// An empty result is not railway clearance: bodies, other traffic,
    /// presentation interpolation and train state require separate checks.
    public func fairResidentBoundaryOccupants() -> [ID]? {
        guard !world.gameOver, world.failure == nil,
              let boundary = world.fairResidentMovementBoundary else { return nil }
        return fairResidentBoundaryOccupants(in: boundary)
    }

    private func fairResidentBoundaryOccupants(in boundary: FairResidentMovementBoundary) -> [ID]? {
        guard boundary.observesAllResidents else { return nil }
        let residents = world.people.filter { !$0.isDead }
        guard Set(residents.map(\.id)).count == residents.count else { return nil }
        var occupants: [ID] = []
        for resident in residents {
            guard resident.id > 0, resident.residentBusTrip == nil,
                  !(world.feastDayState?.day == world.day &&
                    (world.feastDayState?.stalls.contains { $0.sellerID == resident.id } ?? false))
            else { return nil }
            if let journey = resident.journey {
                guard journey.next >= 1, journey.next < journey.points.count,
                      journey.pace.isFinite, journey.pace > 0,
                      journey.stepMinutes.map({
                          $0.count == journey.points.count - 1 &&
                              $0.allSatisfy { $0.isFinite && $0 > 0 }
                      }) != false,
                      let position = resident.position,
                      position == journey.points[journey.next - 1] else { return nil }
                let next = journey.points[journey.next]
                let dx = abs(Double(position.x) - Double(next.x))
                let dy = abs(Double(position.y) - Double(next.y))
                guard dx <= 1, dy <= 1, dx + dy > 0 else { return nil }
                let duration = world.journeyStepMinutes(journey, at: journey.next - 1)
                guard duration.isFinite, duration > 0,
                      journey.remainingOnEdge.isFinite, journey.remainingOnEdge >= 0,
                      journey.remainingOnEdge <= duration else { return nil }
                let moving = journey.remainingOnEdge > 0 && journey.remainingOnEdge < duration
                if boundary.contains(position) ||
                    (moving && boundary.intersects(from: position, to: next)) {
                    occupants.append(resident.id)
                }
            } else if let position = resident.position {
                if boundary.contains(position) { occupants.append(resident.id) }
            } else {
                guard let homeID = resident.homeID,
                      world.houses.contains(where: { $0.id == homeID }) else { return nil }
            }
        }
        return occupants.sorted()
    }

    /// Observes animal grid centres and in-progress edges, not full bodies or
    /// other traffic. Nil means the observation cannot establish this subset.
    public func fairAnimalBoundaryOccupants() -> [ID]? {
        guard !world.gameOver, world.failure == nil,
              let boundary = world.fairResidentMovementBoundary else { return nil }
        return fairAnimalBoundaryOccupants(in: boundary)
    }

    private func fairAnimalBoundaryOccupants(in boundary: FairResidentMovementBoundary) -> [ID]? {
        guard boundary.stopsAnimals else { return nil }
        let animalIDs = world.cats.map(\.id) + world.mice.map(\.id) +
            world.coops.flatMap { $0.animals.map(\.id) }
        guard animalIDs.allSatisfy({ $0 > 0 }), Set(animalIDs).count == animalIDs.count else { return nil }
        func occupied(position: GridPoint, journey: World.AnimalJourney?, speed: Double) -> Bool? {
            guard let journey else { return boundary.contains(position) }
            guard journey.next >= 1, journey.next < journey.points.count,
                  journey.points[journey.next - 1] == position,
                  journey.pace.isFinite, journey.pace > 0, speed.isFinite, speed > 0,
                  journey.stepMinutes.map({
                      $0.count == journey.points.count - 1 &&
                          $0.allSatisfy { $0.isFinite && $0 > 0 }
                  }) != false else { return nil }
            let next = journey.points[journey.next]
            let dx = abs(Double(position.x) - Double(next.x))
            let dy = abs(Double(position.y) - Double(next.y))
            guard dx <= 1, dy <= 1, dx + dy > 0 else { return nil }
            let length = position.x != next.x && position.y != next.y ? 2.0.squareRoot() : 1.0
            let duration = journey.stepMinutes?[journey.next - 1] ?? length * journey.pace * speed
            guard duration.isFinite, duration > 0, journey.remaining.isFinite,
                  journey.remaining >= 0, journey.remaining <= duration else { return nil }
            let moving = journey.remaining > 0 && journey.remaining < duration
            return boundary.contains(position) ||
                (moving && boundary.intersects(from: position, to: next))
        }

        var seen = Set<ID>()
        var occupants: [ID] = []
        func record(_ ids: [ID], _ isOccupied: Bool?) -> Bool {
            guard let isOccupied, !ids.isEmpty, ids.allSatisfy({ $0 > 0 && seen.insert($0).inserted })
            else { return false }
            if isOccupied { occupants.append(contentsOf: ids) }
            return true
        }
        for cat in world.cats {
            guard record([cat.id], occupied(position: cat.position, journey: cat.journey, speed: 1)) else { return nil }
        }
        for mouse in world.mice {
            guard record([mouse.id], occupied(position: mouse.position, journey: mouse.journey,
                                               speed: Balance.mouseSpeedFactor)) else { return nil }
        }
        for coop in world.coops {
            let birds = Set(coop.animals.map(\.id))
            for group in coop.foragingGroups ?? [] {
                guard group.animalIDs.allSatisfy(birds.contains) else { return nil }
                var inside = occupied(position: group.position, journey: group.nestJourney, speed: 1)
                if group.nestJourney == nil, let from = group.movedFrom, let at = group.movedAtMinute,
                   from != group.position {
                    let dx = abs(Double(from.x) - Double(group.position.x))
                    let dy = abs(Double(from.y) - Double(group.position.y))
                    guard dx <= 1, dy <= 1, dx + dy > 0 else { return nil }
                    let pace = group.movedPace ?? Balance.legacyWalkingMinutesPerHouseWidth
                    let duration = (from.x != group.position.x && from.y != group.position.y
                        ? 2.0.squareRoot() : 1.0) * pace
                    guard duration.isFinite, duration > 0 else { return nil }
                    let elapsed = Double(world.minute) - Double(at)
                    if elapsed >= 0 && elapsed < duration &&
                        boundary.intersects(from: from, to: group.position) {
                        inside = true
                    }
                }
                guard record(group.animalIDs, inside) else { return nil }
            }
        }
        return occupants.sorted()
    }

    /// Configures only the saved fair-resident constraint. Not a crossing grant.
    /// Geometry cannot be replaced or removed during a resident fair trip.
    public func setFairResidentMovementBoundary(_ boundary: FairResidentMovementBoundary?)
        -> Result<Void, FairResidentMovementBoundaryError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard boundary?.isValid != false else { return .failure(.invalidBoundary) }
        let trips = world.fairResidentTrips ?? []
        if let old = world.fairResidentMovementBoundary {
            let geometryChanged = boundary?.minimum != old.minimum || boundary?.maximum != old.maximum
            if !trips.isEmpty && geometryChanged {
                return .failure(.activeTrips)
            }
            if old.coversAllResidents &&
                (geometryChanged || boundary?.coversAllResidents != true) {
                var closed = old
                closed.stopsNewEntry = true
                guard let occupants = fairResidentBoundaryOccupants(in: closed), occupants.isEmpty else {
                    return .failure(.occupiedOrUncertain)
                }
            }
            if old.coversAnimals && (geometryChanged || boundary?.coversAnimals != true) {
                var closed = old
                closed.stopsNewEntry = true
                guard let occupants = fairAnimalBoundaryOccupants(in: closed), occupants.isEmpty else {
                    return .failure(.occupiedOrUncertain)
                }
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
