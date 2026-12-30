/// An opt-in grid-centre movement constraint for resident journeys.
///
/// This rectangle is supplied by the caller. By default it tests only grid
/// centres. An optional caller-certified envelope expands resident checks; it
/// must include bodies and every presentation offset, including sidewalks and
/// interpolation, for every covered resident. GameCore cannot verify that
/// certification. It does not
/// establish a railway footprint, a clear crossing, a train hold, or permission
/// for LAN movement. By default it applies only to fair groups; the optional
/// wider scope also covers ordinary resident journeys. Animals, buses and
/// queen trips have separate, limited opt-in handling. Visitors, vehicle and
/// actor bodies, and recovery are not covered. After reload it always stops
/// new entry until explicitly reset.
public struct FairResidentMovementBoundary: Codable, Equatable, Sendable {
    /// Symmetric, conservative bounds in whole grid units around a resident's
    /// grid-centre path, including all body and presentation offsets. The
    /// caller must also bound hidden residents relative to their home anchor.
    public struct ResidentFootprint: Codable, Equatable, Sendable {
        public let radiusX: Int
        public let radiusY: Int

        public init(radiusX: Int, radiusY: Int) {
            self.radiusX = radiusX
            self.radiusY = radiusY
        }
    }

    public let minimum: GridPoint
    public let maximum: GridPoint
    public var stopsNewEntry: Bool
    private let includesAllResidents: Bool?
    private let includesAnimals: Bool?
    private let includesBuses: Bool?
    private let includesQueen: Bool?
    fileprivate let residentFootprint: ResidentFootprint?

    public init(minimum: GridPoint, maximum: GridPoint, stopsNewEntry: Bool,
                includesAllResidents: Bool = false, includesAnimals: Bool = false,
                includesBuses: Bool = false, includesQueen: Bool = false,
                residentFootprint: ResidentFootprint? = nil) {
        self.minimum = minimum
        self.maximum = maximum
        self.stopsNewEntry = stopsNewEntry
        self.includesAllResidents = includesAllResidents ? true : nil
        self.includesAnimals = includesAnimals ? true : nil
        self.includesBuses = includesBuses ? true : nil
        self.includesQueen = includesQueen ? true : nil
        self.residentFootprint = residentFootprint
    }

    var isValid: Bool {
        guard minimum.x <= maximum.x, minimum.y <= maximum.y else { return false }
        guard let footprint = residentFootprint else { return true }
        guard footprint.radiusX >= 0, footprint.radiusY >= 0 else { return false }
        return !minimum.x.subtractingReportingOverflow(footprint.radiusX).overflow &&
            !minimum.y.subtractingReportingOverflow(footprint.radiusY).overflow &&
            !maximum.x.addingReportingOverflow(footprint.radiusX).overflow &&
            !maximum.y.addingReportingOverflow(footprint.radiusY).overflow
    }

    /// Minkowski expansion applies only to residents; other actor scopes keep
    /// their original grid-centre semantics.
    private var residentArea: FairResidentMovementBoundary {
        guard let footprint = residentFootprint, isValid else { return self }
        return .init(minimum: .init(x: minimum.x - footprint.radiusX, y: minimum.y - footprint.radiusY),
                     maximum: .init(x: maximum.x + footprint.radiusX, y: maximum.y + footprint.radiusY),
                     stopsNewEntry: stopsNewEntry)
    }

    fileprivate func containsResident(_ point: GridPoint) -> Bool {
        residentArea.contains(point)
    }

    fileprivate func intersectsResident(from: GridPoint, to: GridPoint) -> Bool {
        let area = residentArea
        guard residentFootprint != nil else { return area.intersects(from: from, to: to) }
        // Integer bounding boxes deliberately over-report diagonal edges and
        // avoid floating-point rounding falsely clearing a tangent.
        return min(from.x, to.x) <= area.maximum.x && max(from.x, to.x) >= area.minimum.x &&
            min(from.y, to.y) <= area.maximum.y && max(from.y, to.y) >= area.minimum.y
    }

