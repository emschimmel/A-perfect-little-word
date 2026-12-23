import Foundation
import Testing
@testable import GameCore

@Suite struct StarterLayoutTests {
    @Test func starterMarketExistsAndHasNormalSnapshot() throws {
        for seed in [UInt64(1), 12, 42, 1337] {
            let world = World(seed: seed)
            let market = try #require(world.buildings.first { $0.type == .market })
            #expect(world.firstMarketBuilt)
            #expect(world.buildings.filter { $0.type == .market }.count == 1)
            #expect(world.roads.contains { adjacent(market.position, $0) })
            #expect(!world.roads.contains(market.position))
            #expect(!world.gatherables.contains { $0.position == market.position })
            #expect(world.snapshot().markets.contains { $0.buildingID == market.id })
            let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))
            #expect(restored.snapshot().markets.contains { $0.buildingID == market.id })
        }
    }

    @Test func starterAnchorsAndBuildingsAreDistinct() {
        let world = World(seed: 42)
        let sameSeed = World(seed: 42)
        #expect(world.roadWideningVersion == 2)
        #expect(world.main.position == StarterLayout.main)
        #expect(world.houses.map(\.position) == sameSeed.houses.map(\.position))
        #expect(world.buildings.map(\.position) == sameSeed.buildings.map(\.position))
        let positions = [world.main.position] + world.houses.map(\.position) + world.buildings.map(\.position)
        #expect(Set(positions).count == positions.count)
        #expect(Set(positions).isDisjoint(with: Set(world.roads)))
    }

    private func adjacent(_ a: GridPoint, _ b: GridPoint) -> Bool {
        abs(a.x - b.x) + abs(a.y - b.y) == 1
    }

    @Test func roadsJoinCastleSquareHomesAndWorkplaces() {
        let world = World(seed: 42)
        let roads = Set(world.roads), square = Set(world.squareCells)
        let positions = [world.main.position] + world.houses.map(\.position) + world.buildings.map(\.position)
        #expect(!square.isEmpty && square.isDisjoint(with: roads))
        #expect(roads.isDisjoint(with: Set(positions)))
        #expect(roads.isDisjoint(with: StarterLayout.waterCells))
        for position in positions {
            #expect(roads.contains { adjacent(position, $0) })
        }
        var connected: Set<GridPoint> = [world.roads[0]]
        var changed = true
        while changed {
            let next = roads.filter { p in connected.contains { adjacent(p, $0) } }
            let old = connected.count
            connected.formUnion(next)
            changed = connected.count != old
        }
        #expect(connected == roads)
        #expect(connected.contains { adjacent(world.main.position, $0) })
        #expect(world.roads == StarterLayout.sorted(roads))
        #expect(world.squareCells == StarterLayout.sorted(square))
    }

    @Test func expandedRoadsAvoidInitialObjectsAndRemainConnected() throws {
        for seed in 0..<100 {
            let world = World(seed: UInt64(seed))
            let roads = Set(world.roads)
            let occupied = Set(world.gatherables.map(\.position) + world.houses.map(\.position) +
                               world.buildings.map(\.position) + [world.main.position])
            #expect(roads.isDisjoint(with: Set(world.squareCells)))
            #expect(roads.count > StarterLayout.roadCells.count)
            #expect(roads.isDisjoint(with: occupied))
            #expect(roads.isDisjoint(with: StarterLayout.waterCells))
            var connected: Set<GridPoint> = [world.roads[0]]
            while true {
                let next = roads.filter { point in connected.contains { adjacent(point, $0) } }
                let count = connected.count
                connected.formUnion(next)
                if connected.count == count { break }
            }
            #expect(connected == roads)
            let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))
            #expect(restored.roads == world.roads)
        }
    }

    @Test func additionalCarriageAccessStreetsAreConnectedAndRespectObstacles() {
        let westAccess = GridPoint(x: 3, y: 1)
        let westBeyond = GridPoint(x: 2, y: 1)
        let eastAccess = GridPoint(x: 5, y: 1)
        let eastBeyond = GridPoint(x: 6, y: 1)
        let unobstructed = StarterLayout.extendedRoads(avoiding: [])
        #expect(unobstructed.isSuperset(of: [westAccess, westBeyond, eastAccess, eastBeyond]))

        let blocked = StarterLayout.extendedRoads(avoiding: [westAccess, eastAccess])
        #expect(blocked.isDisjoint(with: [westAccess, westBeyond, eastAccess, eastBeyond]))
        #expect(StarterLayout.roadCells.isSubset(of: blocked))
    }

    @Test func newRoadsAppearInSnapshotsAndSurviveSaveRoundTrip() throws {
        for seed in [UInt64(1), 12, 42, 1337] {
            let world = World(seed: seed)
            #expect(world.roads.contains { adjacent(world.main.position, $0) })
            #expect(world.snapshot().roads == world.roads)
            let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))
            #expect(restored.snapshot().roads == world.roads)
            #expect(restored.gatherables.map(\.position) == world.gatherables.map(\.position))
            #expect(restored.rng == world.rng)
        }
    }

    @Test func savedOldRoadLayoutIsPreserved() throws {
        var world = World(seed: 42)
        world.roads = StarterLayout.sorted(StarterLayout.roadCells)
        let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))
        #expect(restored.roads == world.roads)
    }

    @Test func replenishmentAvoidsRoadsAndOccupiedCells() {
        for seed in 0..<20 {
            let engine = GameEngine(seed: UInt64(seed))
            for _ in 0..<5 {
                engine.world.collectedKinds = WorkRules.ObjectKind.allCases
                engine.replenishObjects()
            }
            let objects = engine.world.gatherables.map(\.position)
            let forbidden = Set(engine.world.roads)
                .union(StarterLayout.waterCells)
                .union([engine.world.main.position] + engine.world.houses.map(\.position) +
                       engine.world.buildings.map(\.position))
            #expect(Set(objects).count == objects.count)
            #expect(forbidden.isDisjoint(with: objects))
        }
    }

    @Test func newSitesAreFreeAndDirectlyOnExistingRoad() throws {
        var world = World(seed: 3)
        let position = try #require(world.newBuildingPosition())
        #expect(world.roads.contains { adjacent(position, $0) })
        #expect(!world.roads.contains(position))
        #expect(!StarterLayout.waterCells.contains(position))
        #expect(!world.gatherables.contains { $0.position == position })
        world.houses.append(.init(id: world.nextID, name: "Example", position: position, food: 0, budget: 0))
        let second = try #require(world.newBuildingPosition())
        #expect(second != position)
        #expect(world.roads.contains { adjacent(second, $0) })
        let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))
        #expect(restored.newBuildingPosition() == second)
        #expect(restored.roads == world.roads && restored.squareCells == world.squareCells)
    }

    @Test func immigrantSideRoadCanCrossReservedCastleBufferToSafeSite() throws {
        let world = World(seed: 42)
        let origin = GridPoint(x: 100, y: 100)
        let roads: Set<GridPoint> = [origin]
        let castleBuffer = StarterLayout.castleBuffer(around: origin)
        let site = try #require(world.immigrantSite(seed: 42, roads: roads,
            occupied: castleBuffer, roadBlocked: []))
        let added = site.roads.subtracting(roads)

        #expect(!added.isEmpty)
        #expect(!castleBuffer.contains(site.position))
        #expect(!StarterLayout.waterCells.contains(site.position))
        #expect(added.isDisjoint(with: StarterLayout.waterCells))
        #expect(added.isDisjoint(with: roads))
        #expect(!RoadWideningLayout.addsPavedBlock(roads: roads, added: added))
        #expect(added.contains { adjacent(site.position, $0) })
    }

    @Test func legacyBusServiceBuildsAConnectingRouteAroundTheSquare() throws {
        var legacy = World(seed: 42)
        legacy.roads = StarterLayout.sorted(StarterLayout.roadCells)
        legacy.squareCells = StarterLayout.sorted(StarterLayout.squareCells)
        legacy.squareFootpaths = nil
        legacy.busService = nil
        let originalRoads = Set(legacy.roads)

        let engine = GameEngine(world: legacy)

        let service = try #require(engine.world.busService)
        #expect(engine.world.failure == nil)
        #expect(service.stops.count == engine.world.houses.count +
            engine.world.buildings.filter { $0.type == .school }.count)
        let route = try BusRoute.plan(station: service.station,
            stops: service.stops.map { .init(buildingID: $0.buildingID, road: $0.road) },
            roads: Set(engine.world.roads).union([service.station]),
            blocked: engine.busRouteBlockedCells)
        #expect(route.flatMap(\.points).allSatisfy { !engine.world.squareCells.contains($0) })
        #expect(Set(engine.world.roads).subtracting(originalRoads).isEmpty == false)
    }

    @Test func unavailableRoadFrontageDoesNotProduceOverlappingSite() {
        let road = Set([GridPoint(x: 0, y: 0)])
        let occupied = Set([GridPoint(x: 0, y: 1), GridPoint(x: 0, y: -1), GridPoint(x: 1, y: 0), GridPoint(x: -1, y: 0)])
        #expect(StarterLayout.buildingPosition(seed: 2, roads: road, occupied: occupied) == nil)
    }

    @Test func starterObjectsAreSeededAndPersisted() throws {
        let a = World(seed: 42)
        let b = World(seed: 42)
        #expect(a.gatherables.count == Balance.initialObjectsPerKind * WorkRules.ObjectKind.allCases.count)
        for kind in WorkRules.ObjectKind.allCases {
            #expect(a.gatherables.filter { $0.kind == kind }.count == Balance.initialObjectsPerKind)
        }
        #expect(a.gatherables.map(\.position) == b.gatherables.map(\.position))
        let decoded = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(a))
        #expect(decoded.gatherables.map(\.position) == a.gatherables.map(\.position))
        #expect(decoded.rng == a.rng)
    }
    @Test func gridRoutesAroundObstaclesAndAccountsForRoads() {
        let start = GridPoint(x: 0, y: 0), end = GridPoint(x: 2, y: 0)
        let road = Set([start, GridPoint(x: 1, y: 0), end])
        let straight = GridRoute.find(from: start, to: end, blocked: [], roads: road)!
        #expect(straight.distance == 2)
        #expect(straight.minutes == 1.5 * Balance.movementSlowdownFactor) // D-595: road factor kept, 5x slower
        let obstacle = Set([GridPoint(x: 1, y: 0)])
        let detour = GridRoute.find(from: start, to: end, blocked: obstacle, roads: [])!
        #expect(!detour.points.contains(GridPoint(x: 1, y: 0)))
        #expect(abs(detour.distance - 2 * 2.0.squareRoot()) < 0.000001)
        let enclosed = Set([-1, 0, 1].flatMap { x in
            [-1, 0, 1].compactMap { y in x == 0 && y == 0 ? nil : GridPoint(x: x, y: y) }
        })
        #expect(GridRoute.find(from: start, to: GridPoint(x: 3, y: 3), blocked: enclosed, roads: []) == nil)
    }

}
