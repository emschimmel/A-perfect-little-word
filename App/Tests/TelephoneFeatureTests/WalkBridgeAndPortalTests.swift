import Foundation
import Testing
import SceneKit
import GameCore
@testable import APerfectLittleWorld

struct WalkBridgeAndPortalTests {
    private func point(x: Int, y: Int) throws -> GridPoint {
        try JSONDecoder().decode(GridPoint.self, from: Data("{\"x\":\(x),\"y\":\(y)}".utf8))
    }

    private func collision(bridgeOpen: Bool) -> WalkCollision {
        let root = SCNNode()
        let moat = SCNNode(geometry: SCNCylinder(radius: 0.85, height: 0.025))
        moat.name = "castleMoatWater"
        root.addChildNode(moat)

        let bridge = SCNNode()
        bridge.name = "drawbridge"
        bridge.position = SCNVector3(0, 0.15, 0.325)
        root.addChildNode(bridge)
        let deck = SCNNode(geometry: SCNBox(width: 0.25, height: 0.06, length: 0.45, chamferRadius: 0))
        deck.position = SCNVector3(0, 0, 0.225)
        bridge.addChildNode(deck)

        return WalkCollision(root: root, bridgeOpen: bridgeOpen)
    }

    @Test
    func openBridgeAllowsOnlyItsNarrowWaterCrossing() {
        let collision = collision(bridgeOpen: true)
        #expect(collision.allows(x: 0, z: 0.55))
        #expect(!collision.allows(x: 0.5, z: 0.55))
        #expect(!collision.allows(x: 0.5, z: 0.55, fromX: 0.5, fromZ: 1.1))
        #expect(collision.allows(x: 0, z: 1.1))
    }

    @Test
    func closedBridgeBlocksEntryButLetsAnOccupantRetreat() {
        let collision = collision(bridgeOpen: false)
        #expect(!collision.allows(x: 0, z: 0.55, fromX: 0, fromZ: 1.1))
        #expect(collision.allows(x: 0, z: 0.55, fromX: 0, fromZ: 0.45))
        #expect(collision.allows(x: 0, z: 1.1, fromX: 0, fromZ: 0.55))
        #expect(!collision.allows(x: 0.4, z: 0.55, fromX: 0, fromZ: 0.55))
    }

    @Test
    func castleCollisionLeavesOnlyTheNarrowFrontDoorApproachOpen() {
        let root = SCNNode()
        let castle = SCNNode()
        castle.name = "select:__castle__"
        castle.scale = SCNVector3(0.23, 0.23, 0.23)
        root.addChildNode(castle)
        let wall = SCNNode(geometry: SCNBox(width: 1.2, height: 1, length: 1, chamferRadius: 0))
        wall.position.y = 0.25
        castle.addChildNode(wall)

        let collision = WalkCollision(root: root, bridgeOpen: true)
        #expect(collision.allows(x: 0, z: 0.15))
        #expect(!collision.allows(x: 0.15, z: 0.15))
    }

    @Test
    func castleEntryRequiresTheVisitorToReachTheCastleSide() throws {
        let castle = try point(x: 4, y: -3)
        #expect(WalkBridgePassage.canEnterCastle(visitor: SCNVector3(4, 0.32, -2.7), castle: castle))
        #expect(!WalkBridgePassage.canEnterCastle(visitor: SCNVector3(4, 0.32, -2.0), castle: castle))
        #expect(!WalkBridgePassage.canEnterCastle(visitor: SCNVector3(4.4, 0.32, -2.7), castle: castle))
    }

    @Test
    func castlePortalsRequireProximityAndUseTheRenderedVisitorLocation() {
        let visitor = SCNVector3(0, 1.58, 2.45)
        #expect(WalkCastlePortalAccess.permits(visitor: visitor, hit: SCNVector3(0, 1.0, 3.2)))
        #expect(!WalkCastlePortalAccess.permits(visitor: visitor, hit: SCNVector3(3, 1.0, 3.2)))
    }
}
