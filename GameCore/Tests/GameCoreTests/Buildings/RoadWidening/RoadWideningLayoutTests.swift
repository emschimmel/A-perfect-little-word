import Testing
@testable import GameCore

@Suite struct RoadWideningLayoutTests {
    @Test func straightSegmentGetsOnlyOneParallelLane() throws {
        let world = World(seed: 42)
        let original: Set<GridPoint> = [GridPoint(x: 100, y: 100), GridPoint(x: 101, y: 100)]
        let widened = try #require(RoadWideningLayout.widened(
            roads: original, water: StarterLayout.waterCells, castle: world.main.position))
        let firstLane = Set([GridPoint(x: 100, y: 99), GridPoint(x: 101, y: 99)])
        let secondLane = Set([GridPoint(x: 100, y: 101), GridPoint(x: 101, y: 101)])
        #expect(firstLane.isSubset(of: widened) != secondLane.isSubset(of: widened))
        #expect(widened.subtracting(original).count == 2)
        #expect(!RoadWideningLayout.addsPavedBlock(
            roads: original, added: widened.subtracting(original)))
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
