import AppKit
import SceneKit
import Testing
@testable import APerfectLittleWorld

struct SceneKitPresentationSupportTests {
    @Test func removeAndPauseHelpersAreNilSafe() {
        let parent = SCNNode()
        let child = SCNNode()
        parent.addChildNode(child)
        child.isPaused = true

        SceneKitPresentationSupport.removeNode(child)
        #expect(child.parent == nil)
        SceneKitPresentationSupport.removeNode(nil)
        SceneKitPresentationSupport.setPaused(true, on: nil as SCNNode?)
        SceneKitPresentationSupport.setPaused(false, on: child)
        #expect(!child.isPaused)

        let scene = SCNScene()
        SceneKitPresentationSupport.setPaused(true, on: scene)
        #expect(scene.isPaused)
        SceneKitPresentationSupport.setPaused(false, on: nil as SCNScene?)
        #expect(scene.isPaused)
    }

    @Test func replaceNodeReusesAttachedIdentityAndRebuildsOtherwise() {
        let parent = SCNNode()
        let otherParent = SCNNode()
        var builds = 0
        func make() -> SCNNode {
            builds += 1
            let node = SCNNode()
            node.name = "replacement-\(builds)"
            return node
        }

        let first = SceneKitPresentationSupport.replaceNodeIfIdentityChanged(
            current: nil, on: parent, identityChanged: false, make: make)
        #expect(builds == 1)
        #expect(first.parent === parent)

        let reused = SceneKitPresentationSupport.replaceNodeIfIdentityChanged(
            current: first, on: parent, identityChanged: false, make: make)
        #expect(reused === first)
        #expect(builds == 1)

        let replaced = SceneKitPresentationSupport.replaceNodeIfIdentityChanged(
            current: first, on: parent, identityChanged: true, make: make)
        #expect(replaced !== first)
        #expect(first.parent == nil)
        #expect(replaced.parent === parent)
        #expect(builds == 2)

        let moved = SceneKitPresentationSupport.replaceNodeIfIdentityChanged(
            current: replaced, on: otherParent, identityChanged: false, make: make)
        #expect(moved !== replaced)
        #expect(replaced.parent == nil)
        #expect(moved.parent === otherParent)
        #expect(builds == 3)
    }

    @Test func boundsAndCameraHelpersUseLocalCoordinates() {
        let bounds = (min: SCNVector3(-1, 0, -2), max: SCNVector3(1, 2, 2))
        #expect(SceneKitPresentationSupport.horizontalDistanceToBounds(
            SCNVector3(0, 5, 0), bounds: bounds) == 0)
        #expect(SceneKitPresentationSupport.horizontalDistanceToBounds(
            SCNVector3(3, 0, 0), bounds: bounds) == 2)
        #expect(SceneKitPresentationSupport.horizontalDistanceToBounds(
            SCNVector3(3, 0, 5), bounds: bounds) == hypot(CGFloat(2), CGFloat(3)))

        let root = SCNNode()
        let bench = SCNNode()
        bench.position = SCNVector3(2, 0, -3)
        root.addChildNode(bench)
        let camera = SCNNode()
        camera.position = SCNVector3(4, 1, -1)
        root.addChildNode(camera)
        let local = SceneKitPresentationSupport.cameraPosition(camera, in: bench, relativeTo: root)
        #expect(abs(local.x - 2) < 0.001)
        #expect(abs(local.y - 1) < 0.001)
        #expect(abs(local.z - 2) < 0.001)
    }
}