    /// Validate the complete remaining route before treating any part as clear.
    func validResidentJourney(_ journey: World.Journey, in world: World) -> Bool {
        guard journey.next >= 1, journey.next < journey.points.count,
              journey.pace.isFinite, journey.pace > 0,
              journey.remainingOnEdge.isFinite, journey.remainingOnEdge >= 0,
              journey.stepMinutes.map({
                  $0.count == journey.points.count - 1 && $0.allSatisfy { $0.isFinite && $0 > 0 }
              }) != false else { return false }
        for index in (journey.next - 1)..<(journey.points.count - 1) {
            let a = journey.points[index], b = journey.points[index + 1]
            let (dx, xOverflow) = b.x.subtractingReportingOverflow(a.x)
            let (dy, yOverflow) = b.y.subtractingReportingOverflow(a.y)
            guard !xOverflow, !yOverflow, (-1...1).contains(dx), (-1...1).contains(dy),
                  dx != 0 || dy != 0 else { return false }
            let duration = world.journeyStepMinutes(journey, at: index)
            guard duration.isFinite, duration > 0 else { return false }
            if index == journey.next - 1 && journey.remainingOnEdge > duration { return false }
        }
        return true
    }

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

    func stops(_ journey: World.Journey, position: GridPoint?, in world: World) -> Bool {
        guard stopsNewEntry, (journey.purpose == .fair || includesAllResidents == true) else { return false }
        if residentFootprint != nil {
            guard isValid, validResidentJourney(journey, in: world),
                  position == journey.points[journey.next - 1] else { return true }
        }
        guard isValid, journey.next >= 1, journey.next < journey.points.count else { return true }
        let duration = world.journeyStepMinutes(journey, at: journey.next - 1)
        guard duration.isFinite, duration > 0, journey.remainingOnEdge.isFinite,
              journey.remainingOnEdge >= 0, journey.remainingOnEdge <= duration else { return true }
        let from = journey.points[journey.next - 1], to = journey.points[journey.next]
        // Someone already in the rectangle, or partway along an edge, escapes.
        if journey.remainingOnEdge > 0 && journey.remainingOnEdge < duration { return false }
        return !containsResident(from) && intersectsResident(from: from, to: to)
    }

