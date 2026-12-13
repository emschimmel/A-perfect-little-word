import Testing
import SceneKit
import GameCore
@testable import APerfectLittleWorld

struct CastleStableTests {
    @Test
    func stableNavigationIsBidirectionalAndDoesNotChangeEngineRooms() {
        let kitchen = CastlePlace.room(.kitchen)
        #expect(CastleRooms.links(kitchen).contains { $0.target == .stable && !$0.stair })
        #expect(CastleRooms.links(.stable).count == 1)
        #expect(CastleRooms.links(.stable).first?.target == kitchen)
        #expect(CastlePlace(key: "stable") == .stable)
        #expect(CastlePlace(key: "kitchen") == kitchen)
        #expect(CastlePlace(key: "unknown") == nil)
        #expect(CastleRoom.allCases.count == 8)
        for room in CastleRoom.allCases {
            for link in CastleRooms.links(CastlePlace.room(room)) {
                #expect(CastleRooms.links(link.target).contains { $0.target == .room(room) })
            }
        }
    }

    @Test
    func stableHasFixturesAndNoInventedOccupantsInEveryStyle() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.castle.queenRoom = .kitchen
        snapshot.castle.queenPosition = nil
        snapshot.castle.queenTargetBuildingID = nil
        snapshot.castle.jester?.room = .kitchen
        for style in [VisualStyle.lowPoly, .realistic, .cartoon] {
            let scene = CastleInteriorBuilder(snapshot: snapshot, style: style, room: .kitchen,
                                              showingStable: true).build()
            let root = scene.rootNode
            for index in 0..<3 {
                let stall = try #require(root.childNode(withName: "stableStall:\(index)", recursively: false))
                #expect(stall.childNode(withName: "stableHay:\(index)", recursively: false) != nil)
                #expect(stall.childNode(withName: "stableWater:\(index)", recursively: false) != nil)
                #expect(stall.childNode(withName: "stableSaddle:\(index)", recursively: false) != nil)
            }
            #expect(root.childNodes.filter { $0.name?.hasPrefix("stableStall:") == true }.count == 3)
            #expect(root.childNode(withName: "stablePitchfork", recursively: false) != nil)
            #expect(root.childNode(withName: "select:kitchen", recursively: false) != nil)
            #expect(root.childNode(withName: "queen", recursively: true) == nil)
            #expect(root.childNode(withName: "jester", recursively: true) == nil)
            #expect(!root.childNodes.contains { $0.name?.hasPrefix("staff:") == true })
            #expect(!root.childNodes.contains { $0.name?.hasPrefix("horse") == true })
        }
    }

    @MainActor @Test
    func walkViewBuildsAndReturnsWithoutMovingSimulation() throws {
        let snapshot = MockWorldSnapshot.make()
        let view = WalkCastleInteriorSceneView()
        view.apply(snapshot: snapshot, style: .lowPoly, room: .kitchen, showingStable: true,
                   roomTitle: "Stable", commandVersion: 0, command: .forward,
                   fieldOfView: 60, inputEnabled: true)
        #expect(view.scene?.rootNode.childNode(withName: "stableStall:0", recursively: false) != nil)
        let camera = try #require(view.pointOfView)
        #expect(abs(camera.position.z - 2.45) < 0.001)
        view.apply(snapshot: snapshot, style: .lowPoly, room: .kitchen, showingStable: false,
                   roomTitle: "Kitchen", commandVersion: 0, command: .forward,
                   fieldOfView: 60, inputEnabled: true)
        #expect(view.scene?.rootNode.childNode(withName: "select:stable", recursively: false) != nil)
        #expect(view.scene?.rootNode.childNode(withName: "stableStall:0", recursively: false) == nil)
    }

    @Test
    func walkDoorMeshesAreReachableFromTheAisle() throws {
        let snapshot = MockWorldSnapshot.make()
        for stable in [false, true] {
            let scene = CastleInteriorBuilder(snapshot: snapshot, style: .lowPoly, room: .kitchen,
                                              showingStable: stable).build()
            let root = scene.rootNode
            let renderer = SCNRenderer(device: nil, options: nil)
            renderer.scene = scene
            renderer.pointOfView = root.childNode(withName: "mapCamera", recursively: false)
            _ = renderer.snapshot(atTime: 0, with: CGSize(width: 64, height: 64), antialiasingMode: .none)
            let expected = stable ? "select:kitchen" : "select:stable"
            let door = try #require(root.childNode(withName: expected, recursively: false))
            let from = SCNVector3(0, 1.4, 2.45)
            let to = SCNVector3(door.position.x, 1.4, 3.3)
            let hit = try #require(root.hitTestWithSegment(from: from, to: to, options: nil).first)
            var node: SCNNode? = hit.node
            var found = false
            while let current = node {
                if current === door { found = true; break }
                node = current.parent
            }
            #expect(found)
        }
    }
}
