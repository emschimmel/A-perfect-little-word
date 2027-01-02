import Foundation

/// A reserved plot, not an entrance or a claim that the railway can be crossed.
/// The dimensions fit the existing coaster and carousel models (D-865/D-893).
struct FairSite: Codable, Equatable, Sendable {
    static let width = 14
    static let depth = 9
    static let obstacleMargin = 3
    // The integer grid column inside the north-fence opening in FairSiteScenery.
    static let residentGateOffset = 9

    let origin: GridPoint

    var fitsGrid: Bool {
        !origin.x.addingReportingOverflow(Self.width - 1).overflow &&
            !origin.y.addingReportingOverflow(Self.depth - 1).overflow
    }

    var cells: Set<GridPoint>? {
        let (lastX, overflowX) = origin.x.addingReportingOverflow(Self.width - 1)
        let (lastY, overflowY) = origin.y.addingReportingOverflow(Self.depth - 1)
        guard !overflowX, !overflowY else { return nil }
        return Set((origin.y...lastY).flatMap { y in
            (origin.x...lastX).map { x in GridPoint(x: x, y: y) }
        })
    }

    var coasterCenter: GridPoint? {
        guard cells != nil else { return nil }
        return GridPoint(x: origin.x + 4, y: origin.y + 3)
    }

    var carouselCenter: GridPoint? {
        guard cells != nil else { return nil }
        return GridPoint(x: origin.x + 11, y: origin.y + 3)
    }

    var residentGate: (outside: GridPoint, inside: GridPoint)? {
        let (x, xOverflow) = origin.x.addingReportingOverflow(Self.residentGateOffset)
        let (y, yOverflow) = origin.y.subtractingReportingOverflow(1)
        guard fitsGrid, !xOverflow, !yOverflow else { return nil }
        return (GridPoint(x: x, y: y), GridPoint(x: x, y: origin.y))
    }

    /// The clear aisle between the rides leads to either food-stall counter.
    func residentStallPath(for side: FairFoodStallSide) -> [GridPoint]? {
        guard cells != nil else { return nil }
        let x = origin.x + Self.residentGateOffset
        let y = origin.y
        let stallX = side == .west ? 2 : 4
        return (0...6).map { GridPoint(x: x, y: y + $0) } +
            (stallX...8).reversed().map { GridPoint(x: origin.x + $0, y: y + 6) } +
            [GridPoint(x: origin.x + stallX, y: y + 7)]
    }

    func residentRidePath(for side: FairFoodStallSide) -> [GridPoint]? {
        guard let stall = residentStallPath(for: side),
              let corner = stall.firstIndex(of: GridPoint(x: origin.x + Self.residentGateOffset,
                                                          y: origin.y + 6)) else { return nil }
        return Array(stall[corner...].reversed()) + (3...5).reversed().map {
            GridPoint(x: origin.x + Self.residentGateOffset, y: origin.y + $0)
        }
    }

    static func expanded(_ cells: Set<GridPoint>) -> Set<GridPoint> {
        var result = cells
        for point in cells {
            for dx in -obstacleMargin...obstacleMargin {
                for dy in -obstacleMargin...obstacleMargin {
                    let (x, ox) = point.x.addingReportingOverflow(dx)
                    let (y, oy) = point.y.addingReportingOverflow(dy)
                    if !ox && !oy { result.insert(GridPoint(x: x, y: y)) }
                }
            }
        }
        return result
    }

    func intersectsExpanded(_ anchors: Set<GridPoint>) -> Bool {
        guard fitsGrid else { return false }
        let lastX = origin.x + (Self.width - 1)
        let lastY = origin.y + (Self.depth - 1)
        let (minX, minXOverflow) = origin.x.subtractingReportingOverflow(Self.obstacleMargin)
        let (minY, minYOverflow) = origin.y.subtractingReportingOverflow(Self.obstacleMargin)
        let (maxX, maxXOverflow) = lastX.addingReportingOverflow(Self.obstacleMargin)
        let (maxY, maxYOverflow) = lastY.addingReportingOverflow(Self.obstacleMargin)
        let xRange = (minXOverflow ? Int.min : minX)...(maxXOverflow ? Int.max : maxX)
        let yRange = (minYOverflow ? Int.min : minY)...(maxYOverflow ? Int.max : maxY)
        return anchors.contains { xRange.contains($0.x) && yRange.contains($0.y) }
    }
}

