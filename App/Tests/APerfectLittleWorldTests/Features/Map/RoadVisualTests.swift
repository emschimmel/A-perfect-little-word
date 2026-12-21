import GameCore
import SceneKit
import Testing
@testable import APerfectLittleWorld

struct RoadVisualTests {
    private struct Rect {
        let minX: CGFloat
        let maxX: CGFloat
        let minZ: CGFloat
        let maxZ: CGFloat

        init(_ node: SCNNode, _ plane: SCNPlane) {
            minX = node.position.x - plane.width / 2
            maxX = node.position.x + plane.width / 2
            minZ = node.position.z - plane.height / 2
            maxZ = node.position.z + plane.height / 2
        }

        func contains(_ x: CGFloat, _ z: CGFloat) -> Bool {
            x > minX && x < maxX && z > minZ && z < maxZ
        }

        func overlaps(_ other: Rect) -> Bool {
            min(maxX, other.maxX) - max(minX, other.minX) > 0.00001 &&
            min(maxZ, other.maxZ) - max(minZ, other.minZ) > 0.00001
        }
    }

    private func point(_ x: Int, _ y: Int) -> GridPoint {
        var result = GameEngine(seed: 12).snapshot.castle.position
        result.x = x + 100
        result.y = y + 100
        return result
    }

    private func rectangles(_ root: SCNNode, named name: String) -> [Rect] {
        root.childNodes.compactMap { node in
            guard node.name == name, let plane = node.geometry as? SCNPlane else { return nil }
            return Rect(node, plane)
        }
    }

    @Test @MainActor
    func continuousRoadsAndSidewalksFollowOnlySnapshotCells() {
        let layouts = [
            [point(0, 0), point(1, 0), point(2, 0)], // straight and endpoints
            [point(0, 0), point(1, 0), point(1, 1)], // turn
            [point(0, 0), point(-1, 0), point(1, 0), point(0, 1)], // T
            [point(0, 0), point(-1, 0), point(1, 0), point(0, -1), point(0, 1)], // crossing
            [point(0, 0)], // isolated endpoint
            [point(0, 0), point(1, 1)] // diagonal is not a connection
        ]
        for layout in layouts {
            var snapshot = GameEngine(seed: 12).snapshot
            snapshot.roads = layout
            snapshot.squareCells = []
            let root = SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode
            let pavement = rectangles(root, named: "road")
            let sidewalks = rectangles(root, named: "sidewalk")
            let cells = Set(layout)
            #expect(!pavement.isEmpty)
            #expect(!root.childNodes.filter { $0.name == "sidewalkJoint" }.isEmpty)
            #expect(!root.childNodes.filter { $0.name == "sidewalkCurb" }.isEmpty)
            for (index, rect) in pavement.enumerated() {
                for other in pavement.dropFirst(index + 1) { #expect(!rect.overlaps(other)) }
            }
            for (index, rect) in sidewalks.enumerated() {
                for other in sidewalks.dropFirst(index + 1) { #expect(!rect.overlaps(other)) }
            }
            let area = pavement.reduce(CGFloat.zero) { $0 + ($1.maxX - $1.minX) * ($1.maxZ - $1.minZ) }
            #expect(abs(area - CGFloat(cells.count)) < 0.0001)
            for cell in layout {
                let x = CGFloat(cell.x), z = CGFloat(cell.y)
                #expect(pavement.filter { $0.contains(x, z) }.count == 1)
                for (dx, dz) in [(0, -1), (0, 1), (-1, 0), (1, 0)] {
                    var neighbor = cell
                    neighbor.x += dx
                    neighbor.y += dz
                    // Sidewalks now run from the cell centre to the verge:
                    // sample their middle, away from the joined cell corner.
                    let along = CGFloat(PedestrianRouteProjection.sidewalkOffset)
                    let across: CGFloat = 0.45
                    let probeX = dx == 0 ? x + across : x + CGFloat(dx) * along
                    let probeZ = dz == 0 ? z + across : z + CGFloat(dz) * along
                    let atEdge = sidewalks.filter { $0.contains(probeX, probeZ) }
                    #expect(atEdge.count == (cells.contains(neighbor) ? 0 : 1))
                }
            }
        }
    }

    @Test @MainActor
    func squareJoinsRoadWithoutPavingOverItOrBlockingWalking() throws {
        var snapshot = GameEngine(seed: 12).snapshot
        snapshot.roads = [point(0, 0), point(1, 0), point(2, 0)]
        snapshot.squareCells = [point(1, 0)]
        let root = SceneBuilder(snapshot: snapshot, style: .realistic).build().rootNode
        let roadRects = rectangles(root, named: "road")
        #expect(roadRects.count == 2)
        #expect(!roadRects.contains { $0.contains(101, 100) })
        let square = try #require(root.childNodes.first { $0.name == "square" })
        let box = try #require(square.geometry as? SCNBox)
        let road = try #require(root.childNodes.first { $0.name == "road" && $0.geometry is SCNPlane })
        // The road surface stops short of the square's top surface, so the
        // two differently coloured tiles cannot be coplanar.
        #expect(square.position.y + box.height / 2 - road.position.y > 0.004)
        let sidewalks = rectangles(root, named: "sidewalk")
        // No sidewalk joins a road cell to the square. Sample the old edge
        // position away from the perpendicular strips' joined edges.
        let edge = CGFloat(PedestrianRouteProjection.sidewalkOffset)
        #expect(!sidewalks.contains {
            $0.contains(100 + edge, 100.45) || $0.contains(102 - edge, 100.45)
        })

        // Test the actual collision collector with just the road presentation.
        let roadRoot = SCNNode()
        for node in root.childNodes where ["road", "square", "sidewalk", "sidewalkJoint", "sidewalkCurb"].contains(node.name ?? "") {
            roadRoot.addChildNode(node.clone())
        }
        let collision = WalkCollision(root: roadRoot)
        for cell in snapshot.roads {
            #expect(collision.allows(x: CGFloat(cell.x), z: CGFloat(cell.y)))
            #expect(collision.allowsJump(x: CGFloat(cell.x), z: CGFloat(cell.y)))
        }
    }

