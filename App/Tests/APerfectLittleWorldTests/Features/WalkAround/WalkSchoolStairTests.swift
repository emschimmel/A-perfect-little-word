import Testing
import SceneKit
import GameCore
@testable import APerfectLittleWorld

struct WalkSchoolStairTests {
    @Test
    func descendingStairwellIsLinedBelowTheFloor() {
        let root = SCNNode()
        let floor = SCNNode(geometry: SCNBox(width: 12, height: 0.3, length: 8, chamferRadius: 0))
        floor.name = "floor"
        floor.position.y = -0.15
        root.addChildNode(floor)
        let stair = InteriorStaircase.add(to: root, name: "select:floor:0", x: 4.8, up: false)
        InteriorStaircase.orientForWalk(stair, in: root, z: WalkHouseStairs.downZ, descending: true)
        let lining = SCNNode()
        for node in root.childNodes where node.name == "stairwellLining" {
            lining.addChildNode(node.clone())
        }
        #expect(lining.childNodes.count == 5)
        let scene = SCNScene()
        scene.rootNode.addChildNode(lining)
        let renderer = SCNRenderer(device: nil, options: nil)
        renderer.scene = scene
        let camera = SCNNode()
        camera.camera = SCNCamera()
        scene.rootNode.addChildNode(camera)
        renderer.pointOfView = camera
        _ = renderer.snapshot(atTime: 0, with: CGSize(width: 32, height: 32), antialiasingMode: .none)
        let center = SCNVector3(5.1, -1, WalkHouseStairs.downZ)
        let endpoints = [
            SCNVector3(4, -1, WalkHouseStairs.downZ),
            SCNVector3(6, -1, WalkHouseStairs.downZ),
            SCNVector3(5.1, -1, WalkHouseStairs.downZ - 0.7),
            SCNVector3(5.1, -1, WalkHouseStairs.downZ + 0.7),
            SCNVector3(5.1, -3, WalkHouseStairs.downZ)
        ]
        for end in endpoints {
            #expect(!lining.hitTestWithSegment(from: center, to: end, options: nil).isEmpty)
        }
    }

    @MainActor @Test
    func rightClassroomEntranceIsClearOfPupilFurnitureOnEveryFloor() throws {
        let snapshot = MockWorldSnapshot.make()
        for floor in 0..<4 {
            let view = WalkBuildingSceneView()
            view.apply(snapshot: snapshot, buildingID: 105, isHouse: false, isSchool: true,
                       floor: floor, barn: false, style: .lowPoly, fieldOfView: 60,
                       inputEnabled: true, language: .en, classroomTitle: { $0 },
                       commandVersion: 0, command: .forward, jumpVersion: 0)
            let root = try #require(view.scene?.rootNode)
            let furniture = WalkInteriorBounds.obstacles(in: root).filter {
                $0.node?.name?.hasPrefix("pupil") == true
            }
            for step in 0...25 {
                let z = 1.7 - CGFloat(step) * 0.1
                #expect(!furniture.contains { $0.contains(x: 3.8, z: z, radius: 0.14) })
            }
        }
    }

    @MainActor @Test
    func schoolStairsAreClickableAtEyeHeightOnEveryFloor() throws {
        let snapshot = MockWorldSnapshot.make()
        for style in [VisualStyle.lowPoly, .realistic, .cartoon] {
            for floor in 0..<4 {
                let view = WalkBuildingSceneView()
                view.apply(snapshot: snapshot, buildingID: 105, isHouse: false, isSchool: true,
                           floor: floor, barn: false, style: style, fieldOfView: 60,
                           inputEnabled: true, language: .en, classroomTitle: { $0 },
                           commandVersion: 0, command: .forward, jumpVersion: 0)
                let scene = try #require(view.scene)
                let root = scene.rootNode
                let renderer = SCNRenderer(device: nil, options: nil)
                renderer.scene = scene
                renderer.pointOfView = view.pointOfView
                _ = renderer.snapshot(atTime: 0, with: CGSize(width: 64, height: 64), antialiasingMode: .none)

                let stairs: [(CGFloat, Int)] = (floor > 0 ? [(WalkHouseStairs.downZ, floor - 1)] : [])
                    + (floor < 3 ? [(WalkHouseStairs.upZ, floor + 1)] : [])
                for (z, targetFloor) in stairs {
                    let from = SCNVector3(4.1, 1.58, z)
                    let to = SCNVector3(5.9, 1.58, z)
                    let hit = try #require(root.hitTestWithSegment(from: from, to: to, options: nil).first)
                    var selectable: SCNNode? = hit.node
                    while let current = selectable, current.name?.hasPrefix("select:") != true {
                        selectable = current.parent
                    }
                    #expect(selectable?.name == "select:floor:\(targetFloor)")
                    #expect(!WalkInteriorBounds.obstacles(in: root).contains {
                        $0.contains(x: 4.1, z: z, radius: 0.14)
                    })
                }
            }
        }
    }
}