/// An unavailable result is saved too: a reload must not silently choose a
/// different plot in the middle of an edition.
struct FairSitePlan: Codable, Sendable {
    let editionStartDay: Int
    let site: FairSite?
}

enum FairSiteAvailability {
    case outsideFairWeek, unavailable, obstructed, reserved(FairSite)

    var view: FairSiteAvailabilityView {
        switch self {
        case .outsideFairWeek:
            return FairSiteAvailabilityView(status: .outsideFairWeek, site: nil)
        case .unavailable:
            return FairSiteAvailabilityView(status: .unavailable, site: nil)
        case .obstructed:
            return FairSiteAvailabilityView(status: .obstructed, site: nil)
        case .reserved(let site):
            guard let coaster = site.coasterCenter, let carousel = site.carouselCenter else {
                return FairSiteAvailabilityView(status: .unavailable, site: nil)
            }
            return FairSiteAvailabilityView(status: .reserved,
                site: FairSiteView(origin: site.origin, width: FairSite.width, depth: FairSite.depth,
                                   coasterCenter: coaster, carouselCenter: carousel))
        }
    }
}

extension World {
    /// The reservation does not grant access or establish Walk collision.
    var fairSiteReservation: FairSite? {
        Self.fairSiteReservation(edition: fairEditionStartDay, plan: fairState?.sitePlan,
                                 station: trainStation?.position, castle: main.position)
    }

    static func fairSiteReservation(edition: Int?, plan: FairSitePlan?,
                                    station: GridPoint?, castle: GridPoint) -> FairSite? {
        guard let edition, let plan, plan.editionStartDay == edition,
              let site = plan.site, site.fitsGrid, let station else { return nil }
        let (minimumY, stationOverflow) = station.y.addingReportingOverflow(3)
        let (castleClearY, castleOverflow) = castle.y.addingReportingOverflow(16)
        guard !stationOverflow, !castleOverflow,
              site.origin.y >= max(minimumY, castleClearY) else { return nil }
        // SceneBuilder's existing ground extends 1,500 cells around the castle.
        let x = Double(site.origin.x) - Double(castle.x)
        let y = Double(site.origin.y) - Double(castle.y)
        guard x >= -1499, x + Double(FairSite.width) <= 1499,
              y >= -1499, y + Double(FairSite.depth) <= 1499 else { return nil }
        return site
    }

    var fairSiteClearance: Set<GridPoint> {
        let current = fairSiteReservation?.cells.map(FairSite.expanded) ?? []
        return current.union(fairResidentTripClearance())
    }

    func fairResidentTripClearance(before edition: Int? = nil) -> Set<GridPoint> {
        Self.fairResidentTripClearance(fairResidentTrips ?? [], before: edition)
    }

    static func fairResidentTripClearance(_ trips: [FairResidentTrip], before edition: Int? = nil) -> Set<GridPoint> {
        var reserved: Set<GridPoint> = []
        for trip in trips where edition.map({ trip.day < $0 }) ?? true {
            if let cells = trip.movementBoundarySite?.cells {
                reserved.formUnion(FairSite.expanded(cells))
            }
            reserved.formUnion(trip.outwardPoints)
            for (a, b) in zip(trip.outwardPoints, trip.outwardPoints.dropFirst())
                where a.x != b.x && a.y != b.y {
                reserved.insert(GridPoint(x: a.x, y: b.y))
                reserved.insert(GridPoint(x: b.x, y: a.y))
            }
        }
        return reserved
    }
}

extension GameEngine {
    /// Selection also avoids actors and journeys. Once reserved, only actual
    /// placed objects and infrastructure can obstruct the site (D-865/D-893).
    /// The existing margin protects objects represented by a centre cell.
    private func fairSiteObstacleAnchors(includeActors: Bool) -> Set<GridPoint> {
        var anchors = includeActors ? busOccupiedCells() : busFixedOccupiedCells()
        anchors.formUnion(world.roads)
        if let service = world.busService { anchors.formUnion(service.stationFootprint) }
        return anchors
    }