    @Test @MainActor
    func moatApproachRendersAboveOverlappingPavement() throws {
        var snapshot = GameEngine(seed: 12).snapshot
        var approach = snapshot.castle.position
        approach.y += 1
        var road = approach
        road.y += 1
        snapshot.roads = [approach, road]
        snapshot.squareCells = []
        let root = SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode
        let clipped = try #require(root.childNodes.first { $0.name == "road" && $0.geometry == nil })
        let strip = try #require(clipped.childNodes.first)
        let box = try #require(strip.geometry as? SCNBox)
        let pavement = try #require(root.childNodes.first { $0.name == "road" && $0.geometry is SCNPlane })
        #expect(clipped.position.y + strip.position.y + box.height / 2 - pavement.position.y > 0.004)
        #expect(!clipped.childNodes.isEmpty)
    }

    @Test @MainActor
    func styleAndSnowDoNotChangeRoadGeometry() {
        var snapshot = GameEngine(seed: 12).snapshot
        snapshot.roads = [point(0, 0), point(1, 0), point(1, 1), point(1, -1)]
        snapshot.squareCells = []
        func signature(_ root: SCNNode) -> [String] {
            root.childNodes.compactMap { node in
                guard let name = node.name, ["road", "sidewalk", "sidewalkJoint", "sidewalkCurb"].contains(name),
                      let plane = node.geometry as? SCNPlane else { return nil }
                return "\(name):\(node.position.x):\(node.position.y):\(node.position.z):\(plane.width):\(plane.height)"
            }.sorted()
        }
        let normal = signature(SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode)
        for style in [VisualStyle.realistic, .cartoon] {
            #expect(signature(SceneBuilder(snapshot: snapshot, style: style).build().rootNode) == normal)
        }
        snapshot.season.hasSnowCover = true
        #expect(signature(SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode) == normal)
    }

    @Test @MainActor
    func parkCountIsTheCeilingOfHouseCountDividedByFive() {
        var snapshot = MockWorldSnapshot.make()
        snapshot.roads = (20..<80).map { point($0, 0) }
        snapshot.squareCells = []
        let templateHouse = snapshot.houses[0]
        for houseCount in [0, 1, 5, 6, 10, 11, 15, 16] {
            snapshot.houses = houseCount == 0 ? [] : [templateHouse]
            while snapshot.houses.count < houseCount {
                var house = templateHouse
                house.id = Int64(1_000 + snapshot.houses.count)
                house.position = point(100 + snapshot.houses.count, 0)
                snapshot.houses.append(house)
            }
            let root = SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode
            let expected = (houseCount + 4) / 5
            #expect(root.childNodes.filter { $0.name?.hasPrefix("walkPark:") == true }.count == expected)
        }
    }

