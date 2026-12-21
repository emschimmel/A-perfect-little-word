import Foundation

/// Deterministic two-cell road footprint. Saved roads remain part of the
/// footprint; each of their horizontal/vertical segments gets a parallel lane.
enum RoadWideningLayout {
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
                func lane(_ side: (Int, Int), _ distance: Int) -> [GridPoint]? {
                    let (sx, sy) = side
                    guard let a = offset(p, sx * distance, sy * distance),
                          let b = offset(q, sx * distance, sy * distance),
                          !protected.contains(a), !protected.contains(b) else { return nil }
                    return [a, b]
                }
                if let left = lane(sides[0], 1), let right = lane(sides[1], 1) {
                    result.formUnion(left)
                    result.formUnion(right)
                } else if let inner = lane(sides[0], 1), let outer = lane(sides[0], 2) {
                    result.formUnion(inner)
                    result.formUnion(outer)
                } else if let inner = lane(sides[1], 1), let outer = lane(sides[1], 2) {
                    result.formUnion(inner)
                    result.formUnion(outer)
                } else {
                    return nil
                }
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
