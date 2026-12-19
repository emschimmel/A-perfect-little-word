import Testing
import SceneKit
import GameCore
@testable import APerfectLittleWorld

struct WalkWorkbenchTests {
    @MainActor @Test
    func actualWorkshopBenchPartsAreSelectableAtReach() throws {
        var snapshot = MockWorldSnapshot.make()
        let index = try #require(snapshot.buildings.firstIndex { $0.id == 101 })
        for type in [BuildingType.woodWorker, .forge, .stoneMasonry] {
            snapshot.buildings[index].type = type
            for style in [VisualStyle.lowPoly, .realistic, .cartoon] {
                let root = WorkplaceInteriorBuilder(snapshot: snapshot, id: 101, barn: false, style: style)
                    .build().rootNode
                for name in ["workbench", "benchLeg", "benchBrace"] {
                    let node = try #require(root.childNodes.first { $0.name == name })
                    let point = node.convertPosition(SCNVector3Zero, to: root)
                    let visitor = SCNVector3(point.x, point.y, point.z + 1)
                    #expect(WalkWorkbench.target(node: node, point: point, root: root,
                        visitorPosition: visitor, snapshot: snapshot, buildingID: 101,
                        isHouse: false, isSchool: false))
                    let distant = SCNVector3(point.x, point.y, point.z + 1.61)
                    #expect(!WalkWorkbench.target(node: node, point: point, root: root,
                        visitorPosition: distant, snapshot: snapshot, buildingID: 101,
                        isHouse: false, isSchool: false))
                }
            }
        }
    }

    @Test
    func targetRejectsForegroundAndWrongContext() throws {
        var snapshot = MockWorldSnapshot.make()
        let index = try #require(snapshot.buildings.firstIndex { $0.id == 101 })
        snapshot.buildings[index].type = .forge
        let root = SCNNode()
        let bench = SCNNode()
        bench.name = "workbench"
        root.addChildNode(bench)
        let outline = SCNNode()
        bench.addChildNode(outline)
        let foreground = SCNNode()
        root.addChildNode(foreground)
        let point = SCNVector3Zero
        func target(_ node: SCNNode, _ id: ID = 101,
                    _ house: Bool = false, _ school: Bool = false) -> Bool {
            WalkWorkbench.target(node: node, point: point, root: root, visitorPosition: point,
                                 snapshot: snapshot, buildingID: id, isHouse: house, isSchool: school)
        }
        #expect(target(bench))
        #expect(target(outline))
        #expect(!target(foreground))
        #expect(!target(bench, 105))
        #expect(!target(bench, 101, true))
        #expect(!target(bench, 101, false, true))
        snapshot.buildings[index].type = .woodGathererOffice
        #expect(!target(bench))
        snapshot.buildings[index].type = .forge
        snapshot.isGameOver = true
        #expect(!target(bench))
        snapshot.isGameOver = false
        bench.removeFromParentNode()
        #expect(!target(bench))
    }

    @MainActor @Test
    func closestHitDoesNotSelectBenchBehindAnObstruction() throws {
        var snapshot = MockWorldSnapshot.make()
        let index = try #require(snapshot.buildings.firstIndex { $0.id == 101 })
        snapshot.buildings[index].type = .forge
        let root = SCNNode()
        let bench = SCNNode(geometry: SCNBox(width: 1, height: 1, length: 0.2, chamferRadius: 0))
        bench.name = "workbench"
        root.addChildNode(bench)
        let scene = SCNScene()
        scene.rootNode.addChildNode(root)
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.position = SCNVector3(0, 0, 2)
        scene.rootNode.addChildNode(camera)
        let renderer = SCNRenderer(device: nil, options: nil)
        renderer.scene = scene
        renderer.pointOfView = camera
        func render() {
            _ = renderer.snapshot(atTime: 0, with: CGSize(width: 64, height: 64), antialiasingMode: .none)
        }
        let from = SCNVector3(0, 0, 1)
        let to = SCNVector3(0, 0, -0.5)
        render()
        let first = try #require(root.hitTestWithSegment(from: from, to: to, options: nil).first)
        #expect(WalkWorkbench.target(for: first, root: root, visitorPosition: from,
                                     snapshot: snapshot, buildingID: 101, isHouse: false, isSchool: false))
        let blocker = SCNNode(geometry: SCNBox(width: 1, height: 1, length: 0.1, chamferRadius: 0))
        blocker.position.z = 0.5
        root.addChildNode(blocker)
        render()
        let blocked = try #require(root.hitTestWithSegment(from: from, to: to, options: nil).first)
        #expect(!WalkWorkbench.target(for: blocked, root: root, visitorPosition: from,
                                     snapshot: snapshot, buildingID: 101, isHouse: false, isSchool: false))
    }
}
