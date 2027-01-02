import Foundation

/// The D-392 shortest 8-direction route, including travel time (D-370).
enum GridRoute {
    struct Route {
        let points: [GridPoint]
        let distance: Double
        let minutes: Double
    }

    private struct Entry {
        let point: GridPoint
        let distance: Double
    }

    private struct Queue {
        private var entries: [Entry] = []
        var isEmpty: Bool { entries.isEmpty }

        private func precedes(_ a: Entry, _ b: Entry) -> Bool {
            if a.distance != b.distance { return a.distance < b.distance }
            if a.point.y != b.point.y { return a.point.y < b.point.y }
            return a.point.x < b.point.x
        }

        mutating func insert(_ entry: Entry) {
            entries.append(entry)
            var i = entries.count - 1
            while i > 0 {
                let parent = (i - 1) / 2
                guard precedes(entries[i], entries[parent]) else { break }
                entries.swapAt(i, parent)
                i = parent
            }
        }

        mutating func removeFirst() -> Entry {
            if entries.count == 1 { return entries.removeLast() }
            let first = entries[0]
            entries[0] = entries.removeLast()
            var i = 0
            while true {
                let left = i * 2 + 1
                guard left < entries.count else { break }
                let right = left + 1
                let child = right < entries.count && precedes(entries[right], entries[left]) ? right : left
                guard precedes(entries[child], entries[i]) else { break }
                entries.swapAt(child, i)
                i = child
            }
            return first
        }
    }

    /// Connects explicit road cells using the D-392 eight-direction grid.
    static func roadCells(from start: GridPoint, to end: GridPoint,
                          roads: Set<GridPoint>, blocked: Set<GridPoint> = []) -> [GridPoint]? {
        guard roads.contains(start), roads.contains(end),
              !blocked.contains(start), !blocked.contains(end) else { return nil }
        var distances: [GridPoint: Double] = [start: 0]
        var previous: [GridPoint: GridPoint] = [:]
        let directions = [(-1, -1), (0, -1), (1, -1), (-1, 0),
                          (1, 0), (-1, 1), (0, 1), (1, 1)]
        var pending = Queue()
        pending.insert(Entry(point: start, distance: 0))
        while !pending.isEmpty {
            let entry = pending.removeFirst()
            let current = entry.point
            guard entry.distance == distances[current] else { continue }
            if current == end { break }
            for (dx, dy) in directions {
                let (x, xOverflow) = current.x.addingReportingOverflow(dx)
                let (y, yOverflow) = current.y.addingReportingOverflow(dy)
                guard !xOverflow, !yOverflow else { continue }
                let next = GridPoint(x: x, y: y)
                guard roads.contains(next), !blocked.contains(next) else { continue }
                let diagonal = dx != 0 && dy != 0
                if diagonal {
                    let (horizontalX, horizontalOverflow) = current.x.addingReportingOverflow(dx)
                    let (verticalY, verticalOverflow) = current.y.addingReportingOverflow(dy)
                    let horizontal = GridPoint(x: horizontalX, y: current.y)
                    let vertical = GridPoint(x: current.x, y: verticalY)
                    guard !horizontalOverflow, !verticalOverflow,
                          roads.contains(horizontal), roads.contains(vertical),
                          !blocked.contains(horizontal), !blocked.contains(vertical) else { continue }
                }
                let candidate = entry.distance + (diagonal ? sqrt(2.0) : 1.0)
                guard candidate < (distances[next] ?? .infinity) else { continue }
                distances[next] = candidate
                previous[next] = current
                pending.insert(Entry(point: next, distance: candidate))
            }
        }
        guard distances[end] != nil else { return nil }
        var path = [end]
        while let last = path.last, last != start {
            guard let prior = previous[last] else { return nil }
            path.append(prior)
        }
        return path.reversed()
    }

