import Foundation

/// Deterministic two-cell road footprint. Saved roads remain part of the
/// footprint; each segment gets one parallel lane.
enum RoadWideningLayout {
    /// Find a conservative widening for a bent existing station approach.
    /// A failed search leaves the saved layout unchanged.
    static func stationApproach(station: GridPoint, square: Set<GridPoint>,
                                roads: Set<GridPoint>, occupied: Set<GridPoint>) -> Set<GridPoint>? {
        guard let southEdge = square.map(\.y).max(), station.y > southEdge else { return nil }
        let directions = [(0, -1), (-1, 0), (1, 0), (0, 1)]
        func offset(_ point: GridPoint, _ dx: Int, _ dy: Int) -> GridPoint? {
            let (x, ox) = point.x.addingReportingOverflow(dx)
            let (y, oy) = point.y.addingReportingOverflow(dy)
            return ox || oy ? nil : GridPoint(x: x, y: y)
        }
        func usable(_ point: GridPoint) -> Bool {
            roads.contains(point) && !square.contains(point) &&
                point.y > southEdge && point.y <= station.y
        }
        let starts = directions.compactMap { offset(station, $0.0, $0.1) }.filter(usable)
        var queue = starts
        var visited = Set(starts)
        var parent: [GridPoint: GridPoint] = [:]
        var cursor = 0
        var end: GridPoint?
        while cursor < queue.count {
            let point = queue[cursor]
            cursor += 1
            if directions.contains(where: {
                offset(point, $0.0, $0.1).map(square.contains) ?? false
            }) {
                end = point
                break
            }
            for (dx, dy) in directions {
                guard let next = offset(point, dx, dy), usable(next),
                      visited.insert(next).inserted else { continue }
                parent[next] = point
                queue.append(next)
            }
        }
        guard var point = end else { return nil }
        var path = [point]
        while let previous = parent[point] {
            point = previous
            path.append(point)
        }
        guard path.count > 1 else { return nil }
        path.reverse()
        var widened = roads
        for (start, end) in zip(path, path.dropFirst()) {
            let dx = end.x - start.x, dy = end.y - start.y
            let sides = [(-dy, dx), (dy, -dx)]
            let candidates = sides.enumerated().compactMap { index, side -> (Int, Set<GridPoint>)? in
                guard let a = offset(start, side.0, side.1),
                      let b = offset(end, side.0, side.1) else { return nil }
                return (index, Set([a, b]).subtracting(widened))
            }.sorted {
                $0.1.count == $1.1.count ? $0.0 < $1.0 : $0.1.count < $1.1.count
            }
            var placed = false
            for (_, added) in candidates {
                guard added.isDisjoint(with: occupied),
                      !addsPavedBlock(roads: widened, added: added) else { continue }
                widened.formUnion(added)
                placed = true
                break
            }
            guard placed else { return nil }
        }
        let added = widened.subtracting(roads)
        return added.isEmpty ? nil : added
    }

    static func addsPavedBlock(roads: Set<GridPoint>, added: Set<GridPoint>) -> Bool {
        let all = roads.union(added)
        for point in added.subtracting(roads) {
            for dx in -2...0 {
                for dy in -2...0 {
                    let (originX, ox) = point.x.addingReportingOverflow(dx)
                    let (originY, oy) = point.y.addingReportingOverflow(dy)
                    guard !ox, !oy else { continue }
                    var full = true
                    for x in 0...2 {
                        for y in 0...2 {
                            let (px, pxOverflow) = originX.addingReportingOverflow(x)
                            let (py, pyOverflow) = originY.addingReportingOverflow(y)
                            if pxOverflow || pyOverflow || !all.contains(GridPoint(x: px, y: py)) {
                                full = false
                            }
                        }
                    }
                    if full { return true }
                }
            }
        }
        return false
    }

    static func widened(roads: Set<GridPoint>, water: Set<GridPoint>,
                        castle: GridPoint) -> Set<GridPoint>? {
        let protected = water.union([castle])
        guard roads.isDisjoint(with: protected) else { return nil }
        var result = roads
        let ordered = StarterLayout.sorted(roads)
        func offset(_ p: GridPoint, _ dx: Int, _ dy: Int) -> GridPoint? {
            let (x, ox) = p.x.addingReportingOverflow(dx)
            let (y, oy) = p.y.addingReportingOverflow(dy)
            return ox || oy ? nil : GridPoint(x: x, y: y)
        }
        for p in ordered {
            for (dx, dy) in [(1, 0), (0, 1)] {
                guard let q = offset(p, dx, dy), roads.contains(q) else { continue }
                let sides = dx == 1 ? [(0, -1), (0, 1)] : [(1, 0), (-1, 0)]
                var placed = false
                for side in sides {
                    let (sx, sy) = side
                    guard let a = offset(p, sx, sy),
                          let b = offset(q, sx, sy) else { continue }
                    let lane: Set<GridPoint> = [a, b]
                    guard lane.isDisjoint(with: protected),
                          !addsPavedBlock(roads: result, added: lane) else { continue }
                    result.formUnion(lane)
                    placed = true
                    break
                }
                guard placed else { return nil }
            }
        }
        return result
    }

    static func frontage(roads: Set<GridPoint>, occupied: Set<GridPoint>,
                         nearest origin: GridPoint) -> GridPoint? {
        var candidates: Set<GridPoint> = []
        for road in roads {
            for (dx, dy) in [(0, -1), (-1, 0), (1, 0), (0, 1)] {
                let (x, ox) = road.x.addingReportingOverflow(dx)
                let (y, oy) = road.y.addingReportingOverflow(dy)
                guard !ox, !oy else { continue }
                let point = GridPoint(x: x, y: y)
                if !roads.contains(point) && !occupied.contains(point) { candidates.insert(point) }
            }
        }
        return candidates.min {
            let a = hypot(Double($0.x) - Double(origin.x), Double($0.y) - Double(origin.y))
            let b = hypot(Double($1.x) - Double(origin.x), Double($1.y) - Double(origin.y))
            if a != b { return a < b }
            return $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y
        }
    }
}
