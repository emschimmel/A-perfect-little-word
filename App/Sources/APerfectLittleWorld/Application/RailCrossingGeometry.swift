import Foundation
import GameCore

/// Geometry evidence for a proposed fair route, not a route, access permission,
/// occupancy report or interlock grant. All coordinates use the connection's
/// local village frame. Recompute whenever the snapshot or topology changes.
struct RailCrossingGeometry {
    struct Point: Equatable {
        let x: Double
        let y: Double

        fileprivate var isValid: Bool {
            x.isFinite && y.isFinite && abs(x) <= 1_000_000 && abs(y) <= 1_000_000
        }
    }

    struct TrackSection: Equatable {
        let segmentIndex: Int
        let entry: Point
        let exit: Point
    }

    /// Axis-aligned bounds covering the whole actor throughout the movement.
    struct Footprint: Equatable {
        let halfWidth: Double
        let halfDepth: Double

        fileprivate var isValid: Bool {
            [halfWidth, halfDepth].allSatisfy { $0.isFinite && $0 > 0 && $0 <= 1_000_000 }
        }
    }

    enum Movement: Equatable {
        case outside
        case entering
        case leaving
        case inside
        case traversing
        case unknown
    }

    enum TrainIntersection: Equatable {
        case mayIntersect
        case noIntersection
        case unknown
    }

    /// Only excludes a repositioning across the track corridor, expanded by
    /// the Walk collision radius. This is not evidence of an unobstructed
    /// escape or of clearance for the complete actor and moving trains.
    static func fairEvacuationAvoidsTracks(snapshot: WorldSnapshot, connection: LANRailConnection,
                                           from: Point, to: Point, collisionRadius: Double) -> Bool {
        guard from.isValid, to.isValid, collisionRadius.isFinite,
              collisionRadius > 0, collisionRadius <= 1_000_000, let station = snapshot.trainStation,
              connection.villages.allSatisfy({
                  $0.isConnected && !$0.isRecoveryOnly && $0.layout != nil
              }),
              let placements = connection.placements(), placements.count >= 2,
              let local = placements.first(where: { $0.participantID == connection.localParticipantID }),
              local.station == station.position,
              placements.allSatisfy({ $0.station.y == station.position.y }) else { return false }
        let trackY = Double(station.position.y)
        // Wider than the rendered rails and crossing arms; do not infer a
        // crossing permit or a complete train/person footprint from this.
        let margin = 2.0 + collisionRadius
        return (from.y < trackY - margin && to.y < trackY - margin) ||
            (from.y > trackY + margin && to.y > trackY + margin)
    }

    let trackSections: [TrackSection]
    private let connection: LANRailConnection
    private let minX: Double
    private let maxX: Double
    private let minY: Double
    private let maxY: Double
    private let routeMinX: Double
    private let routeMaxX: Double
    private let routeMinY: Double
    private let routeMaxY: Double

    /// Requires an explicit candidate route ending within the reserved site.
    /// The envelope includes both lanes, their crossovers and station ends.
    /// It is deliberately wider than the rails, matching the existing barrier
    /// positions; it is not a proven clearance for arbitrary actor footprints.
    init?(snapshot: WorldSnapshot, connection: LANRailConnection, route: [Point]) {
        guard snapshot.schemaVersion >= 85, let station = snapshot.trainStation,
              let fair = snapshot.fair, fair.isFairWeek,
              let availability = fair.siteAvailability, availability.status == .reserved,
              let site = availability.site, site.width > 0, site.depth > 0,
              route.count >= 2, route.allSatisfy(\.isValid),
              connection.villages.allSatisfy({ $0.layout != nil }),
              let placements = connection.placements(), placements.count >= 2,
              let local = placements.first(where: { $0.participantID == connection.localParticipantID }),
              local.station == station.position,
              Set(placements.map(\.station.x)).count == placements.count,
              placements.allSatisfy({ $0.station.y == station.position.y }),
              let first = placements.min(by: { $0.station.x < $1.station.x }),
              let last = placements.max(by: { $0.station.x < $1.station.x }),
              let routeMinX = route.map(\.x).min(), let routeMaxX = route.map(\.x).max(),
              let routeMinY = route.map(\.y).min(), let routeMaxY = route.map(\.y).max(),
              let end = route.last else { return nil }
        let (lastSiteX, overflowX) = site.origin.x.addingReportingOverflow(site.width - 1)
        let (lastSiteY, overflowY) = site.origin.y.addingReportingOverflow(site.depth - 1)
        guard !overflowX, !overflowY,
              [site.origin.x, site.origin.y, lastSiteX, lastSiteY].allSatisfy({
                  (-1_000_000...1_000_000).contains($0)
              }),
              [site.coasterCenter, site.carouselCenter].allSatisfy({
                  (site.origin.x...lastSiteX).contains($0.x) &&
                      (site.origin.y...lastSiteY).contains($0.y)
              }),
              end.x >= Double(site.origin.x) - 0.5, end.x <= Double(lastSiteX) + 0.5,
              end.y >= Double(site.origin.y) - 0.5, end.y <= Double(lastSiteY) + 0.5 else {
            return nil
        }

        minX = Double(first.station.x) - 0.9
        maxX = Double(last.station.x) + 0.9
        minY = Double(station.position.y) - 0.9
        maxY = Double(station.position.y) + 0.9
        // A route beginning on the railway is not evidence of a complete
        // approach. Movement assessment below still recognises exits.
        guard let start = route.first, start.y < minY, end.y > maxY else { return nil }

        var sections: [TrackSection] = []
        for index in 0..<(route.count - 1) {
            if let clipped = Self.clip(from: route[index], to: route[index + 1],
                                       minX: minX, maxX: maxX, minY: minY, maxY: maxY) {
                sections.append(TrackSection(segmentIndex: index, entry: clipped.0, exit: clipped.1))
            }
        }
        guard let firstSection = sections.first, let lastSection = sections.last,
              abs(firstSection.entry.y - minY) < 1e-8,
              abs(lastSection.exit.y - maxY) < 1e-8,
              zip(sections, sections.dropFirst()).allSatisfy({ previous, next in
                  next.segmentIndex == previous.segmentIndex + 1 &&
                      abs(previous.exit.x - next.entry.x) < 1e-8 &&
                      abs(previous.exit.y - next.entry.y) < 1e-8
              }) else { return nil }
        trackSections = sections
        self.connection = connection
        self.routeMinX = routeMinX
        self.routeMaxX = routeMaxX
        self.routeMinY = routeMinY
        self.routeMaxY = routeMaxY
    }