    /// Suppress the existing one-minute map extrapolation if it could reach a
    /// stopped edge. The saved route and its real timings stay unchanged.
    func preventsInterpolation(_ journey: World.Journey, in world: World) -> Bool {
        guard stopsNewEntry, (journey.purpose == .fair || includesAllResidents == true) else { return false }
        if residentFootprint != nil {
            guard isValid, validResidentJourney(journey, in: world) else { return true }
        }
        guard isValid, journey.next >= 1, journey.next <= journey.points.count else { return true }
        guard journey.next < journey.points.count else { return false }
        var probe = journey
        var minutes = 0.0
        while probe.next < probe.points.count {
            if stops(probe, position: probe.points[probe.next - 1], in: world) { return minutes <= 1 }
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
    var hasResidentFootprint: Bool { residentFootprint != nil }
    fileprivate var coversAnimals: Bool { includesAnimals == true }
    var stopsAnimals: Bool { isValid && stopsNewEntry && coversAnimals }
    fileprivate var coversBuses: Bool { includesBuses == true }

    /// Opt-in bus departure hold: a parked bus does not start a round whose
    /// planned grid-centre route touches the rectangle. A bus already on a
    /// round is never stopped mid-route (passengers, stop windows and ETAs
    /// depend on it), so it is reported by `fairBusBoundaryCommitments()`.
    func stopsBusDeparture(legs: [BusRoute.Leg]) -> Bool {
        guard coversBuses, stopsNewEntry else { return false }
        guard isValid else { return true }
        return routeTouches(legs.flatMap(\.points))
    }

    fileprivate var coversQueen: Bool { includesQueen == true }
    /// True while a closed, queen-covering boundary forbids new queen trips.
    var holdsQueenTrips: Bool { coversQueen && stopsNewEntry }

    /// Opt-in queen hold: a royal market trip or visit is cancelled for the day
    /// instead of starting when its possible grid-centre path touches the
    /// rectangle. An invalid rectangle stops every start. A trip already under
    /// way is never stopped; `fairQueenBoundaryCommitments()` reports it.
    func stopsQueenStart(points: [GridPoint]?) -> Bool {
        guard coversQueen, stopsNewEntry else { return false }
        guard isValid, let points else { return true }
        return routeTouches(points)
    }

    fileprivate func routeTouches(_ points: [GridPoint]) -> Bool {
        if points.contains(where: contains) { return true }
        return zip(points, points.dropFirst()).contains { intersects(from: $0, to: $1) }
    }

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
    private func queenRemainingPoints(_ journey: World.Journey, position: GridPoint,
                                      usesCarriage: Bool) -> [GridPoint]? {
        guard journey.next >= 1, journey.next < journey.points.count,
              journey.pace.isFinite, journey.pace > 0,
              journey.remainingOnEdge.isFinite, journey.remainingOnEdge >= 0,
              journey.stepMinutes.map({
                  $0.count == journey.points.count - 1 &&
                      $0.allSatisfy { $0.isFinite && $0 > 0 }
              }) != false,
              usesCarriage || journey.points[journey.next - 1] == position else { return nil }
        let duration = world.journeyStepMinutes(journey, at: journey.next - 1)
        guard duration.isFinite, duration > 0, journey.remainingOnEdge <= duration else { return nil }
        let points = Array(journey.points[(journey.next - 1)...])
        guard zip(points, points.dropFirst()).allSatisfy({ a, b in
            let dx = abs(Double(a.x) - Double(b.x))
            let dy = abs(Double(a.y) - Double(b.y))
            return dx <= 1 && dy <= 1 && dx + dy > 0
        }) else { return nil }
        return points
    }

    /// Reports resident positions and in-progress edges in a closed,
    /// all-resident boundary, using the caller's envelope if provided.
    /// Nil means the observation is incomplete. An empty result is not railway
    /// clearance: the envelope is unverified, and other traffic and train
    /// state require separate checks.
    public func fairResidentBoundaryOccupants() -> [ID]? {
        guard !world.gameOver, world.failure == nil,
              let boundary = world.fairResidentMovementBoundary else { return nil }
        return fairResidentBoundaryOccupants(in: boundary)
    }

    /// Full-envelope observation only. Unlike the legacy centre-only report,
    /// this is nil when no caller-certified resident envelope was supplied.
    /// Even an empty result is not a railway clearance or certification of
    /// the envelope, presentation, or any other traffic.
    public func fairResidentFootprintBoundaryOccupants() -> [ID]? {
        guard !world.gameOver, world.failure == nil,
              let boundary = world.fairResidentMovementBoundary,
              boundary.hasResidentFootprint else { return nil }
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
                guard boundary.validResidentJourney(journey, in: world) else { return nil }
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
                if boundary.containsResident(position) ||
                    (moving && boundary.intersectsResident(from: position, to: next)) {
                    occupants.append(resident.id)
                }
            } else if let position = resident.position {
                if boundary.containsResident(position) { occupants.append(resident.id) }
            } else {
                guard let homeID = resident.homeID,
                      let home = world.houses.first(where: { $0.id == homeID }) else { return nil }
                if boundary.hasResidentFootprint &&
                    world.houses.filter({ $0.id == homeID }).count != 1 { return nil }
                if boundary.hasResidentFootprint && boundary.containsResident(home.position) {
                    occupants.append(resident.id)
                }
            }
        }
        return occupants.sorted()
    }

