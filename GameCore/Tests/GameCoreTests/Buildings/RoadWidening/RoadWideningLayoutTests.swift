import Testing
@testable import GameCore

@Suite struct RoadWideningLayoutTests {
    @Test func eachOldSegmentHasAFullWidthParallelLane() throws {
        let world = World(seed: 42)
        let original = StarterLayout.roadCells
        let widened = try #require(RoadWideningLayout.widened(
            roads: original, water: StarterLayout.waterCells, castle: world.main.position))
        #expect(original.isSubset(of: widened))
        #expect(widened.isDisjoint(with: StarterLayout.waterCells))
        #expect(!widened.contains(world.main.position))
        for p in original {
            for (dx, dy) in [(1, 0), (0, 1)] {
                let q = GridPoint(x: p.x + dx, y: p.y + dy)
                guard original.contains(q) else { continue }
                let sides = dx == 1 ? [(0, -1), (0, 1)] : [(-1, 0), (1, 0)]
                func lane(_ side: (Int, Int), _ distance: Int) -> Bool {
                    let (sx, sy) = side
                    return widened.contains(GridPoint(x: p.x + sx * distance, y: p.y + sy * distance)) &&
                        widened.contains(GridPoint(x: q.x + sx * distance, y: q.y + sy * distance))
                }
                #expect((lane(sides[0], 1) && lane(sides[1], 1)) ||
                        (lane(sides[0], 1) && lane(sides[0], 2)) ||
                        (lane(sides[1], 1) && lane(sides[1], 2)))
            }
        }
    }

    @Test func choosesFreeDeterministicFrontage() {
        let roads: Set<GridPoint> = [GridPoint(x: 0, y: 0), GridPoint(x: 1, y: 0)]
        let occupied: Set<GridPoint> = [GridPoint(x: 0, y: -1)]
        let first = RoadWideningLayout.frontage(roads: roads, occupied: occupied,
                                                nearest: GridPoint(x: 0, y: -1))
        let second = RoadWideningLayout.frontage(roads: Set(roads.reversed()), occupied: occupied,
                                                 nearest: GridPoint(x: 0, y: -1))
        #expect(first == second)
        #expect(first.map { !roads.contains($0) && !occupied.contains($0) } == true)
    }
}
