import Foundation
import Testing
import SceneKit
import GameCore
@testable import APerfectLittleWorld

struct DrawbridgeGeometryTests {
    typealias G = DrawbridgeGeometry

    @Test
    func anglesAndLengthMatchTheHillToBankSpan() {
        #expect(abs(G.raisedAngle + .pi / 2) < 1e-9)
        #expect(G.loweredAngle > 0 && G.loweredAngle < .pi / 4)
        #expect(abs(G.length * cos(G.loweredAngle) - G.run) < 1e-9)
        #expect(abs(G.length * sin(G.loweredAngle) - G.drop) < 1e-9)
        #expect(G.bankOffset > 1.45)
        #expect(G.angle(for: .closed) == G.raisedAngle)
        #expect(G.angle(for: .closing) == G.raisedAngle)
        #expect(G.angle(for: .opening) == G.loweredAngle)
        #expect(G.angle(for: .open) == G.loweredAngle)
    }

    @Test
    func walkLiftFollowsHillDeckAndBank() {
        #expect(G.walkLift(dx: 0, d: 0.3, open: false) == G.hilltopSurface)
        #expect(G.walkLift(dx: 0, d: 0.55, open: true) == G.hilltopSurface)
        // Continuous at the hinge and along the deck.
        var previous = G.walkLift(dx: 0, d: 0.13, open: true)
        var d: CGFloat = 0.13
        while d <= G.passageEnd {
            let lift = G.walkLift(dx: 0, d: d, open: true)
            #expect(abs(lift - previous) < 0.03, "jump at d \(d)")
            #expect(lift <= previous + 1e-9)
            previous = lift
            d += 0.01
        }
        let mid = G.walkLift(dx: 0, d: (G.hingeOffset + G.bankOffset) / 2, open: true)
        #expect(abs(mid - (G.hilltopSurface + G.landingSurface) / 2) < 1e-6)
        #expect(abs(G.walkLift(dx: 0, d: G.bankOffset - 1e-6, open: true) - G.landingSurface) < 1e-4)
        #expect(G.walkLift(dx: 0, d: G.passageEnd + 0.01, open: true) == 0)
        // Not open: the deck is not a floor.
        #expect(G.walkLift(dx: 0, d: G.hingeOffset + 0.1, open: false) == 0)
        // Off the strip: flat ground.
        #expect(G.walkLift(dx: 0.4, d: 0.3, open: true) == 0)
    }

    private func scene(_ state: DrawbridgeState) throws -> (SCNNode, SCNNode, SCNNode, CGFloat, CGFloat) {
        var snapshot = MockWorldSnapshot.make()
        snapshot.castle.bridge = state
        let root = SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode
        let bridge = try #require(root.childNode(withName: "drawbridge", recursively: false))
        let deck = try #require(bridge.childNodes.first { $0.geometry is SCNBox })
        return (root, bridge, deck, CGFloat(snapshot.castle.position.x), CGFloat(snapshot.castle.position.y))
    }

    @Test
    func renderedLoweredDeckRunsFromHillPathOntoTheBank() throws {
        for state in [DrawbridgeState.open, .opening] {
            let (root, bridge, deck, castleX, castleZ) = try scene(state)
            #expect(abs(bridge.eulerAngles.x - G.loweredAngle) < 1e-6)
            #expect(abs(bridge.position.x - castleX) < 1e-6)
            let box = try #require(deck.geometry as? SCNBox)
            let t = box.height / 2, half = box.length / 2
            let near = deck.convertPosition(SCNVector3(0, t, -half), to: root)
            let far = deck.convertPosition(SCNVector3(0, t, half), to: root)
            func topY(atD d: CGFloat) -> CGFloat {
                let z = castleZ + d
                return near.y + (far.y - near.y) * (z - near.z) / (far.z - near.z)
            }
            let farBottom = deck.convertPosition(SCNVector3(0, -t, half), to: root)
            #expect(max(far.z, farBottom.z) - castleZ >= G.bankOffset)
            #expect(abs(topY(atD: G.bankOffset) - G.landingSurface) < 0.01)
            let path = try #require(root.childNode(withName: "castleHillPath", recursively: false))
            let pathBox = try #require(path.geometry as? SCNBox)
            let pathTop = path.position.y + pathBox.height / 2
            #expect(abs(pathTop - G.hilltopSurface) < 1e-4)
            #expect(abs(topY(atD: G.hingeOffset) - pathTop) < 0.002)
            // The hill path reaches the hinge so there is no gap.
            #expect(path.position.z + pathBox.length / 2 - castleZ >= G.hingeOffset)
            #expect(root.childNode(withName: "castleHillPathSlope", recursively: true) == nil)
            let lever = try #require(root.childNode(withName: "bridgeLever:castle", recursively: false))
            let hill = try #require(root.childNode(withName: "castleHill", recursively: false))
            let cone = try #require(hill.geometry as? SCNCone)
            let hillDistance = hypot((lever.position.x - castleX) / (cone.topRadius * hill.scale.x),
                                     (lever.position.z - castleZ) / (cone.topRadius * hill.scale.z))
            #expect(hillDistance < 1)
            #expect(lever.childNode(withName: "bridgeLeverHitTarget", recursively: false) != nil)
        }

    }

