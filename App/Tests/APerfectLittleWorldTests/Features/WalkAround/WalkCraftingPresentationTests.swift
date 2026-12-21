import AppKit
import GameCore
import SceneKit
import Testing
@testable import APerfectLittleWorld

struct WalkCraftingPresentationTests {
    @MainActor @Test
    func workMotionFollowsActionPauseAppearanceAndScene() throws {
        var snapshot = MockWorldSnapshot.make()
        let index = try #require(snapshot.buildings.firstIndex { $0.id == 101 })
        snapshot.buildings[index].type = .forge
        snapshot.isPaused = false
        snapshot.visitorAction = .crafting(.init(buildingID: 101, product: .ironDecoration,
                                                buildingLevel: 1, castleLevel: 1, reservedInputs: []))
        let root = SCNNode()
        let bench = SCNNode(geometry: SCNBox(width: 2, height: 1, length: 1, chamferRadius: 0))
        bench.name = "workbench"
        root.addChildNode(bench)
        let camera = SCNNode()
        camera.position = SCNVector3(0, 1.58, 1)
        root.addChildNode(camera)
        let presentation = WalkCraftingPresentation()
        var appearance = WalkInteractionAppearance(skin: .brown, clothes: .blue)
        func update(_ available: Bool = true) {
            presentation.update(snapshot: snapshot, buildingID: 101, available: available,
                                camera: camera, root: root, appearance: appearance)
        }
        update()
        let hands = try #require(camera.childNode(withName: "visitorCraftingHands", recursively: false))
        #expect(hands.action(forKey: "visitorCraftingMotion") != nil)
        #expect(!hands.isPaused)
        #expect(hands.childNodes.first?.geometry?.firstMaterial?.diffuse.contents as? NSColor == .blue)
        snapshot.isPaused = true
        update()
        #expect(hands.isPaused)
        snapshot.isPaused = false
        update()
        #expect(!hands.isPaused)

        appearance = WalkInteractionAppearance(skin: .brown, clothes: .red)
        update()
        let recolored = try #require(camera.childNode(withName: "visitorCraftingHands", recursively: false))
        #expect(recolored !== hands)
        #expect(recolored.childNodes.first?.geometry?.firstMaterial?.diffuse.contents as? NSColor == .red)
        camera.position.z = 3
        update()
        #expect(recolored.parent == nil)
        camera.position.z = 1
        update()
        #expect(camera.childNode(withName: "visitorCraftingHands", recursively: false) != nil)
        update(false)
        #expect(camera.childNode(withName: "visitorCraftingHands", recursively: false) == nil)
        update()
        snapshot.visitorAction = nil
        update()
        #expect(camera.childNode(withName: "visitorCraftingHands", recursively: false) == nil)
    }