    static func roadPaths(from start: GridPoint, to targets: Set<GridPoint>,
                          roads: Set<GridPoint>, blocked: Set<GridPoint>) -> [GridPoint: [GridPoint]] {
        guard roads.contains(start), !blocked.contains(start) else { return [:] }
        var distances: [GridPoint: Double] = [start: 0]
        var previous: [GridPoint: GridPoint] = [:]
        var remaining = targets
        let directions = [(-1, -1), (0, -1), (1, -1), (-1, 0),
                          (1, 0), (-1, 1), (0, 1), (1, 1)]
        var pending = Queue()
        pending.insert(Entry(point: start, distance: 0))
        while !pending.isEmpty && !remaining.isEmpty {
            let entry = pending.removeFirst()
            let current = entry.point
            guard entry.distance == distances[current] else { continue }
            remaining.remove(current)
            for (dx, dy) in directions {
                let (x, xOverflow) = current.x.addingReportingOverflow(dx)
                let (y, yOverflow) = current.y.addingReportingOverflow(dy)
                guard !xOverflow, !yOverflow else { continue }
                let next = GridPoint(x: x, y: y)
                guard roads.contains(next), !blocked.contains(next) else { continue }
                if dx != 0 && dy != 0 {
                    let horizontal = GridPoint(x: x, y: current.y)
                    let vertical = GridPoint(x: current.x, y: y)
                    guard roads.contains(horizontal), roads.contains(vertical),
                          !blocked.contains(horizontal), !blocked.contains(vertical) else { continue }
                }
                let candidate = entry.distance + (dx != 0 && dy != 0 ? sqrt(2.0) : 1.0)
                guard candidate < (distances[next] ?? .infinity) else { continue }
                distances[next] = candidate
                previous[next] = current
                pending.insert(Entry(point: next, distance: candidate))
            }
        }
        var paths: [GridPoint: [GridPoint]] = [:]
        for target in targets where !remaining.contains(target) {
            var path = [target]
            while let last = path.last, last != start {
                guard let prior = previous[last] else { break }
                path.append(prior)
            }
            if path.last == start { paths[target] = Array(path.reversed()) }
        }
        return paths
    }

    static func roadDistance(of points: [GridPoint]) -> Double {
        zip(points, points.dropFirst()).reduce(0) { distance, pair in
            let (a, b) = pair
            return distance + (a.x != b.x && a.y != b.y ? sqrt(2.0) : 1.0)
        }
    }

    /// A road-to-road plan only. The caller must supply independently resolved
    /// road access points and the former complete trip time (D-550).
    ///
    /// This value stores a validated, fixed road leg and its former total travel time.
    struct CarriageRoadPlan: Codable, Equatable, Sendable {
        let points: [GridPoint]
        let totalMinutes: Double

        private init?(points: [GridPoint], totalMinutes: Double) {
            guard !points.isEmpty, totalMinutes.isFinite, totalMinutes >= 0,
                  (points.count == 1) == (totalMinutes == 0) else { return nil }
            for (a, b) in zip(points, points.dropFirst()) {
                let adjacent = [(-1, -1), (0, -1), (1, -1), (-1, 0),
                                (1, 0), (-1, 1), (0, 1), (1, 1)].contains { dx, dy in
                    let (x, xOverflow) = a.x.addingReportingOverflow(dx)
                    let (y, yOverflow) = a.y.addingReportingOverflow(dy)
                    return !xOverflow && !yOverflow && x == b.x && y == b.y
                }
                guard adjacent else { return nil }
            }
            self.points = points
            self.totalMinutes = totalMinutes
        }

        private enum CodingKeys: String, CodingKey { case points, totalMinutes }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            let points = try container.decode([GridPoint].self, forKey: .points)
            let minutes = try container.decode(Double.self, forKey: .totalMinutes)
            guard let plan = Self(points: points, totalMinutes: minutes) else {
                throw DecodingError.dataCorruptedError(
                    forKey: .points, in: container, debugDescription: "Invalid carriage road plan."
                )
            }
            self = plan
        }

