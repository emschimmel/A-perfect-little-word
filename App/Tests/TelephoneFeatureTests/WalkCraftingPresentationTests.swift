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
        let view = WalkBuildingSceneView()
        func apply(style: VisualStyle = .lowPoly) {
            view.apply(snapshot: snapshot, buildingID: 101, isHouse: false, isSchool: false,
                       floor: 0, barn: false, style: style, fieldOfView: 60,
                       inputEnabled: true, language: .en, classroomTitle: { $0 },
                       commandVersion: 0, command: .forward, jumpVersion: 0)
        }
        apply()
        let firstCamera = try #require(view.pointOfView)
        firstCamera.position = SCNVector3(-1, 1.58, -0.5)
        apply()
        let firstHands = try #require(firstCamera.childNode(withName: "visitorCraftingHands", recursively: false))
        apply(style: .cartoon)
        let nextCamera = try #require(view.pointOfView)
        #expect(firstHands.parent == nil)
        nextCamera.position = SCNVector3(-1, 1.58, -0.5)
        apply(style: .cartoon)
        #expect(nextCamera.childNode(withName: "visitorCraftingHands", recursively: false) != nil)
        snapshot.isPaused = true
        apply(style: .cartoon)
        #expect(nextCamera.childNode(withName: "visitorCraftingHands", recursively: false)?.isPaused == true)
        snapshot.isPaused = false
        apply(style: .cartoon)
        #expect(nextCamera.childNode(withName: "visitorCraftingHands", recursively: false)?.isPaused == false)
        snapshot.visitorAction = nil
        apply(style: .cartoon)
        #expect(nextCamera.childNode(withName: "visitorCraftingHands", recursively: false) == nil)
        view.finishCraftingPresentation()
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
