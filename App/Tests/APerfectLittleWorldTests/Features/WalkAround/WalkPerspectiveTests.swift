import Testing
import AppKit
import SceneKit
@testable import APerfectLittleWorld

struct WalkPerspectiveTests {
    @Test
    func testJumpApexIsQuarterOfCharacterHeightAndLandsOnGround() {
        #expect(abs(WalkAvatar.jumpHeight - WalkAvatar.height * 0.25) < 1e-9)
        #expect(abs(WalkJump.offset(elapsed: WalkJump.duration / 2) - WalkAvatar.jumpHeight) < 1e-9)
        #expect(WalkJump.offset(elapsed: 0) == 0)
        #expect(WalkJump.offset(elapsed: WalkJump.duration) == 0)
        #expect(WalkJump.offset(elapsed: -1) == 0)
    }

    @Test
    func testAvatarHeightMatchesEyeHeight() {
        let node = WalkAvatar.build(appearance: .init(skin: .brown, clothes: .blue),
                                    look: .init(hair: .black, longHair: true))
        let (low, high) = node.boundingBox
        #expect(abs(high.y - WalkAvatar.height) < 0.001)
        #expect(low.y > -0.001)
        #expect(WalkAvatar.eyeHeight < WalkAvatar.height)
    }

    @Test
    func testChaseCameraSitsBehindAndAboveGround() {
        let eye = SCNVector3(0, 0.32, 0)
        let placed = WalkChaseCamera.place(eye: eye, yaw: 0, pitch: 0, collision: nil)
        #expect(placed.position.z > 0.6)   // behind a visitor facing -z
        #expect(placed.position.y >= 0.05)
        let low = WalkChaseCamera.place(eye: eye, yaw: 0, pitch: 1.4, collision: nil)
        #expect(low.position.y >= 0.05)
    }

    @MainActor @Test
    func testPerspectivePersistsAndSyncsAcrossStateAndPreferences() throws {
        let name = "WalkPerspectiveTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let walk = WalkModeState(defaults: defaults)
        let preferences = Preferences(defaults: defaults)
        #expect(walk.perspective == .firstPerson)
        walk.setPerspective(.thirdPerson)
        #expect(walk.perspective == .thirdPerson)
        #expect(preferences.walkPerspective == .thirdPerson)
        #expect(WalkModeState(defaults: defaults).perspective == .thirdPerson)
        #expect(walk.effectivePerspective == .thirdPerson)
        walk.togglePerspective()
        #expect(walk.perspective == .firstPerson)
        preferences.walkPerspective = .firstPerson
        #expect(walk.perspective == .firstPerson)
        preferences.walkPerspective = .thirdPerson
        preferences.resetGameSettings()
        #expect(walk.perspective == .firstPerson)
    }

    @MainActor @Test
    func testJumpCanBeRequestedOutdoorsButNotIndoors() throws {
        let name = "WalkJumpTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let walk = WalkModeState(defaults: defaults)
        walk.jump()
        #expect(walk.jumpVersion == 0)
        walk.isActive = true
        walk.jump()
        #expect(walk.jumpVersion == 1)
        walk.enterCastle()
        walk.jump()
        #expect(walk.jumpVersion == 1)
        walk.leaveCastle()
        walk.jump()
        #expect(walk.jumpVersion == 2)
    }

    @Test
    func testJumpClearanceIncludesOverheadAndStillBlocksGroundObstacles() {
        let root = SCNNode()
        let group = SCNNode()
        group.name = "gatherableID:1"
        root.addChildNode(group)
        let overhead = SCNNode(geometry: SCNBox(width: 0.2, height: 0.06, length: 0.2, chamferRadius: 0))
        overhead.position = SCNVector3(0.2, 0.455, 0)
        group.addChildNode(overhead)
        let wall = SCNNode(geometry: SCNBox(width: 0.2, height: 0.5, length: 0.2, chamferRadius: 0))
        wall.position = SCNVector3(1, 0.25, 0)
        group.addChildNode(wall)

        let collision = WalkCollision(root: root)
        // The visitor's ground collision radius fits beside the branch, but
        // the wider raised arms still require jump clearance.
        #expect(collision.allows(x: 0, z: 0))
        #expect(!collision.allowsJump(x: 0, z: 0))
        // This is the same check used for horizontal steps while airborne.
        #expect(!collision.allowsJump(x: 0.2, z: 0))
        #expect(collision.allowsJump(x: 0.5, z: 0))
        #expect(!collision.allows(x: 1, z: 0))
        #expect(!collision.allowsJump(x: 1, z: 0))
    }

    @Test
    func visitorInsideBusStopCanMoveOutButCannotWalkThroughIt() {
        let root = SCNNode()
        let stop = SCNNode()
        stop.name = "busStop:1"
        let post = SCNNode(geometry: SCNBox(width: 0.1, height: 0.4, length: 0.1, chamferRadius: 0))
        post.position.y = 0.2
        stop.addChildNode(post)
        root.addChildNode(stop)
        let wallGroup = SCNNode()
        wallGroup.name = "gatherableID:2"
        let wall = SCNNode(geometry: SCNBox(width: 0.1, height: 0.4, length: 1, chamferRadius: 0))
        wall.position = SCNVector3(0.35, 0.2, 0)
        wallGroup.addChildNode(wall)
        root.addChildNode(wallGroup)

        let collision = WalkCollision(root: root)
        #expect(!collision.allows(x: 0, z: 0))
        #expect(collision.allows(x: 0.08, z: 0, fromX: 0.04, fromZ: 0))
        #expect(!collision.allows(x: 0.02, z: 0, fromX: 0.04, fromZ: 0))
        #expect(!collision.allows(x: -0.3, z: 0, fromX: 0.2, fromZ: 0))
        #expect(!collision.allows(x: 0.4, z: 0, fromX: 0.04, fromZ: 0))
    }
}