    @Test @MainActor
    func sidewalksAreThreeTimesWiderAndLampsScaleWithBuildings() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.roads = [point(0, 0)]
        snapshot.squareCells = []
        let root = SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode
        let sidewalkWidths = root.childNodes.compactMap { node -> CGFloat? in
            guard node.name == "sidewalk", let plane = node.geometry as? SCNPlane else { return nil }
            return plane.width
        }
        #expect(sidewalkWidths.contains { abs($0 - 0.39) < 0.001 })

        snapshot.roads = (20..<80).map { point($0, 0) }
        let booths = Set(TelephoneBoothLayout.positions(in: snapshot))
        let lamps = StreetLampLayout.positions(in: snapshot)
        #expect(lamps.count == (snapshot.houses.count + snapshot.buildings.count + 2) / 3)
        #expect(Set(lamps).count == lamps.count)
        #expect(Set(lamps).isDisjoint(with: booths))
        let scene = SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode
        #expect(scene.childNodes.filter { $0.name == "streetLamp" }.count == lamps.count)

        let previousLampSites = Set(lamps)
        var extraHouse = snapshot.houses[0]
        extraHouse.id += 10_000
        extraHouse.position = point(100, 0)
        snapshot.houses.append(extraHouse)
        let expanded = snapshot.houses.count + snapshot.buildings.count
        let next = StreetLampLayout.positions(
            in: snapshot
        )
        #expect(next.count == (expanded + 2) / 3)
        #expect(previousLampSites.isSubset(of: Set(next)))
    }

    @Test @MainActor
    func centralSquareHasAStreetLampAtEachCorner() throws {
        let snapshot = MockWorldSnapshot.make()
        let squares = Set(snapshot.squareCells)
        let minX = try #require(squares.map(\.x).min())
        let maxX = try #require(squares.map(\.x).max())
        let minY = try #require(squares.map(\.y).min())
        let maxY = try #require(squares.map(\.y).max())
        let topLeft = try #require(snapshot.squareCells.first { $0.x == minX && $0.y == minY })
        let topRight = try #require(snapshot.squareCells.first { $0.x == maxX && $0.y == minY })
        let bottomLeft = try #require(snapshot.squareCells.first { $0.x == minX && $0.y == maxY })
        let bottomRight = try #require(snapshot.squareCells.first { $0.x == maxX && $0.y == maxY })
        let expected = [
            SidewalkLocation(road: topLeft, offsetX: -1, offsetY: -1),
            SidewalkLocation(road: topRight, offsetX: 1, offsetY: -1),
            SidewalkLocation(road: bottomLeft, offsetX: -1, offsetY: 1),
            SidewalkLocation(road: bottomRight, offsetX: 1, offsetY: 1)
        ]
        let lamps = StreetLampLayout.positions(in: snapshot)
        #expect(Set(expected).isSubset(of: Set(lamps)))
        #expect(Set(lamps).count == lamps.count)

        let sceneLamps = SceneBuilder(snapshot: snapshot, style: .lowPoly)
            .build().rootNode.childNodes.filter { $0.name == "streetLamp" }
        for location in expected {
            let offset = Float(PedestrianRouteProjection.sidewalkOffset)
            let x = Float(location.road.x) + Float(location.offsetX) * offset
            let z = Float(location.road.y) + Float(location.offsetY) * offset
            let containsCorner = sceneLamps.contains { lamp in
                let matchesX = abs(lamp.position.x - CGFloat(x)) < 0.001
                let matchesZ = abs(lamp.position.z - CGFloat(z)) < 0.001
                return matchesX && matchesZ
            }
            #expect(containsCorner)
        }
    }

    @Test
    func pedestriansPreferClearSidewalksWithoutChangingRouteTiming() {
        let route = [point(0, 0), point(1, 0), point(2, 0)]
        let roads = Set(route)
        let obstructed = SidewalkLocation(road: route[0], offsetX: 0, offsetY: -1)
        let positions = PedestrianRouteProjection.positions(
            route: route, roads: roads, fixtures: [obstructed])
        #expect(positions[0].y > Double(route[0].y))
        #expect(positions[1].y > Double(route[1].y))
        #expect(positions[2].y > Double(route[2].y))

        let sample = WorkerRouteInterpolator.sample(
            positions: positions, progress: 0, stepMinutes: [4, 4], elapsedRealSeconds: 0.4166666667,
            speed: 1, isPaused: false, isDelayed: false)
        #expect(abs((sample?.position.x ?? .infinity) -
            (positions[0].x + (positions[1].x - positions[0].x) * 0.5)) < 0.000001)
        #expect(abs((sample?.position.y ?? .infinity) -
            (positions[0].y + (positions[1].y - positions[0].y) * 0.5)) < 0.000001)
    }
}