    func matches(connection: LANRailConnection) -> Bool {
        self.connection == connection
    }

    /// Classifies a swept actor footprint against the entire conservative track
    /// envelope, including bypasses away from the candidate route. The caller
    /// must account for rotations in its bounds. `.leaving` is not an
    /// instruction to stop an existing occupant. Unknown is not clearance.
    func movement(from: Point, to: Point, footprint: Footprint) -> Movement {
        guard from.isValid, to.isValid, footprint.isValid else { return .unknown }
        let left = minX - footprint.halfWidth, right = maxX + footprint.halfWidth
        let north = minY - footprint.halfDepth, south = maxY + footprint.halfDepth
        func contains(_ point: Point) -> Bool {
            (left...right).contains(point.x) && (north...south).contains(point.y)
        }
        let startsInside = contains(from)
        let endsInside = contains(to)
        switch (startsInside, endsInside) {
        case (true, true): return .inside
        case (true, false): return .leaving
        case (false, true): return .entering
        case (false, false):
            return Self.clip(from: from, to: to, minX: left, maxX: right,
                             minY: north, maxY: south) == nil ? .outside : .traversing
        }
    }

    /// Tests one observed train's swept centre against the candidate route's
    /// bounding box expanded by explicit footprints. False positives are
    /// expected. Negative evidence for one sweep never proves global clearance.
    func trainIntersection(from: Point, to: Point, trainHalfLength: Double,
                           trainHalfWidth: Double, routeHalfWidth: Double) -> TrainIntersection {
        guard from.isValid, to.isValid,
              [trainHalfLength, trainHalfWidth, routeHalfWidth].allSatisfy({
                  $0.isFinite && $0 > 0 && $0 <= 1_000_000
              }) else {
            return .unknown
        }
        let xMargin = trainHalfLength + routeHalfWidth
        let yMargin = trainHalfWidth + routeHalfWidth
        return Self.clip(from: from, to: to,
                         minX: routeMinX - xMargin, maxX: routeMaxX + xMargin,
                         minY: routeMinY - yMargin, maxY: routeMaxY + yMargin) == nil
            ? .noIntersection : .mayIntersect
    }

    private static func clip(from: Point, to: Point, minX: Double, maxX: Double,
                             minY: Double, maxY: Double) -> (Point, Point)? {
        let dx = to.x - from.x
        let dy = to.y - from.y
        var lower = 0.0
        var upper = 1.0
        for (origin, delta, minimum, maximum) in [
            (from.x, dx, minX, maxX), (from.y, dy, minY, maxY)
        ] {
            if delta == 0 {
                guard (minimum...maximum).contains(origin) else { return nil }
            } else {
                let a = (minimum - origin) / delta
                let b = (maximum - origin) / delta
                lower = max(lower, min(a, b))
                upper = min(upper, max(a, b))
                guard lower <= upper else { return nil }
            }
        }
        return (Point(x: from.x + lower * dx, y: from.y + lower * dy),
                Point(x: from.x + upper * dx, y: from.y + upper * dy))
    }
}