    /// Bus vehicle indices (0 or 1) that are inside a bus-covering boundary or
    /// whose remaining saved round route still touches it. Grid centres only: it
    /// ignores the vehicle body, other traffic and train state, and is no
    /// crossing clearance. A bus mid-round is observed, not stopped. Nil means
    /// not observable (no bus-covering boundary, missing service, invalid state).
    public func fairBusBoundaryCommitments() -> [Int]? {
        guard !world.gameOver, world.failure == nil,
              let boundary = world.fairResidentMovementBoundary else { return nil }
        return fairBusBoundaryCommitments(in: boundary)
    }

    private func fairBusBoundaryCommitments(in boundary: FairResidentMovementBoundary) -> [Int]? {
        guard boundary.isValid, boundary.stopsNewEntry, boundary.coversBuses,
              let service = world.busService else { return nil }
        var result: [Int] = []
        for index in 0...1 {
            guard let bus = service.forVehicle(index) else {
                if index == 1 { continue }
                return nil
            }
            guard validBusService(bus) else { return nil }
            if bus.phase == .parked {
                if boundary.contains(bus.station) { result.append(index) }
                continue
            }
            guard bus.legs.indices.contains(bus.legIndex),
                  bus.legs[bus.legIndex].points.indices.contains(bus.edgeIndex),
                  bus.edgeElapsed.isFinite, bus.edgeElapsed >= 0 else { return nil }
            var remaining = Array(bus.legs[bus.legIndex].points[bus.edgeIndex...])
            for leg in bus.legs.dropFirst(bus.legIndex + 1) { remaining += leg.points }
            if boundary.routeTouches(remaining) { result.append(index) }
        }
        return result
    }

    /// True when the queen (carriage or on foot) is inside a queen-covering
    /// boundary or any trip she may still take today could touch it: saved
    /// route ahead plus every possible onward or return path. A trip under way
    /// is observed, not stopped. Grid
    /// centres only; ignores bodies, other traffic and train state, and is no
    /// crossing clearance. Nil means not observable or uncertain (no
    /// queen-covering boundary, unroutable path, inconsistent saved state).
    public func fairQueenBoundaryCommitments() -> Bool? {
        guard !world.gameOver, world.failure == nil,
              let boundary = world.fairResidentMovementBoundary else { return nil }
        return fairQueenBoundaryCommitments(in: boundary)
    }

    private func fairQueenBoundaryCommitments(in boundary: FairResidentMovementBoundary) -> Bool? {
        guard boundary.isValid, boundary.stopsNewEntry, boundary.coversQueen,
              !WorldCalendar.isFeastDay(day: world.day) else { return nil }
        if boundary.contains(world.main.position) { return true }
        var points: [GridPoint] = []
        if let trip = world.queenMarketTrip {
            if trip.day == world.day, trip.phase != .done {
                guard let path = queenMarketPotentialPoints(trip) else { return nil }
                points += path
            } else if trip.position != world.main.position && trip.phase != .done { return nil }
        }
        if let visit = world.queenVisitTrip {
            if visit.day == world.day, visit.phase != .done {
                guard let path = queenVisitPotentialPoints(visit) else { return nil }
                points += path
            } else if visit.position != world.main.position && visit.phase != .done { return nil }
        }
        return points.contains(where: boundary.contains) || boundary.routeTouches(points)
    }

