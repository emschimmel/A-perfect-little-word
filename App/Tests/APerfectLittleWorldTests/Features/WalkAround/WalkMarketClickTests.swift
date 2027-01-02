import GameCore
import SceneKit
import Testing
@testable import APerfectLittleWorld

@MainActor
struct WalkMarketClickTests {
    @Test
    func walkingThroughMarketGateExitsOnlyInTheOutwardDirection() {
        #expect(WalkMarketExitThreshold.crossed(
            from: SCNVector3(6.6, 1.58, 0), to: SCNVector3(6.8, 1.58, 0)))
        #expect(!WalkMarketExitThreshold.crossed(
            from: SCNVector3(6.8, 1.58, 0), to: SCNVector3(6.6, 1.58, 0)))
        #expect(!WalkMarketExitThreshold.crossed(
            from: SCNVector3(6.6, 1.58, 0.6), to: SCNVector3(6.8, 1.58, 0.6)))
    }

    @Test(arguments: [
        ("stall:3:occupied", WalkMarketClickTarget.stall(3), 2.0),
        ("walkMarketExit", WalkMarketClickTarget.exit, 1.6)
    ])
    func targetsRespectReachAndForegroundObstacles(
        name: String, expected: WalkMarketClickTarget, reach: CGFloat
    ) throws {
        let scene = SCNScene()
        let root = scene.rootNode
        let group = SCNNode()
        group.name = name
        root.addChildNode(group)
        let surface = SCNNode(geometry: SCNBox(width: 1, height: 1, length: 0.1, chamferRadius: 0))
        surface.position = SCNVector3(0, 1, -2)
        group.addChildNode(surface)
        let renderer = SCNRenderer(device: nil, options: nil)
        renderer.scene = scene
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.position = SCNVector3(0, 1, 0)
        root.addChildNode(camera)
        renderer.pointOfView = camera
        func render() {
            _ = renderer.snapshot(atTime: 0, with: CGSize(width: 64, height: 64), antialiasingMode: .none)
        }
        func hit() throws -> SCNHitTestResult {
            try #require(root.hitTestWithSegment(
                from: SCNVector3(0, 1, 0), to: SCNVector3(0, 1, -3), options: nil).first)
        }
        render()
        let targetHit = try hit()
        #expect(targetHit.node === surface)
        let hitZ = root.convertPosition(targetHit.worldCoordinates, from: nil).z
        #expect(WalkMarketClickTarget.resolve(
            [targetHit], root: root, visitor: SCNVector3(0, 1, hitZ + reach - 0.01)) == expected)
        #expect(WalkMarketClickTarget.resolve(
            [targetHit], root: root, visitor: SCNVector3(0, 1, hitZ + reach + 0.01)) == nil)

        let blocker = SCNNode(geometry: SCNBox(width: 1, height: 1, length: 0.1, chamferRadius: 0))
        blocker.position = SCNVector3(0, 1, -1)
        root.addChildNode(blocker)
        render()
        let hits = root.hitTestWithSegment(from: SCNVector3(0, 1, 0), to: SCNVector3(0, 1, -3),
                                          options: [SCNHitTestOption.searchMode.rawValue: SCNHitTestSearchMode.all.rawValue])
        let blockedHit = try #require(hits.first)
        #expect(blockedHit.node === blocker)
        #expect(hits.contains { $0.node === surface })
        #expect(WalkMarketClickTarget.resolve(hits, root: root, visitor: camera.position) == nil)
        #expect(WalkMarketClickTarget.resolve([targetHit], root: SCNNode(), visitor: camera.position) == nil)
    }

    @Test
    func realMarketStallSurfacesShareTheSameTarget() throws {
        let snapshot = MockWorldSnapshot.make()
        let scene = MarketInteriorBuilder(snapshot: snapshot, id: 106, style: .lowPoly).build()
        let root = scene.rootNode
        let stall = try #require(root.childNode(withName: "stall:2:unknown", recursively: false))
        let renderer = SCNRenderer(device: nil, options: nil)
        renderer.scene = scene
        renderer.pointOfView = root.childNode(withName: "mapCamera", recursively: false)
        _ = renderer.snapshot(atTime: 0, with: CGSize(width: 64, height: 64), antialiasingMode: .none)
        for name in ["counter", "counterFront", "stallPost"] {
            let surface = try #require(stall.childNode(withName: name, recursively: true))
            let center = surface.convertPosition(SCNVector3Zero, to: root)
            let x = center.x + (name == "counterFront" ? 0.6 : 0)
            let from = SCNVector3(x, center.y + 0.04, center.z + 0.8)
            let to = SCNVector3(x, center.y + 0.04, center.z - 0.1)
            let hits = root.hitTestWithSegment(from: from, to: to, options: nil)
            let hit = try #require(hits.first, "Missing hit for \(name)")
            #expect(hit.node === surface, "Unexpected foreground geometry for \(name)")
            #expect(WalkMarketClickTarget.resolve([hit], root: root, visitor: from) == .stall(2))
        }
    }
}
