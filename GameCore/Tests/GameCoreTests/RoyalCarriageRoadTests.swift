import Testing
@testable import GameCore

@Suite struct RoyalCarriageRoadTests {
    private func point(_ x: Int, _ y: Int) -> GridPoint {
        GridPoint(x: x, y: y)
    }

    @Test func findsShortestConnectedRoadPathWithoutCuttingCorners() throws {
        let start = point(0, 0), end = point(2, 0)
        let roads: Set<GridPoint> = [
            start, point(0, 1), point(1, 1), point(2, 1), end,
            point(0, -1), point(1, -1), point(2, -1)
        ]
        let path = try #require(GridRoute.roadCells(from: start, to: end, roads: roads))
        #expect(path == [start, point(0, -1), point(1, -1), point(2, -1), end])
        #expect(path.allSatisfy { roads.contains($0) })
        for (a, b) in zip(path, path.dropFirst()) {
            #expect(abs(a.x - b.x) + abs(a.y - b.y) == 1)
        }
        #expect(GridRoute.roadCells(from: start, to: end, roads: Set(roads.reversed())) == path)
    }

    @Test func rejectsMissingOrDisconnectedRoadEndpoints() {
        let a = point(0, 0), b = point(1, 1)
        #expect(GridRoute.roadCells(from: a, to: b, roads: [a, b]) == nil)
        #expect(GridRoute.roadCells(from: a, to: a, roads: []) == nil)
        #expect(GridRoute.roadCells(from: a, to: a, roads: [a]) == [a])
        #expect(GridRoute.roadCells(from: a, to: b, roads: [a]) == nil)
    }

    @Test func handlesGridEdgesWithoutIntegerOverflow() {
        let start = point(Int.max, Int.min)
        let end = point(Int.max - 1, Int.min)
        #expect(GridRoute.roadCells(from: start, to: end, roads: [start, end]) == [start, end])
    }

    @Test func connectsStarterRoads() throws {
        let roads = Set(World(seed: 42).roads)
        for end in roads {
            let start = try #require(roads.first)
            let path = try #require(GridRoute.roadCells(from: start, to: end, roads: roads))
            #expect(path.first == start)
            #expect(path.last == end)
        }
    }
}
