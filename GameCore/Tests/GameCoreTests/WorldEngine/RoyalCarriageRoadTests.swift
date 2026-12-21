import Foundation
import Testing
@testable import GameCore

@Suite struct RoyalCarriageRoadTests {
    private func point(_ x: Int, _ y: Int) -> GridPoint {
        GridPoint(x: x, y: y)
    }

    @Test func findsShortestConnectedRoadPathWithEightDirectionTravel() throws {
        let start = point(0, 0), end = point(2, 0)
        let roads: Set<GridPoint> = [
            start, point(1, -1), point(1, 1), end,
            point(0, -1), point(0, 1), point(2, -1), point(2, 1)
        ]
        let path = try #require(GridRoute.roadCells(from: start, to: end, roads: roads))
        #expect(path == [start, point(0, -1), point(1, -1), point(2, -1), end])
        #expect(path.allSatisfy { roads.contains($0) })
        #expect(abs(GridRoute.roadDistance(of: path) - 4) < 0.0001)
        #expect(GridRoute.roadCells(from: start, to: end, roads: Set(roads.reversed())) == path)
    }

    @Test func rejectsMissingOrDisconnectedRoadEndpoints() {
        let a = point(0, 0), b = point(1, 1)
        #expect(GridRoute.roadCells(from: a, to: b, roads: [a, b]) == nil)
        #expect(GridRoute.roadCells(from: a, to: b, roads: [a, b],
                                   blocked: [point(1, 0)]) == nil)
        #expect(GridRoute.roadCells(from: a, to: a, roads: []) == nil)
        #expect(GridRoute.roadCells(from: a, to: a, roads: [a]) == [a])
        #expect(GridRoute.roadCells(from: a, to: b, roads: [a]) == nil)
    }

    @Test func handlesGridEdgesWithoutIntegerOverflow() {
        let start = point(Int.max, Int.min)
        let end = point(Int.max - 1, Int.min)
        #expect(GridRoute.roadCells(from: start, to: end, roads: [start, end]) == [start, end])
    }

    @Test func avoidsBlockedRoadCellsAndRejectsBlockedEndpoints() {
        let start = point(0, 0), end = point(2, 0), middle = point(1, 0)
        let detour = [point(0, 1), point(1, 1), point(2, 1)]
        let roads = Set([start, middle, end] + detour)
        #expect(GridRoute.roadCells(from: start, to: end, roads: roads, blocked: [middle]) ==
                [start] + detour + [end])
        #expect(GridRoute.roadCells(from: start, to: end, roads: roads, blocked: [start]) == nil)
        #expect(GridRoute.roadCells(from: start, to: end, roads: roads, blocked: [end]) == nil)
        #expect(GridRoute.roadCells(from: start, to: end, roads: roads,
                                   blocked: [middle, detour[1]]) == nil)
    }

    @Test func carriagePlanRetainsFormerDurationAcrossLongerRoadAndEncoding() throws {
        let start = point(0, 0), end = point(2, 0)
        let roads: Set<GridPoint> = [start, point(0, 1), point(1, 1), point(2, 1), end]
        let plan = try #require(GridRoute.CarriageRoadPlan.make(
            from: start, to: end, roads: roads, blocked: [], formerTravelMinutes: 2.5
        ))
        #expect(plan.points == [start, point(0, 1), point(1, 1), point(2, 1), end])
        #expect(plan.totalMinutes == 2.5)
        let restored = try JSONDecoder().decode(GridRoute.CarriageRoadPlan.self, from: JSONEncoder().encode(plan))
        #expect(restored == plan)
    }

    @Test func carriagePlanDoesNotGuessAccessOrUnrepresentableTiming() {
        let a = point(0, 0), b = point(1, 0)
        let roads: Set<GridPoint> = [a, b]
        for duration in [-1.0, Double.infinity, Double.nan, 0] {
            #expect(GridRoute.CarriageRoadPlan.make(
                from: a, to: b, roads: roads, blocked: [], formerTravelMinutes: duration
            ) == nil)
        }
        #expect(GridRoute.CarriageRoadPlan.make(
            from: a, to: a, roads: roads, blocked: [], formerTravelMinutes: 1
        ) == nil)
        #expect(GridRoute.CarriageRoadPlan.make(
            from: a, to: a, roads: roads, blocked: [], formerTravelMinutes: 0
        )?.points == [a])
        #expect(GridRoute.CarriageRoadPlan.make(
            from: a, to: b, roads: roads, blocked: [b], formerTravelMinutes: 1
        ) == nil)
        #expect(GridRoute.CarriageRoadPlan.make(
            from: a, to: b, roads: [a], blocked: [], formerTravelMinutes: 1
        ) == nil)
    }

    @Test func decodingRejectsInvalidCarriagePlans() {
        let malformed = [
            #"{"points":[],"totalMinutes":0}"#,
            #"{"points":[{"x":0,"y":0},{"x":2,"y":1}],"totalMinutes":1}"#,
            #"{"points":[{"x":0,"y":0},{"x":1,"y":0}],"totalMinutes":-1}"#,
            #"{"points":[{"x":0,"y":0}],"totalMinutes":1}"#
        ]
        for json in malformed {
            #expect(throws: (any Error).self) {
                try JSONDecoder().decode(GridRoute.CarriageRoadPlan.self, from: Data(json.utf8))
            }
        }
        let diagonal = try? JSONDecoder().decode(
            GridRoute.CarriageRoadPlan.self,
            from: Data(#"{"points":[{"x":0,"y":0},{"x":1,"y":1}],"totalMinutes":1}"#.utf8)
        )
        #expect(diagonal?.points == [point(0, 0), point(1, 1)])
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
