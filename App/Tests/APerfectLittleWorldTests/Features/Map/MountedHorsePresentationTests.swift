import SceneKit
import Testing
@testable import APerfectLittleWorld

struct MountedHorsePresentationTests {
    @Test
    func horseRemainsSelectableWhenMeadowGroundIsTheFirstHit() {
        let meadow = SCNNode()
        meadow.name = "walkMeadow:7"
        let grass = SCNNode()
        grass.name = "meadowGrass"
        meadow.addChildNode(grass)
        let horse = SCNNode()
        horse.name = "walkMeadowHorse:52"
        let body = SCNNode()
        body.name = "horseBody"
        horse.addChildNode(body)
        meadow.addChildNode(horse)

        #expect(WalkMeadowHorseHitSelection.resolve(
            firstHit: grass, allHits: [grass, body]
        ) === horse)

        let fence = SCNNode()
        fence.name = "meadowFenceRail"
        meadow.addChildNode(fence)
        #expect(WalkMeadowHorseHitSelection.resolve(
            firstHit: fence, allHits: [fence, body]
        ) == nil)
    }

    @Test
    func returningHorseAndNonHorseMeadowClicksRemainInactive() {
        let meadow = SCNNode()
        meadow.name = "walkMeadow:7"
        let ground = SCNNode()
        ground.name = "meadowGround"
        meadow.addChildNode(ground)
        let returningHorse = SCNNode()
        returningHorse.name = "walkMeadowHorseReturning:52"
        let body = SCNNode()
        body.name = "horseBody"
        returningHorse.addChildNode(body)
        meadow.addChildNode(returningHorse)

        #expect(WalkMeadowHorseHitSelection.resolve(
            firstHit: body, allHits: [body]
        ) == nil)
        #expect(WalkMeadowHorseHitSelection.isInMeadow(ground))
    }

    @MainActor
    @Test
    func sceneRefreshPreservesMountedWaitingAndReturningHorses() throws {
        let view = MapSceneView(frame: .zero)
        let oldRoot = SCNNode()
        let newRoot = SCNNode()
        let states = [
            ("walkMeadowHorse:41", "41"),
            ("walkMeadowHorseWaiting:42", "42"),
            ("walkMeadowHorseReturning:43", "43")
        ]
        var horses: [String: SCNNode] = [:]
        for (name, id) in states {
            let horse = SCNNode()
            horse.name = name
            if id != "41" {
                horse.runAction(SCNAction.wait(duration: 15), forKey: "meadowHorseReturn")
            }
            oldRoot.addChildNode(horse)
            horses[id] = horse
            let snapshotHorse = SCNNode()
            snapshotHorse.name = "walkMeadowHorse:\(id)"
            newRoot.addChildNode(snapshotHorse)
        }

        view.preserveTransientMeadowHorses(from: oldRoot, to: newRoot)

        #expect(oldRoot.childNodes.isEmpty)
        for (name, id) in states {
            let horse = try #require(horses[id])
            #expect(horse.parent === newRoot)
            #expect(horse.name == name)
            #expect(newRoot.childNode(withName: name, recursively: false) === horse)
            #expect((horse.action(forKey: "meadowHorseReturn") != nil) == (id != "41"))
        }
    }

    @Test
    func mountedHorseCollisionRoutesAroundObstaclesAndReturnsHome() throws {
        let root = SCNNode()
        let objects = SCNNode()
        objects.name = "gatherableID:1"
        root.addChildNode(objects)
        let horse = SCNNode(geometry: SCNBox(width: 0.4, height: 0.5, length: 0.6,
                                              chamferRadius: 0))
        horse.name = "walkMeadowHorse:52"
        horse.position = SCNVector3(-1, 0.25, 0)
        objects.addChildNode(horse)
        let tree = SCNNode(geometry: SCNBox(width: 0.6, height: 0.7, length: 0.6,
                                             chamferRadius: 0))
        tree.name = "tree"
        tree.position = SCNVector3(0, 0.35, 0)
        objects.addChildNode(tree)

        let collision = WalkCollision(root: root, visitorRadius: 0.24,
                                      ignoredMeadowHorseID: 52)
        #expect(collision.allows(x: -1, z: 0))
        #expect(!collision.allows(x: 0, z: 0))
        let returnRoute = try #require(collision.route(
            from: SCNVector3(-1, 0, 0), to: SCNVector3(1, 0, 0)
        ))
        #expect(returnRoute.count > 2)
        for index in 1..<returnRoute.count {
            let start = returnRoute[index - 1]
            let end = returnRoute[index]
            #expect(collision.allows(x: end.x, z: end.z, fromX: start.x, fromZ: start.z))
        }
        #expect(abs(WalkJump.offset(elapsed: WalkJump.duration / 2, heightMultiplier: 0.8) -
                    WalkAvatar.jumpHeight * 0.8) < 1e-9)
    }
}
