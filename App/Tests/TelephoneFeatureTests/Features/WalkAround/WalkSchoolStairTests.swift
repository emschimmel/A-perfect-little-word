import Testing
import SceneKit
import GameCore
@testable import APerfectLittleWorld

struct WalkSchoolStairTests {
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

                let stairs: [(CGFloat, Int)] = (floor > 0 ? [(-4.8, floor - 1)] : [])
                    + (floor < 3 ? [(4.8, floor + 1)] : [])
                for (x, targetFloor) in stairs {
                    let from = SCNVector3(x, 1.58, 2.1)
                    let to = SCNVector3(x, 1.58, 4.1)
                    let hit = try #require(root.hitTestWithSegment(from: from, to: to, options: nil).first)
                    var selectable: SCNNode? = hit.node
                    while let current = selectable, current.name?.hasPrefix("select:") != true {
                        selectable = current.parent
                    }
                    #expect(selectable?.name == "select:floor:\(targetFloor)")
                    #expect(!WalkInteriorBounds.obstacles(in: root).contains {
                        $0.contains(x: x, z: 2.45, radius: 0.14)
                    })
                }
            }
        }
    }
}
