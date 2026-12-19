/// An axis-aligned outdoor obstruction in standard house-width coordinates.
/// Rectangles may conservatively enclose nonrectangular scenery.
public struct OutdoorWalkRectangle: Equatable, Sendable {
    public let minX: Double
    public let maxX: Double
    public let minY: Double
    public let maxY: Double

    public init?(minX: Double, maxX: Double, minY: Double, maxY: Double) {
        guard minX.isFinite, maxX.isFinite, minY.isFinite, maxY.isFinite,
              minX <= maxX, minY <= maxY else { return nil }
        self.minX = minX
        self.maxX = maxX
        self.minY = minY
        self.maxY = maxY
    }
}

/// Completeness must be established by the shared scene/spawn integration;
/// the geometry model cannot infer omitted objects or omitted start positions.
public enum OutdoorWalkInputCompleteness: Sendable {
    case complete
    case incomplete
}

public enum OutdoorWalkPlacementError: Error, Equatable, Sendable {
    case geometryIncomplete, spawnSetIncomplete, invalidSpawnPosition, duplicateSpawnPosition
    case invalidClearance, invalidSearchLimit, searchAreaTooLarge
    case mapNotInstalled, worldStateUnavailable, staleWorldState
}

/// A conservative, finite outdoor pedestrian reachability model. Coordinates
/// use the same x/y axes and house-width units as GridPoint.
///
/// The caller must provide *all* blocking geometry, including water, the
/// current bridge state and presentation-only scenery. This type cannot
/// establish that the supplied geometry matches the rendered scene. Bounds
/// describe the allowed area for the visitor's centre, not the map's edges.
/// Rectangularly expanding obstacles by the visitor radius is conservative.
///
/// Routes use orthogonal grid steps: nil means no route was found on this
/// grid, not that no continuous route exists. Every returned step is checked
/// as a complete segment, not merely at its endpoints.
public struct OutdoorWalkMap: Sendable {
    public let bounds: OutdoorWalkRectangle
    public let obstacles: [OutdoorWalkRectangle]
    /// Scenery that excludes an item but does not prevent visitor movement.
    public let placementObstacles: [OutdoorWalkRectangle]
    public let visitorRadius: Double
    /// Nil until the complete set has been explicitly supplied and validated.
    public private(set) var validSpawnPositions: [GridPoint]?

    public init?(bounds: OutdoorWalkRectangle, obstacles: [OutdoorWalkRectangle],
                 visitorRadius: Double, placementObstacles: [OutdoorWalkRectangle] = []) {
        guard visitorRadius.isFinite, visitorRadius >= 0,
              (obstacles + placementObstacles).allSatisfy({
                  ($0.minX - visitorRadius).isFinite && ($0.maxX + visitorRadius).isFinite &&
                  ($0.minY - visitorRadius).isFinite && ($0.maxY + visitorRadius).isFinite
              }) else { return nil }
        self.bounds = bounds
        self.obstacles = obstacles
        self.placementObstacles = placementObstacles
        self.visitorRadius = visitorRadius
        self.validSpawnPositions = nil
    }

    /// Validates a complete, nonempty set of possible outdoor Walk starts.
    /// The caller attests completeness; this cannot independently prove that
    /// the geometry or start set matches the rendered scene.
    public func validatingPlacementInputs(
        validSpawnPositions: [GridPoint]?,
        geometryCompleteness: OutdoorWalkInputCompleteness,
        spawnCompleteness: OutdoorWalkInputCompleteness
    ) -> Result<OutdoorWalkMap, OutdoorWalkPlacementError> {
        guard case .complete = geometryCompleteness else { return .failure(.geometryIncomplete) }
        guard case .complete = spawnCompleteness else {
            return .failure(.spawnSetIncomplete)
        }
        return validatingObservedSpawnPositions(validSpawnPositions)
    }

    /// Validates positions from the current Walk projection without claiming
    /// that the projection covers every rendered object or possible start.
    func validatingObservedSpawnPositions(_ positions: [GridPoint]?)
        -> Result<OutdoorWalkMap, OutdoorWalkPlacementError> {
        guard let positions, !positions.isEmpty else { return .failure(.spawnSetIncomplete) }
        guard Set(positions).count == positions.count else { return .failure(.duplicateSpawnPosition) }
        guard positions.allSatisfy(pointIsClear) else { return .failure(.invalidSpawnPosition) }
        var result = self
        result.validSpawnPositions = positions.sorted {
            $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y
        }
        return .success(result)
    }

    /// Enumerates the connected integer-grid component of a clear seed.
    /// Hitting the work limit fails rather than returning an incomplete set.
    public func gridComponent(from seed: GridPoint, maximumVisitedCells: Int)
        -> Result<[GridPoint], OutdoorWalkPlacementError> {
        guard maximumVisitedCells > 0 else { return .failure(.invalidSearchLimit) }
        guard pointIsClear(seed) else { return .failure(.invalidSpawnPosition) }
        let component = explore(from: seed, targets: nil, maximumVisitedCells: maximumVisitedCells)
        guard component.exhausted else { return .failure(.searchAreaTooLarge) }
        return .success(component.found.sorted {
            $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y
        })
    }

