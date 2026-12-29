import Foundation
import Testing
import SceneKit
import GameCore
@testable import APerfectLittleWorld

struct WalkBridgeAndPortalTests {
    @Test @MainActor
    func starterVillageHasWalkStart() throws {
        let snapshot = GameEngine(seed: 12).snapshot
        let root = SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode
        let collision = WalkCollision(root: root)
        let projection = try collision.placementProjection(snapshot: snapshot).get()
        #expect(!projection.diagnostics.possibleStarts.isEmpty)
        #expect(projection.diagnostics.possibleStarts.allSatisfy {
            collision.allows(x: CGFloat($0.x), z: CGFloat($0.y))
        })
    }

    @Test @MainActor
    func blockedSquareDoesNotProvideUnsafeWalkStarts() throws {
        let snapshot = GameEngine(seed: 12).snapshot
        let root = SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode
        let minX = try #require(snapshot.squareCells.map(\.x).min())
        let maxX = try #require(snapshot.squareCells.map(\.x).max())
        let minY = try #require(snapshot.squareCells.map(\.y).min())
        let maxY = try #require(snapshot.squareCells.map(\.y).max())
        let obstruction = SCNNode(geometry: SCNBox(width: CGFloat(maxX - minX + 2), height: 1,
                                                   length: CGFloat(maxY - minY + 2), chamferRadius: 0))
        obstruction.name = "select:blockedSquare"
        obstruction.position = SCNVector3(CGFloat(minX + maxX) / 2, 0.5, CGFloat(minY + maxY) / 2)
        root.addChildNode(obstruction)
        let projection = WalkCollision(root: root).placementProjection(snapshot: snapshot)
        if case .failure(.spawnSetIncomplete) = projection { return }
        Issue.record("A fully blocked square must not produce Walk starts")
    }

    private func point(x: Int, y: Int) throws -> GridPoint {
        try JSONDecoder().decode(GridPoint.self, from: Data("{\"x\":\(x),\"y\":\(y)}".utf8))
    }

    private func collision(bridgeOpen: Bool, bridgeEscape: Bool = false) -> WalkCollision {
        let root = SCNNode()
        let moat = SCNNode(geometry: SCNCylinder(radius: 1.75, height: 0.025))
        moat.name = "castleMoatWater"
        root.addChildNode(moat)

        let bridge = SCNNode()
        bridge.name = "drawbridge"
        bridge.position = SCNVector3(0, DrawbridgeGeometry.hingeHeight, DrawbridgeGeometry.hingeOffset)
        bridge.eulerAngles.x = bridgeOpen ? DrawbridgeGeometry.loweredAngle : DrawbridgeGeometry.raisedAngle
        root.addChildNode(bridge)
        let deck = SCNNode(geometry: SCNBox(width: DrawbridgeGeometry.deckWidth,
                                            height: DrawbridgeGeometry.deckThickness,
                                            length: DrawbridgeGeometry.length, chamferRadius: 0))
        deck.position = SCNVector3(0, 0, DrawbridgeGeometry.length / 2)
        bridge.addChildNode(deck)

        return WalkCollision(root: root, bridgeOpen: bridgeOpen,
                             bridgeEscapeAllowed: bridgeEscape)
    }

    /// Walks in 0.02 steps and reports whether every step is allowed.
    private func walk(_ collision: WalkCollision, x: CGFloat = 0, from: CGFloat, to: CGFloat) -> Bool {
        let step: CGFloat = from < to ? 0.02 : -0.02
        var z = from
        while (step > 0 && z + step <= to + 1e-9) || (step < 0 && z + step >= to - 1e-9) {
            guard collision.allows(x: x, z: z + step, fromX: x, fromZ: z) else { return false }
            z += step
        }
        return true
    }

    @Test
    func openBridgeAllowsOnlyItsNarrowWaterCrossing() {
        let collision = collision(bridgeOpen: true)
        #expect(collision.allows(x: 0, z: 0.55))
        #expect(!collision.allows(x: 0.5, z: 0.55))
        #expect(!collision.allows(x: 0.5, z: 0.55, fromX: 0.5, fromZ: 1.1))
        #expect(collision.allows(x: 0, z: 1.8))
        #expect(walk(collision, from: 0.13, to: 1.96))
        #expect(walk(collision, from: 1.96, to: 0.13))
        #expect(!walk(collision, x: 0.18, from: 0.13, to: 1.96))
        for d in stride(from: CGFloat(0.9), through: 0.975, by: 0.015) {
            #expect(collision.allows(x: 0, z: d, fromX: 0, fromZ: d - 0.02))
        }
        #expect(!collision.allows(x: 0.2, z: 0.7, fromX: 0, fromZ: 0.7))
        #expect(!collision.allows(x: 0, z: 0.1, fromX: 0, fromZ: 0.13))
    }

    @Test
    func closedBridgeBlocksEntryButLetsAnOccupantRetreat() {
        let closedCollision = collision(bridgeOpen: false)
        // Bank -> deck and hill -> deck are denied.
        #expect(!closedCollision.allows(x: 0, z: 1.7, fromX: 0, fromZ: 1.96))
        #expect(!closedCollision.allows(x: 0, z: 0.55, fromX: 0, fromZ: 1.96))
        #expect(!closedCollision.allows(x: 0, z: DrawbridgeGeometry.hingeOffset + 0.01,
                                        fromX: 0, fromZ: DrawbridgeGeometry.hingeOffset - 0.01))
        #expect(!walk(closedCollision, from: 0.2, to: 1.96))
        #expect(!walk(closedCollision, from: 1.96, to: 0.2))
        // Walking on the hilltop stays allowed.
        #expect(walk(closedCollision, from: 0.13, to: 0.54))
        #expect(walk(closedCollision, from: 0.54, to: 0.13))
        // Someone already on the deck can retreat either way, never into water.
        let escape = collision(bridgeOpen: false, bridgeEscape: true)
        #expect(walk(escape, from: 1.3, to: 1.96))
        #expect(walk(escape, from: 1.3, to: 0.2))
        #expect(!closedCollision.allows(x: 0.4, z: 1.3, fromX: 0, fromZ: 1.3))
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

    @Test
    func decorativeShrubsArePassableButSolidSceneryStillBlocks() {
        let root = SCNNode()
        let park = SCNNode()
        park.name = "walkPark:test"
        root.addChildNode(park)

        let shrub = SCNNode(geometry: SCNSphere(radius: 0.16))
        shrub.name = "parkShrub"
        shrub.position.y = 0.16
        park.addChildNode(shrub)

        let tree = SCNNode(geometry: SCNBox(width: 0.5, height: 0.4,
                                            length: 0.5, chamferRadius: 0))
        tree.name = "tree"
        tree.position = SCNVector3(1, 0.2, 0)
        park.addChildNode(tree)

        let collision = WalkCollision(root: root, bridgeOpen: true)
        #expect(collision.allows(x: 0, z: 0))
        #expect(!collision.allows(x: 1, z: 0))

        let interior = SCNNode()
        let courtyardShrub = SCNNode(geometry: SCNSphere(radius: 0.28))
        courtyardShrub.name = "courtyardShrub"
        courtyardShrub.position.y = 0.58
        interior.addChildNode(courtyardShrub)
        #expect(WalkInteriorBounds.obstacles(in: interior).isEmpty)
    }
}
