import GameCore
import SceneKit
import Testing
@testable import APerfectLittleWorld

struct WalkWallFinishTests {
    @Test
    func materialFollowsWorkplaceType() {
        for type in [BuildingType.woodGathererOffice, .woodWorker, .chickenCoop] {
            #expect(WorkplaceInteriorBuilder.wallFinish(for: type) == .wood)
        }
        for type in [BuildingType.stoneGathererOffice, .stoneMasonry] {
            #expect(WorkplaceInteriorBuilder.wallFinish(for: type) == .brick)
        }
        for type in [BuildingType.ironGathererOffice, .forge] {
            #expect(WorkplaceInteriorBuilder.wallFinish(for: type) == .iron)
        }
        #expect(WorkplaceInteriorBuilder.wallFinish(for: .school) == nil)
    }

    @Test @MainActor
    func walkShellKeepsWindowOpeningsAndFinishesBothWalls() {
        for (finish, seamName): (WorkplaceInteriorBuilder.WallFinish, String) in [
            (.wood, "woodPlankSeam"), (.brick, "brickMortar"), (.iron, "ironPlateSeam")
        ] {
            let scene = SCNScene()
            WalkInteriorShell.add(to: scene, style: .realistic, wallColor: "#a88469", dark: false, finish: finish)
            for name in ["walkFrontWall", "walkRightWall"] {
                let walls = scene.rootNode.childNodes.filter { $0.name == name }
                #expect(!walls.isEmpty)
                let fullHeightPanels = walls.filter { ($0.geometry as? SCNBox)?.height ?? 0 > 1 }
                #expect(!fullHeightPanels.isEmpty)
                #expect(fullHeightPanels.allSatisfy { $0.childNode(withName: seamName, recursively: true) != nil })
            }
            #expect(scene.rootNode.childNodes.filter { $0.name == "walkWindow" }.count == 4)
        }
    }
}