    @Test
    func moatIsVisibleOutsideTheUnchangedHillAndContainsCrocodiles() throws {
        let (root, _, _, castleX, castleZ) = try scene(.closed)
        let water = try #require(root.childNode(withName: "castleMoatWater", recursively: false))
        let waterCylinder = try #require(water.geometry as? SCNCylinder)
        let ground = try #require(root.childNode(withName: "ground", recursively: false))
        let groundBox = try #require(ground.geometry as? SCNBox)
        #expect(water.position.y + waterCylinder.height / 2 < ground.position.y + groundBox.height / 2)
        let hill = try #require(root.childNode(withName: "castleHill", recursively: false))
        let hillCone = try #require(hill.geometry as? SCNCone)
        #expect(waterCylinder.radius > hillCone.bottomRadius)
        #expect(hillCone.bottomRadius == 0.96)
        let crocodiles = root.childNodes.filter { $0.name == "decorativeMoatCrocodile" }
        #expect(crocodiles.count == 2)
        for crocodile in crocodiles {
            let dx = crocodile.position.x - castleX, dz = crocodile.position.z - castleZ
            let hillDistance = hypot(dx / (hillCone.bottomRadius * hill.scale.x),
                                     dz / (hillCone.bottomRadius * hill.scale.z))
            let waterDistance = hypot(dx / (waterCylinder.radius * water.scale.x),
                                      dz / (waterCylinder.radius * water.scale.z))
            #expect(hillDistance > 1 && waterDistance < 1)
        }
    }

    @Test
    func renderedRaisedDeckStandsUpAtTheHinge() throws {
        for state in [DrawbridgeState.closed, .closing] {
            let (root, bridge, deck, _, castleZ) = try scene(state)
            #expect(abs(bridge.eulerAngles.x - G.raisedAngle) < 1e-6)
            let box = try #require(deck.geometry as? SCNBox)
            let tip = deck.convertPosition(SCNVector3(0, 0, box.length / 2), to: root)
            #expect(abs(tip.z - castleZ - G.hingeOffset) < 0.001)
            #expect(tip.y > G.hingeHeight + 0.3)
        }
    }

    @Test
    func realSceneCollisionUsesTheGeometryPassage() throws {
        let (root, _, _, castleX, castleZ) = try scene(.open)
        let open = WalkCollision(root: root, bridgeOpen: true)
        let closed = WalkCollision(root: root, bridgeOpen: false)
        var d: CGFloat = 0.70
        while d < G.passageEnd - 0.02 {
            #expect(open.allows(x: castleX, z: castleZ + d + 0.02, fromX: castleX, fromZ: castleZ + d))
            d += 0.02
        }
        #expect(!closed.allows(x: castleX, z: castleZ + 0.6, fromX: castleX, fromZ: castleZ + 1.0))
        #expect(!closed.allows(x: castleX, z: castleZ + G.hingeOffset + 0.01,
                               fromX: castleX, fromZ: castleZ + G.hingeOffset - 0.01))
    }
}
