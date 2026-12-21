import Foundation

/// D-406 village core in D-392 grid coordinates; y increases downwards.
enum StarterLayout {
    private static let houseWidth = 140.0 * 0.78

    static func grid(x: Double, y: Double) -> GridPoint {
        GridPoint(x: Int((x / houseWidth).rounded()), y: Int((y / houseWidth).rounded()))
    }

    static let main = GridPoint(x: 4, y: 0)
    static let houses = [GridPoint(x: 2, y: 2), GridPoint(x: 7, y: 2)]
    static let school = GridPoint(x: 3, y: 4)
    static let woodOffice = GridPoint(x: 6, y: 4)
    static let ironOffice = GridPoint(x: 3, y: 6)
    static let stoneOffice = GridPoint(x: 5, y: 6)
    static let huntingOffice = GridPoint(x: 9, y: 2)
    static let coop = GridPoint(x: 5, y: 5)

    static let squareCells: Set<GridPoint> = [
        GridPoint(x: 4, y: 3), GridPoint(x: 5, y: 3),
        GridPoint(x: 4, y: 4), GridPoint(x: 5, y: 4)
    ]
    // Square is road surface too. Castle approach and west/east/south spokes.
    static let roadCells: Set<GridPoint> = squareCells
        .union((1...2).map { GridPoint(x: 4, y: $0) })
        .union((0...3).map { GridPoint(x: $0, y: 3) })
        .union((6...9).map { GridPoint(x: $0, y: 3) })
        .union((5...8).map { GridPoint(x: 4, y: $0) })

    static func extendedRoads(avoiding occupied: Set<GridPoint>) -> Set<GridPoint> {
        let candidates = Set((-3 ... -1).map { GridPoint(x: $0, y: 3) })
            .union((10...12).map { GridPoint(x: $0, y: 3) })
            .union((9...11).map { GridPoint(x: 4, y: $0) })
            .union((4...6).map { GridPoint(x: -2, y: $0) })
            .union((1...5).map { GridPoint(x: 11, y: $0) })
            // D-551: additional side streets for new villages. Build only
            // connected vacant cells; never remove a building or gatherable.
            .union((0...3).map { GridPoint(x: $0, y: 1) })
            .union((5...9).map { GridPoint(x: $0, y: 1) })
            .union((4...7).map { GridPoint(x: 8, y: $0) })
            .union((5...8).map { GridPoint(x: 7, y: $0) })
        let available = candidates.subtracting(occupied).subtracting(waterCells)
        var roads = roadCells
        var remaining = available
        while !remaining.isEmpty {
            let connected = remaining.filter { point in
                roads.contains(GridPoint(x: point.x - 1, y: point.y)) ||
                    roads.contains(GridPoint(x: point.x + 1, y: point.y)) ||
                    roads.contains(GridPoint(x: point.x, y: point.y - 1)) ||
                    roads.contains(GridPoint(x: point.x, y: point.y + 1))
            }
            if connected.isEmpty { break }
            roads.formUnion(connected)
            remaining.subtract(connected)
        }
        return roads
    }

    static func sorted(_ cells: Set<GridPoint>) -> [GridPoint] {
        cells.sorted { $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y }
    }

    /// Free orthogonal road-frontage cells (D-406).
    static func buildingPositions(roads: Set<GridPoint>, occupied: Set<GridPoint>) -> [GridPoint] {
        let directions = [(0, -1), (-1, 0), (1, 0), (0, 1)]
        var candidates = Set<GridPoint>()
        for road in roads {
            for (dx, dy) in directions {
                let (x, ox) = road.x.addingReportingOverflow(dx)
                let (y, oy) = road.y.addingReportingOverflow(dy)
                guard !ox, !oy else { continue }
                let point = GridPoint(x: x, y: y)
                if !roads.contains(point) && !occupied.contains(point) { candidates.insert(point) }
            }
        }
        return sorted(candidates)
    }

    /// Deterministic free orthogonal road-frontage cell (D-381/D-406).
    static func buildingPosition(seed: UInt64, roads: Set<GridPoint>, occupied: Set<GridPoint>) -> GridPoint? {
        let ordered = buildingPositions(roads: roads, occupied: occupied)
        guard !ordered.isEmpty else { return nil }
        return ordered[Int(seed % UInt64(ordered.count))]
    }

    static let pondCentre = (165.0, 400.0)
    static let pondRadius = (100.0, 60.0)

    static let waterCells: Set<GridPoint> = {
        var result: Set<GridPoint> = []
        for x in 0...3 {
            for y in 2...5 {
                let dx = (Double(x) * houseWidth - pondCentre.0) / pondRadius.0
                let dy = (Double(y) * houseWidth - pondCentre.1) / pondRadius.1
                if dx * dx + dy * dy <= 1 { result.insert(GridPoint(x: x, y: y)) }
            }
        }
        return result
    }()

    /// Reproduces the mockup's golden-angle node distribution, using saved RNG
    /// instead of Math.random. The source places all five kinds outside the map.
    static func resourcePosition(ordinal: Int, rng: inout SplitMix64) -> GridPoint {
        let id = Double(ordinal)
        let angle = id * 2.399963229728653
        let dx = cos(angle), dy = sin(angle)
        let boundary = min(530 / max(abs(dx), 1e-10), 310 / max(abs(dy), 1e-10))
        let distance = boundary + 20 + 30 * sqrt(id) + rng.nextUnit() * 20
        return grid(x: 500 + dx * distance, y: 280 + dy * distance)
    }
}
