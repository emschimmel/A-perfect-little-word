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
                for (sx, sy) in sides {
                    guard let a = offset(p, sx, sy), let b = offset(q, sx, sy) else { return nil }
                    // The castle approach and the fixed water feature are
                    // protected; widen on the available side at those cells.
                    if !protected.contains(a) { result.insert(a) }
                    if !protected.contains(b) { result.insert(b) }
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