    /// Every grid-centre path the market trip could still follow. Nil if any
    /// path cannot be established.
    func queenMarketPotentialPoints(_ trip: World.QueenMarketTrip) -> [GridPoint]? {
        // A carriage can start its next leg from a road access point rather
        // than the market centre; that future route is not yet established.
        guard trip.usesCarriage != true else { return nil }
        var points: [GridPoint] = []
        if let journey = trip.journey {
            guard let ahead = queenRemainingPoints(journey, position: trip.position,
                                                   usesCarriage: trip.usesCarriage == true) else { return nil }
            points += ahead
        }
        func path(_ a: GridPoint, _ b: GridPoint) -> [GridPoint]? {
            if a == b { return [a] }
            return route(a, b)?.points
        }
        points.append(trip.position)
        if trip.phase == .returning {
            return trip.journey == nil && trip.position != world.main.position ? nil : points
        }
        let markets = (world.marketDays ?? []).compactMap { day in
            world.buildings.first(where: { $0.id == day.buildingID })?.position
        }
        if trip.phase == .planned || trip.phase == .outbound || trip.phase == .waiting {
            var origins = Set(markets + [trip.position])
            if let end = trip.journey?.points.last { origins.insert(end) }
            if let market = world.buildings.first(where: { $0.id == trip.marketID }) {
                origins.insert(market.position)
            }
            for origin in StarterLayout.sorted(origins) {
                guard let home = path(origin, world.main.position) else { return nil }
                points += home
                for market in markets where market != origin {
                    guard let onward = path(origin, market) else { return nil }
                    points += onward
                }
            }
        } else {
            return nil
        }
        return points
    }

    func queenVisitPotentialPoints(_ visit: World.QueenVisitTrip) -> [GridPoint]? {
        var points: [GridPoint] = [visit.position]
        var outwardPoints: [GridPoint] = []
        if let journey = visit.journey {
            guard let ahead = queenRemainingPoints(journey, position: visit.position,
                                                   usesCarriage: visit.usesCarriage == true) else { return nil }
            points += ahead
            if visit.phase == .outbound { outwardPoints = ahead }
        } else if visit.phase == .outbound || visit.phase == .returning {
            return nil
        }
        if visit.usesCarriage == true {
            if let back = visit.returnJourney {
                guard let backPoints = queenRemainingPoints(back, position: visit.position,
                                                            usesCarriage: true) else { return nil }
                points += backPoints
            } else if visit.phase != .returning { return nil }
            if visit.phase == .openingBridge && visit.journey == nil { return nil }
            return points
        }
        if visit.phase == .openingBridge, visit.journey == nil {
            guard let id = visit.buildingID,
                  let target = world.houses.first(where: { $0.id == id })?.position ??
                    world.buildings.first(where: { $0.id == id })?.position,
                  let there = route(visit.position, target) else { return nil }
            points += there.points
            outwardPoints = there.points
        }
        if visit.phase != .returning {
            // A deadline can redirect the queen home at any point on the
            // outward leg, not just from the selected destination.
            for position in [visit.position] + outwardPoints {
                guard let back = route(position, world.main.position) else { return nil }
                points += back.points
            }
        }
        return points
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
            let residentGeometryChanged = geometryChanged || boundary?.residentFootprint != old.residentFootprint
            if !trips.isEmpty && residentGeometryChanged {
                return .failure(.activeTrips)
            }
            if old.coversAllResidents &&
                (residentGeometryChanged || boundary?.coversAllResidents != true) {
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
            if old.coversQueen && (geometryChanged || boundary?.coversQueen != true) {
                var closed = old
                closed.stopsNewEntry = true
                guard fairQueenBoundaryCommitments(in: closed) == false else {
                    return .failure(.occupiedOrUncertain)
                }
            }
            if old.coversBuses && (geometryChanged || boundary?.coversBuses != true) {
                var closed = old
                closed.stopsNewEntry = true
                guard let committed = fairBusBoundaryCommitments(in: closed), committed.isEmpty else {
                    return .failure(.occupiedOrUncertain)
                }
            }
        }
        if boundary != nil && world.fairResidentMovementBoundary == nil && !trips.isEmpty {
            var updated: [World.FairResidentTrip] = []
            for trip in trips {
                var trip = trip
                if trip.movementBoundarySite == nil {
                    guard trip.day == world.day, let site = world.fairSiteReservation else {
                        return .failure(.siteUnavailable)
                    }
                    trip.movementBoundarySite = site
                }
                updated.append(trip)
            }
            world.fairResidentTrips = updated
        }
        world.fairResidentMovementBoundary = boundary
        return .success(())
    }
}