    func fairSiteAvailability() -> FairSiteAvailability {
        // Avoid copying the entire World in the deeply nested route planner.
        guard let edition = WorldCalendar.fairEditionStartDay(day: world.day),
              world.fairState?.decision(for: edition)?.held != false else {
            return .outsideFairWeek
        }
        guard let plan = world.fairState?.sitePlan,
              plan.editionStartDay == edition,
              let site = World.fairSiteReservation(edition: edition, plan: plan,
                  station: world.trainStation?.position, castle: world.main.position) else { return .unavailable }
        // A plan saved by an older version may already overlap an unfinished
        // earlier-edition journey. Hide its fence until that journey ends.
        guard let cells = site.cells,
              cells.isDisjoint(with: World.fairResidentTripClearance(world.fairResidentTrips ?? [],
                                                                     before: edition)) else {
            return .obstructed
        }
        return site.intersectsExpanded(fairSiteObstacleAnchors(includeActors: false)) ? .obstructed : .reserved(site)
    }

    /// Runs once per reached edition, after old-save world migrations.
    func reconcileFairSite() {
        guard world.failure == nil, let edition = world.fairEditionStartDay,
              world.fairState?.sitePlan?.editionStartDay != edition else { return }
        let site = chooseFairSite()
        world.fairState?.sitePlan = FairSitePlan(editionStartDay: edition, site: site)
    }

    private func chooseFairSite() -> FairSite? {
        guard let station = world.trainStation else { return nil }
        let (firstY, stationOverflow) = station.position.y.addingReportingOverflow(3)
        // The map's pond lies south of the castle. This conservative bound
        // also keeps the plot clear of the moat and nearby visual scenery.
        let (castleClearY, castleOverflow) = world.main.position.y.addingReportingOverflow(16)
        guard !stationOverflow, !castleOverflow else { return nil }
        let startY = max(firstY, castleClearY)
        // A delayed group may still need its old site and saved return route,
        // even in a later edition and while it has no active walking journey.
        let blocked = FairSite.expanded(fairSiteObstacleAnchors(includeActors: true))
            .union(world.fairSiteClearance)
        // D-392: test paths against buildings and water. Also conservatively
        // exclude known scenery anchors; this is not the Walk scene geometry.
        var routeObstacles = blockedCells
        routeObstacles.formUnion(world.gatherables.map(\.position))
        routeObstacles.formUnion((world.meadows ?? []).map(\.position))
        if let service = world.busService { routeObstacles.formUnion(service.stationFootprint) }
        let square = fairSquareAccessAnchors(obstacles: routeObstacles)
        guard !square.isEmpty else { return nil }
        let occupiedHomes = Set(world.people.filter { !$0.isDead }.compactMap(\.homeID))
        let connectedHomes = world.houses.sorted { $0.id < $1.id }.filter { house in
            occupiedHomes.contains(house.id) && !StarterLayout.waterCells.contains(house.position) &&
                fairGridReachable(from: [house.position], to: square, blocked: routeObstacles)
        }.map(\.position)
        // Finite deterministic search; no suitable plot is an explicit result.
        for south in 0...64 {
            let (y, oy) = startY.addingReportingOverflow(south)
            guard !oy else { break }
            for distance in 0...64 {
                for offset in distance == 0 ? [0] : [-distance, distance] {
                    let (x, ox) = station.position.x.addingReportingOverflow(offset)
                    guard !ox else { continue }
                    let site = FairSite(origin: GridPoint(x: x, y: y))
                    let relativeX = Double(x) - Double(world.main.position.x)
                    let relativeY = Double(y) - Double(world.main.position.y)
                    guard relativeX >= -1499, relativeX + Double(FairSite.width) <= 1499,
                          relativeY >= -1499, relativeY + Double(FairSite.depth) <= 1499 else { continue }
                    guard let cells = site.cells, cells.isDisjoint(with: blocked) else { continue }
                    guard fairGateHasGridAccess(site: site, square: square,
                                                connectedHomes: connectedHomes,
                                                obstacles: routeObstacles) else { continue }
                    return site
                }
            }
        }
        return nil
    }
}
