import AppKit
import GameCore
import SceneKit
import Testing
@testable import APerfectLittleWorld

struct TelephonePlacementTests {
    private func point(_ x: Int, _ y: Int, relativeTo origin: GridPoint) -> GridPoint {
        var result = origin
        result.x += x
        result.y += y
        return result
    }

    private func fixture() -> WorldSnapshot {
        var snapshot = GameEngine(seed: 12).snapshot
        let castle = snapshot.castle.position
        snapshot.houses = []
        snapshot.buildings = []
        snapshot.gatherables = []
        snapshot.squareCells = []
        snapshot.roads = (0..<30).map { point($0 - 15, 20, relativeTo: castle) }
        return snapshot
    }

    @Test
    func deterministicDistributionAndUnselectedRemoval() throws {
        var snapshot = fixture()
        let positions = TelephoneBoothLayout.positions(in: snapshot)
        #expect(positions.count == 3)
        for (index, booth) in positions.enumerated() {
            #expect(positions.dropFirst(index + 1).allSatisfy {
                hypot(Double(booth.road.x - $0.road.x), Double(booth.road.y - $0.road.y)) >= 3
            })
        }
        snapshot.roads.reverse()
        #expect(TelephoneBoothLayout.positions(in: snapshot) == positions)
        let unused = try #require(snapshot.roads.first { road in !positions.contains { $0.road == road } })
        snapshot.roads.removeAll { $0 == unused }
        #expect(TelephoneBoothLayout.positions(in: snapshot) == positions)
        snapshot.dayProgress += 0.1
        #expect(TelephoneBoothLayout.positions(in: snapshot) == positions)
    }

    @Test
    func cachedLayoutKeepsExistingBoothsAndReplacesOnlyBlockedSites() throws {
        let cache = TelephoneBoothLayout.Cache()
        let snapshot = fixture()
        let original = cache.positions(in: snapshot, generation: 1)
        #expect(original.count == 3)

        var irrelevant = snapshot
        var resource = try #require(GameEngine(seed: 12).snapshot.gatherables.first)
        resource.position = point(100, 100, relativeTo: snapshot.castle.position)
        irrelevant.gatherables = [resource]
        #expect(cache.positions(in: irrelevant, generation: 1) == original)

        var blocked = snapshot
        resource.position = original[0].road
        resource.position.x += original[0].offsetX
        resource.position.y += original[0].offsetY
        blocked.gatherables = [resource]
        let replaced = cache.positions(in: blocked, generation: 1)
        #expect(replaced.count == original.count)
        #expect(!replaced.contains(original[0]))
        #expect(Array(replaced.prefix(2)) == Array(original.dropFirst()))

        #expect(cache.positions(in: snapshot, generation: 1) == replaced)
        #expect(cache.positions(in: snapshot, generation: 2) == original)

        let context = TelephoneCallContext(booth: original[0], gameGeneration: 2, layoutCache: cache)
        #expect(context.isAvailable(in: snapshot, generation: 2))
        #expect(!context.isAvailable(in: blocked, generation: 2))
    }

    @Test
    func fillsSparseSitesWithoutOverlappingOccupiedOrOtherRoadCells() throws {
        var snapshot = fixture()
        let castle = snapshot.castle.position
        snapshot.roads = [point(0, 20, relativeTo: castle), point(1, 20, relativeTo: castle),
                          point(2, 20, relativeTo: castle)]
        let positions = TelephoneBoothLayout.positions(in: snapshot)
        #expect(positions.count == 3)
        let originalResource = GameEngine(seed: 12).snapshot.gatherables
        var resource = try #require(originalResource.first)
        var blocked = positions[0].road
        blocked.x += positions[0].offsetX
        blocked.y += positions[0].offsetY
        resource.position = blocked
        snapshot.gatherables = [resource]
        for booth in TelephoneBoothLayout.positions(in: snapshot) {
            var adjacent = booth.road
            adjacent.x += booth.offsetX
            adjacent.y += booth.offsetY
            #expect(!snapshot.roads.contains(adjacent))
            #expect(adjacent != blocked)
            #expect(booth != positions[0])
        }

        let single = point(0, 20, relativeTo: castle)
        snapshot.roads = [single]
        snapshot.gatherables = Array(originalResource.prefix(4))
        #expect(snapshot.gatherables.count == 4)
        for (index, direction) in [(0, -1), (1, 0), (0, 1), (-1, 0)].enumerated() {
            snapshot.gatherables[index].position = point(direction.0, 20 + direction.1, relativeTo: castle)
        }
        #expect(TelephoneBoothLayout.positions(in: snapshot).isEmpty)
    }

    @Test
    func fixedSceneryAndSquareAreAvoidedAcrossSeasons() {
        var snapshot = fixture()
        let castle = snapshot.castle.position
        snapshot.roads = (-16 ... -8).map { point($0, 12, relativeTo: castle) } +
                         (8...12).map { point($0, 7, relativeTo: castle) } +
                         (0...6).map { point($0, 20, relativeTo: castle) }
        snapshot.squareCells = [point(0, 20, relativeTo: castle)]
        let positions = TelephoneBoothLayout.positions(in: snapshot)
        #expect(!positions.isEmpty)
        for booth in positions {
            let x = Double(booth.road.x - castle.x) + Double(booth.offsetX) * PedestrianRouteProjection.sidewalkOffset
            let y = Double(booth.road.y - castle.y) + Double(booth.offsetY) * PedestrianRouteProjection.sidewalkOffset
            #expect(abs(x + 12) > 3.265 || abs(y - 12) > 1.965)
            #expect(abs(x - 10) > 1.565 || abs(y - 7) > 1.365)
            #expect(!snapshot.squareCells.contains(booth.road))
        }
        snapshot.season.hasSnowCover.toggle()
        #expect(TelephoneBoothLayout.positions(in: snapshot) == positions)
    }

    @Test @MainActor
    func renderedBoothsUseSharedPositionAndBlockWalking() {
        _ = NSApplication.shared
        let snapshot = GameEngine(seed: 12).snapshot
        let positions = TelephoneBoothLayout.positions(in: snapshot)
        let root = SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode
        let collision = WalkCollision(root: root)
        #expect((3...5).contains(positions.count))
        for booth in positions {
            let name = "telephoneBooth:\(booth.road.x):\(booth.road.y)"
            let node = root.childNode(withName: name, recursively: false)
            #expect(node != nil)
            #expect(TelephoneBoothLayout.position(named: name, in: snapshot) == booth)
            if let node {
                #expect(abs(node.position.x - (CGFloat(booth.road.x) + CGFloat(booth.offsetX) *
                    CGFloat(PedestrianRouteProjection.sidewalkOffset))) < 0.0001)
                #expect(abs(node.position.z - (CGFloat(booth.road.y) + CGFloat(booth.offsetY) *
                    CGFloat(PedestrianRouteProjection.sidewalkOffset))) < 0.0001)
                #expect(!collision.allows(x: node.position.x, z: node.position.z))
            }
        }
    }
}