    @MainActor @Test
    func interiorRefreshesReattachMotionAndStopRemovesIt() throws {
        var snapshot = MockWorldSnapshot.make()
        let index = try #require(snapshot.buildings.firstIndex { $0.id == 101 })
        snapshot.buildings[index].type = .woodWorker
        snapshot.isPaused = false
        snapshot.visitorAction = .crafting(.init(buildingID: 101, product: .woodDecoration,
                                                buildingLevel: 1, castleLevel: 1, reservedInputs: []))
        func makeScene() -> (root: SCNNode, camera: SCNNode) {
            let root = SCNNode()
            let bench = SCNNode(geometry: SCNBox(width: 3.2, height: 0.18, length: 1.25, chamferRadius: 0))
            bench.name = "workbench"
            bench.position = SCNVector3(-1, 0.85, -2)
            root.addChildNode(bench)
            let camera = SCNNode()
            camera.position = SCNVector3(-1, 1.58, -0.5)
            root.addChildNode(camera)
            return (root, camera)
        }
        let firstScene = makeScene()
        let presentation = WalkCraftingPresentation()
        let appearance = WalkInteractionAppearance(skin: .brown, clothes: .blue)
        presentation.update(snapshot: snapshot, buildingID: 101, available: true,
                            camera: firstScene.camera, root: firstScene.root, appearance: appearance)
        let firstCamera = firstScene.camera
        let firstHands = try #require(firstCamera.childNode(withName: "visitorCraftingHands", recursively: false))
        let nextScene = makeScene()
        presentation.update(snapshot: snapshot, buildingID: 101, available: true,
                            camera: nextScene.camera, root: nextScene.root, appearance: appearance)
        #expect(firstHands.parent == nil)
        let nextHands = try #require(nextScene.camera.childNode(withName: "visitorCraftingHands", recursively: false))
        snapshot.isPaused = true
        presentation.update(snapshot: snapshot, buildingID: 101, available: true,
                            camera: nextScene.camera, root: nextScene.root, appearance: appearance)
        #expect(nextHands.isPaused)
        snapshot.isPaused = false
        presentation.update(snapshot: snapshot, buildingID: 101, available: true,
                            camera: nextScene.camera, root: nextScene.root, appearance: appearance)
        #expect(!nextHands.isPaused)
        snapshot.visitorAction = nil
        presentation.update(snapshot: snapshot, buildingID: 101, available: true,
                            camera: nextScene.camera, root: nextScene.root, appearance: appearance)
        #expect(nextScene.camera.childNode(withName: "visitorCraftingHands", recursively: false) == nil)
    }

    @MainActor @Test
    func motionRequiresMatchingWorkshopAndActiveAction() throws {
        var snapshot = MockWorldSnapshot.make()
        let index = try #require(snapshot.buildings.firstIndex { $0.id == 101 })
        snapshot.isPaused = false
        let root = SCNNode()
        let bench = SCNNode(geometry: SCNBox(width: 2, height: 1, length: 1, chamferRadius: 0))
        bench.name = "workbench"
        root.addChildNode(bench)
        let camera = SCNNode()
        camera.position.z = 1
        root.addChildNode(camera)
        let presentation = WalkCraftingPresentation()
        let appearance = WalkInteractionAppearance(skin: .brown, clothes: .blue)
        func update() {
            presentation.update(snapshot: snapshot, buildingID: 101, available: true,
                                camera: camera, root: root, appearance: appearance)
        }
        for product in VisitorCraftingProduct.allCases {
            snapshot.buildings[index].type = product.buildingType
            snapshot.visitorAction = .crafting(.init(buildingID: 101, product: product,
                                                    buildingLevel: 1, castleLevel: 1, reservedInputs: []))
            update()
            #expect(camera.childNode(withName: "visitorCraftingHands", recursively: false) != nil)
        }
        snapshot.visitorAction = .crafting(.init(buildingID: 101, product: .stoneDecoration,
                                                buildingLevel: 1, castleLevel: 1, reservedInputs: []))
        snapshot.buildings[index].type = .forge
        update()
        #expect(camera.childNode(withName: "visitorCraftingHands", recursively: false) == nil)
        snapshot.visitorAction = .crafting(.init(buildingID: 105, product: .ironDecoration,
                                                buildingLevel: 1, castleLevel: 1, reservedInputs: []))
        update()
        #expect(camera.childNode(withName: "visitorCraftingHands", recursively: false) == nil)
        snapshot.visitorAction = .crafting(.init(buildingID: 101, product: .ironDecoration,
                                                buildingLevel: 1, castleLevel: 1, reservedInputs: []))
        snapshot.isGameOver = true
        update()
        #expect(camera.childNode(withName: "visitorCraftingHands", recursively: false) == nil)
        snapshot.isGameOver = false
        update()
        presentation.setHidden(true)
        #expect(camera.childNode(withName: "visitorCraftingHands", recursively: false)?.isHidden == true)
        presentation.setHidden(false)
        #expect(camera.childNode(withName: "visitorCraftingHands", recursively: false)?.isHidden == false)
        presentation.remove()
        #expect(camera.childNode(withName: "visitorCraftingHands", recursively: false) == nil)
    }
}