        static func make(from start: GridPoint, to end: GridPoint,
                         roads: Set<GridPoint>, blocked: Set<GridPoint>,
                         formerTravelMinutes: Double) -> Self? {
            guard let points = GridRoute.roadCells(from: start, to: end, roads: roads, blocked: blocked) else {
                return nil
            }
            // TODO(design): distinct building locations could share a road
            // access point while having a nonzero former travel time. Do not
            // invent a stationary journey or a different access point.
            return Self(points: points, totalMinutes: formerTravelMinutes)
        }
    }

    static func find(from start: GridPoint, to end: GridPoint,
                     blocked: Set<GridPoint>, roads: Set<GridPoint>,
                     avoidBlockedCorners: Bool = false,
                     cornerBlockers: Set<GridPoint> = [],
                     escapeBlocked: Set<GridPoint> = [],
                     cellFactor: ((GridPoint) -> Double)? = nil) -> Route? {
        if start == end { return Route(points: [start], distance: 0, minutes: 0) }
        // Since the grid is unbounded, a perimeter outside every obstacle is
        // sufficient to find any route around the finite set of blocked cells.
        let points = Array(blocked) + [start, end]
        guard let minX = points.map(\.x).min(), let maxX = points.map(\.x).max(),
              let minY = points.map(\.y).min(), let maxY = points.map(\.y).max(),
              minX > Int.min, minY > Int.min, maxX < Int.max, maxY < Int.max else { return nil }
        let rangeX = (minX - 1)...(maxX + 1)
        let rangeY = (minY - 1)...(maxY + 1)
        var distance: [GridPoint: Double] = [start: 0]
        var previous: [GridPoint: GridPoint] = [:]
        var pending = Queue()
        pending.insert(Entry(point: start, distance: 0))
        let directions = [(-1, -1), (0, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (0, 1), (1, 1)]
        while !pending.isEmpty {
            // Stable coordinate ordering makes equal-length paths reproducible.
            let current = pending.removeFirst()
            guard current.distance == distance[current.point] else { continue }
            if current.point == end { break }
            for (dx, dy) in directions {
                let (nx, xOverflow) = current.point.x.addingReportingOverflow(dx)
                let (ny, yOverflow) = current.point.y.addingReportingOverflow(dy)
                guard !xOverflow, !yOverflow, rangeX.contains(nx), rangeY.contains(ny) else { continue }
                let next = GridPoint(x: nx, y: ny)
                let escaping = escapeBlocked.contains(current.point)
                guard !blocked.contains(next) || (next == end && !escapeBlocked.contains(next)) ||
                        (escaping && escapeBlocked.contains(next)) else { continue }
                if dx != 0 && dy != 0 {
                    let horizontal = GridPoint(x: nx, y: current.point.y)
                    let vertical = GridPoint(x: current.point.x, y: ny)
                    if avoidBlockedCorners &&
                        (blocked.contains(horizontal) || blocked.contains(vertical)) { continue }
                    if !escaping &&
                        (cornerBlockers.contains(horizontal) || cornerBlockers.contains(vertical)) { continue }
                }
                let length = dx != 0 && dy != 0 ? sqrt(2.0) : 1.0
                let candidate = current.distance + length * (cellFactor?(next) ?? 1)
                if candidate < (distance[next] ?? .infinity) {
                    distance[next] = candidate
                    previous[next] = current.point
                    pending.insert(Entry(point: next, distance: candidate))
                }
            }
        }
        guard distance[end] != nil else { return nil }
        var reversed = [end]
        while let last = reversed.last, last != start {
            guard let prior = previous[last] else { return nil }
            reversed.append(prior)
        }
        let path = Array(reversed.reversed())
        var minutes = 0.0, total = 0.0
        for index in 1..<path.count {
            let a = path[index - 1], b = path[index]
            let diagonal = a.x != b.x && a.y != b.y
            let length = diagonal ? sqrt(2.0) : 1.0
            let multiplier = roads.contains(a) && roads.contains(b) ? Balance.roadTravelMultiplier : 1
            total += length
            minutes += length * Balance.walkingMinutesPerHouseWidth * multiplier
        }
        return Route(points: path, distance: total, minutes: minutes)
    }
}
