import Testing
@testable import GameCore

@Suite struct RoadRouteCacheTests {
    @Test func cachesRoutesButInvalidatesWhenRoadsOrBuildingsMove() throws {
        let engine = GameEngine(seed: 42)
        let a = GridPoint(x: 30, y: 30)
        let b = GridPoint(x: 31, y: 30)
        let c = GridPoint(x: 32, y: 30)
        let first = try #require(engine.route(a, c))
        #expect(first.points == [a, b, c])
        #expect(engine.cachedRoutes.count == 1)
        #expect(engine.route(a, c)?.points == first.points)
        #expect(engine.cachedRoutes.count == 1)

        engine.world.roads = StarterLayout.sorted(Set(engine.world.roads).union([a, b, c]))
        let onRoad = try #require(engine.route(a, c))
        #expect(onRoad.minutes < first.minutes)
        engine.world.houses[0].position = b
        let detour = try #require(engine.route(a, c))
        #expect(!detour.points.contains(b))
        #expect(engine.cachedRoutes.count == 1)
    }
}