    /// Enumerates integer grid positions in y/x order, not caller-submitted
    /// candidates. Each has a clear square of at least `clearance` radius and
    /// a proven route from every supplied start. This is a conservative subset,
    /// not proof of visibility, object distinctness, or collection behavior.
    /// A route search that hits its limit yields no proof for that candidate.
    public func safePlacementCandidates(
        clearance: Double, maximumCandidateCells: Int, maximumVisitedCellsPerRoute: Int
    ) -> Result<[GridPoint], OutdoorWalkPlacementError> {
        guard let starts = validSpawnPositions, !starts.isEmpty else {
            return .failure(.spawnSetIncomplete)
        }
        guard clearance.isFinite, clearance > 0 else { return .failure(.invalidClearance) }
        guard maximumCandidateCells > 0, maximumVisitedCellsPerRoute > 0 else {
            return .failure(.invalidSearchLimit)
        }
        guard let minX = Int(exactly: bounds.minX.rounded(.up)),
              let maxX = Int(exactly: bounds.maxX.rounded(.down)),
              let minY = Int(exactly: bounds.minY.rounded(.up)),
              let maxY = Int(exactly: bounds.maxY.rounded(.down)) else {
            return .failure(.searchAreaTooLarge)
        }
        guard minX <= maxX, minY <= maxY else { return .success([]) }
        let (widthMinusOne, widthOverflow) = maxX.subtractingReportingOverflow(minX)
        let (heightMinusOne, heightOverflow) = maxY.subtractingReportingOverflow(minY)
        let (width, widthAddOverflow) = widthMinusOne.addingReportingOverflow(1)
        let (height, heightAddOverflow) = heightMinusOne.addingReportingOverflow(1)
        let (count, countOverflow) = width.multipliedReportingOverflow(by: height)
        guard !widthOverflow, !heightOverflow, !widthAddOverflow, !heightAddOverflow,
              !countOverflow, count <= maximumCandidateCells else {
            return .failure(.searchAreaTooLarge)
        }
        var candidates: [GridPoint] = []
        for y in minY...maxY {
            for x in minX...maxX {
                let point = GridPoint(x: x, y: y)
                if hasPlacementClearance(point, radius: max(clearance, visitorRadius)) {
                    candidates.append(point)
                }
            }
        }
        var reachable = Set(candidates)
        // A fully explored component within the route limit proves every
        // pair of its cells reachable within that same limit.
        let component = explore(from: starts[0], targets: nil,
                                maximumVisitedCells: maximumVisitedCellsPerRoute)
        if component.exhausted {
            guard starts.allSatisfy(component.found.contains) else { return .success([]) }
            return .success(candidates.filter { component.found.contains($0) })
        }
        for start in starts where !reachable.isEmpty {
            let found = explore(from: start, targets: reachable,
                                maximumVisitedCells: maximumVisitedCellsPerRoute).found
            reachable.formIntersection(found)
        }
        return .success(candidates.filter { reachable.contains($0) })
    }

    /// Retains the visitation limit and traversal order of `route`.
    private func explore(from start: GridPoint, targets: Set<GridPoint>?,
                         maximumVisitedCells: Int) -> (found: Set<GridPoint>, exhausted: Bool) {
        guard pointIsClear(start) else { return ([], true) }
        var queue = [start]
        var next = 0
        var visited: Set<GridPoint> = [start]
        var found: Set<GridPoint> = []
        let directions = [(0, -1), (-1, 0), (1, 0), (0, 1)]
        while next < queue.count {
            let current = queue[next]
            next += 1
            if targets?.contains(current) ?? true {
                found.insert(current)
                if let targets, found.count == targets.count { return (found, false) }
            }
            for (dx, dy) in directions {
                let (x, xOverflow) = current.x.addingReportingOverflow(dx)
                let (y, yOverflow) = current.y.addingReportingOverflow(dy)
                guard !xOverflow, !yOverflow else { continue }
                let candidate = GridPoint(x: x, y: y)
                guard !visited.contains(candidate), pointIsClear(candidate),
                      allowsSegment(fromX: Double(current.x), fromY: Double(current.y),
                                    toX: Double(x), toY: Double(y)) else { continue }
                guard visited.count < maximumVisitedCells else { return (found, false) }
                visited.insert(candidate)
                queue.append(candidate)
            }
        }
        return (found, true)
    }

    func canReachAll(_ targets: [GridPoint], from start: GridPoint,
                     maximumVisitedCells: Int) -> Bool {
        let uniqueTargets = Set(targets)
        guard !uniqueTargets.isEmpty, maximumVisitedCells > 0 else { return false }
        return explore(from: start, targets: uniqueTargets,
                       maximumVisitedCells: maximumVisitedCells).found.count == uniqueTargets.count
    }

