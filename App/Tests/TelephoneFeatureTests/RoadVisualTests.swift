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
                    let atEdge = sidewalks.filter {
                        $0.contains(x + CGFloat(dx) * 0.435, z + CGFloat(dz) * 0.435)
                    }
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
        #expect(abs(square.position.y + box.height / 2 - road.position.y) < 0.0001)
        let sidewalks = rectangles(root, named: "sidewalk")
        #expect(!sidewalks.contains { $0.contains(100.435, 100) || $0.contains(101.565, 100) })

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
    func moatApproachMeetsPavementAtTheSameHeight() throws {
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
        #expect(abs(clipped.position.y + strip.position.y + box.height / 2 - pavement.position.y) < 0.0001)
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
}