    private func hasPlacementClearance(_ point: GridPoint, radius: Double) -> Bool {
        let x = Double(point.x), y = Double(point.y)
        guard Int(exactly: x) == point.x, Int(exactly: y) == point.y else { return false }
        // Round outward so floating-point arithmetic cannot shrink clearance.
        let minX = (x - radius).nextDown, maxX = (x + radius).nextUp
        let minY = (y - radius).nextDown, maxY = (y + radius).nextUp
        guard minX.isFinite, maxX.isFinite, minY.isFinite, maxY.isFinite,
              minX < x, maxX > x, minY < y, maxY > y,
              minX >= bounds.minX, maxX <= bounds.maxX,
              minY >= bounds.minY, maxY <= bounds.maxY else { return false }
        func overlaps(_ obstacle: OutdoorWalkRectangle) -> Bool {
            minX <= obstacle.maxX && maxX >= obstacle.minX &&
            minY <= obstacle.maxY && maxY >= obstacle.minY
        }
        return !obstacles.contains(where: overlaps) && !placementObstacles.contains(where: overlaps)
    }

    /// True only when the entire segment is within bounds and clear of every
    /// supplied expanded rectangle. Touching an obstacle is blocked.
    public func allowsSegment(fromX: Double, fromY: Double, toX: Double, toY: Double) -> Bool {
        guard fromX.isFinite, fromY.isFinite, toX.isFinite, toY.isFinite,
              contains(x: fromX, y: fromY), contains(x: toX, y: toY),
              (toX - fromX).isFinite, (toY - fromY).isFinite else { return false }
        return !obstacles.contains { obstacle in
            intersects(fromX: fromX, fromY: fromY, toX: toX, toY: toY, obstacle: obstacle)
        }
    }

    /// Finds a deterministic conservative route between integer grid points.
    /// The caller sets a maximum number of visited cells to bound the work.
    /// Failure, including exhausting that limit, never proves unreachability.
    public func route(from start: GridPoint, to end: GridPoint,
                      maximumVisitedCells: Int) -> [GridPoint]? {
        guard maximumVisitedCells > 0, pointIsClear(start), pointIsClear(end) else { return nil }
        var queue = [start]
        var next = 0
        var visited: Set<GridPoint> = [start]
        var previous: [GridPoint: GridPoint] = [:]
        let directions = [(0, -1), (-1, 0), (1, 0), (0, 1)]
        while next < queue.count {
            let current = queue[next]
            next += 1
            if current == end {
                var result = [current]
                while let last = result.last, last != start {
                    guard let prior = previous[last] else { return nil }
                    result.append(prior)
                }
                return result.reversed()
            }
            for (dx, dy) in directions {
                let (x, xOverflow) = current.x.addingReportingOverflow(dx)
                let (y, yOverflow) = current.y.addingReportingOverflow(dy)
                guard !xOverflow, !yOverflow else { continue }
                let candidate = GridPoint(x: x, y: y)
                guard !visited.contains(candidate), pointIsClear(candidate),
                      allowsSegment(fromX: Double(current.x), fromY: Double(current.y),
                                    toX: Double(x), toY: Double(y)) else { continue }
                guard visited.count < maximumVisitedCells else { return nil }
                visited.insert(candidate)
                previous[candidate] = current
                queue.append(candidate)
            }
        }
        return nil
    }

    private func pointIsClear(_ point: GridPoint) -> Bool {
        let x = Double(point.x), y = Double(point.y)
        // Avoid silently collapsing distinct large integer grid positions.
        guard Int(exactly: x) == point.x, Int(exactly: y) == point.y else { return false }
        return allowsSegment(fromX: x, fromY: y, toX: x, toY: y)
    }

    private func contains(x: Double, y: Double) -> Bool {
        x >= bounds.minX && x <= bounds.maxX && y >= bounds.minY && y <= bounds.maxY
    }

    private func intersects(fromX: Double, fromY: Double, toX: Double, toY: Double,
                            obstacle: OutdoorWalkRectangle) -> Bool {
        let minX = (obstacle.minX - visitorRadius).nextDown
        let maxX = (obstacle.maxX + visitorRadius).nextUp
        let minY = (obstacle.minY - visitorRadius).nextDown
        let maxY = (obstacle.maxY + visitorRadius).nextUp
        guard minX.isFinite, maxX.isFinite, minY.isFinite, maxY.isFinite else { return true }
        var lower = 0.0
        var upper = 1.0
        func clip(_ origin: Double, _ delta: Double, _ minValue: Double, _ maxValue: Double) -> Bool {
            if delta == 0 { return origin >= minValue && origin <= maxValue }
            let a = (minValue - origin) / delta
            let b = (maxValue - origin) / delta
            // Non-finite intermediate arithmetic must fail closed.
            guard a.isFinite, b.isFinite else { return true }
            lower = max(lower, min(a, b))
            upper = min(upper, max(a, b))
            return lower <= upper
        }
        return clip(fromX, toX - fromX, minX, maxX) &&
            clip(fromY, toY - fromY, minY, maxY)
    }
}
