// Standalone checks outside the App SwiftPM test target. Compile alongside
// WalkInteraction.swift and the GameCore object files from an isolated build.
import Foundation
import AppKit
import GameCore
import SceneKit

@main
struct WalkInteractionChecks {
    @MainActor static func main() {
        func matches(_ node: SCNNode, _ expected: NSColor) -> Bool {
            guard let actual = (node.geometry?.firstMaterial?.diffuse.contents as? NSColor)?
                .usingColorSpace(.deviceRGB), let expected = expected.usingColorSpace(.deviceRGB) else { return false }
            return abs(actual.redComponent - expected.redComponent) < 0.01 &&
                abs(actual.greenComponent - expected.greenComponent) < 0.01 &&
                abs(actual.blueComponent - expected.blueComponent) < 0.01
        }
        var snapshot = MockWorldSnapshot.make()
        snapshot.isPaused = true
        let root = SCNNode()
        let camera = SCNNode()
        camera.position = SCNVector3(0, 0.3, -1)
        root.addChildNode(camera)
        let cat = SCNNode()
        cat.name = "animalID:401"
        let visual = SCNNode()
        visual.name = "animalVisual"
        cat.addChildNode(visual)
        root.addChildNode(cat)

        let interaction = WalkInteraction()
        let appearance = WalkInteractionAppearance(skin: .brown, clothes: .blue)
        let gathering = WalkGathering()
        for object in snapshot.gatherables where object.kind != .wildAnimal {
            gathering.begin(object, now: 100)
            precondition(!gathering.animate(camera: camera, appearance: appearance, now: 114.999))
            precondition(camera.childNode(withName: "visitorGatheringTool", recursively: false) != nil)
            precondition(gathering.animate(camera: camera, appearance: appearance, now: 115))
            gathering.cancel()
            precondition(gathering.object == nil)
            precondition(camera.childNode(withName: "visitorGatheringTool", recursively: false) == nil)
        }
        gathering.begin(snapshot.gatherables[0], now: 200)
        precondition(!gathering.animate(camera: camera, appearance: appearance, now: 201))
        gathering.cancel()
        precondition(!gathering.animate(camera: camera, appearance: appearance, now: 220))
        precondition(interaction.begin(.animal(401, .cat), snapshot: snapshot, root: root, now: 10))
        precondition(!interaction.begin(.animal(401, .cat), snapshot: snapshot, root: root, now: 10))
        if case .running = interaction.update(snapshot: snapshot, root: root, camera: camera, appearance: appearance, now: 10.25) {} else {
            preconditionFailure("cat interaction should run")
        }
        precondition(visual.position.y > 0)
        precondition(snapshot.animals.first(where: { $0.id == 401 })?.position?.x == 1)
        if case .finished = interaction.update(snapshot: snapshot, root: root, camera: camera, appearance: appearance, now: 12) {} else {
            preconditionFailure("interaction should finish after two seconds")
        }
        precondition(visual.position.y == 0 && interaction.target == nil)

        precondition(interaction.begin(.animal(401, .cat), snapshot: snapshot, root: root, now: 20))
        _ = interaction.update(snapshot: snapshot, root: root, camera: camera, appearance: appearance, now: 20.25)
        snapshot.animals.removeAll { $0.id == 401 }
        if case .cancelled = interaction.update(snapshot: snapshot, root: root, camera: camera, appearance: appearance, now: 20.5) {} else {
            preconditionFailure("removed snapshot target must cancel")
        }
        precondition(visual.position.y == 0 && interaction.target == nil)

        let bird = SCNNode()
        bird.name = "animalID:302"
        let birdModel = SCNNode()
        birdModel.name = "animalVisual"
        for _ in 0..<2 {
            let wing = SCNNode()
            wing.name = "birdWing"
            birdModel.addChildNode(wing)
        }
        bird.addChildNode(birdModel)
        root.addChildNode(bird)
        precondition(interaction.begin(.animal(302, .rooster), snapshot: snapshot, root: root, now: 22))
        _ = interaction.update(snapshot: snapshot, root: root, camera: camera, appearance: appearance, now: 22.125)
        precondition(birdModel.childNodes.allSatisfy { $0.eulerAngles.z != 0 })
        interaction.cancel()
        precondition(birdModel.childNodes.allSatisfy { $0.eulerAngles.z == 0 })

        let mouse = SCNNode()
        mouse.name = "animalID:402"
        let mouseModel = SCNNode()
        mouseModel.name = "animalVisual"
        mouse.addChildNode(mouseModel)
        root.addChildNode(mouse)
        precondition(interaction.begin(.animal(402, .mouse), snapshot: snapshot, root: root, now: 24))
        _ = interaction.update(snapshot: snapshot, root: root, camera: camera, appearance: appearance, now: 24.5)
        precondition(mouseModel.position.z > 0)
        // Scene replacement must rebind the same snapshot ID and restore the old pose.
        let replacement = SCNNode()
        let replacementMouse = SCNNode()
        replacementMouse.name = "animalID:402"
        let replacementModel = SCNNode()
        replacementModel.name = "animalVisual"
        replacementMouse.addChildNode(replacementModel)
        replacement.addChildNode(replacementMouse)
        _ = interaction.update(snapshot: snapshot, root: replacement, camera: camera, appearance: appearance, now: 24.75)
        precondition(mouseModel.position.z == 0 && replacementModel.position.z > 0)
        interaction.cancel()
        precondition(replacementModel.position.z == 0)

        let wildlife = SCNNode()
        wildlife.name = "gatherableID:504"
        let wildlifeModel = SCNNode()
        wildlifeModel.name = "gatherableKind:wildAnimal"
        wildlife.addChildNode(wildlifeModel)
        root.addChildNode(wildlife)
        precondition(!interaction.begin(.wildlife(501), snapshot: snapshot, root: root, now: 26))
        precondition(interaction.begin(.wildlife(504), snapshot: snapshot, root: root, now: 26))
        _ = interaction.update(snapshot: snapshot, root: root, camera: camera, appearance: appearance, now: 26.5)
        precondition(wildlifeModel.position.z > 0)
        precondition(snapshot.gatherables.first(where: { $0.id == 504 })?.position.x == -9)
        snapshot.isGameOver = true
        if case .cancelled = interaction.update(snapshot: snapshot, root: root, camera: camera, appearance: appearance, now: 26.75) {} else {
            preconditionFailure("game over must cancel")
        }
        precondition(wildlifeModel.position.z == 0)
        snapshot.isGameOver = false

        let yard = SCNNode()
        yard.name = "schoolPlayground"
        let swing = SCNNode()
        swing.name = "walkPlayground:swing:105"
        yard.addChildNode(swing)
        root.addChildNode(yard)
        precondition(interaction.begin(.swing(105), snapshot: snapshot, root: root, now: 30))
        _ = interaction.update(snapshot: snapshot, root: root, camera: camera, appearance: appearance, now: 30.25)
        precondition(swing.eulerAngles.x != 0)
        guard let hands = camera.childNode(withName: "walkInteractionHands", recursively: false) else {
            preconditionFailure("visitor hands should be visible")
        }
        let handNodes = hands.childNodes.filter { $0.name == "visitorHand" }
        let sleeves = hands.childNodes.filter { $0.name == "visitorSleeve" }
        precondition(handNodes.count == 2 && sleeves.count == 2)
        precondition(handNodes.allSatisfy { matches($0, .brown) })
        precondition(sleeves.allSatisfy { matches($0, .blue) })
        let updatedAppearance = WalkInteractionAppearance(skin: .black, clothes: .red)
        _ = interaction.update(snapshot: snapshot, root: root, camera: camera, appearance: updatedAppearance, now: 30.3)
        precondition(handNodes.allSatisfy { matches($0, .black) })
        precondition(sleeves.allSatisfy { matches($0, .red) })
        interaction.cancel()
        precondition(swing.eulerAngles.x == 0)
        precondition(camera.childNode(withName: "walkInteractionHands", recursively: false) == nil)
        let slide = SCNNode()
        slide.name = "walkPlayground:slide:105"
        yard.addChildNode(slide)
        precondition(interaction.begin(.slide(105), snapshot: snapshot, root: root, now: 35))
        _ = interaction.update(snapshot: snapshot, root: root, camera: camera, appearance: appearance, now: 35.5)
        precondition(camera.childNode(withName: "walkInteractionHands", recursively: false)?.position.y ?? 0 < 0)
        interaction.cancel()

        let yardSwing = SCNNode()
        yardSwing.name = "walkYard:swing:105"
        let movingSwing = SCNNode()
        movingSwing.name = "yardSwingMoving"
        yardSwing.addChildNode(movingSwing)
        root.addChildNode(yardSwing)
        precondition(interaction.begin(.yardSwing(105), snapshot: snapshot, root: root, now: 36))
        _ = interaction.update(snapshot: snapshot, root: root, camera: camera, appearance: appearance, now: 36.25)
        precondition(movingSwing.eulerAngles.x != 0 && yardSwing.eulerAngles.x == 0)
        interaction.cancel()
        precondition(movingSwing.eulerAngles.x == 0)

        let yardSlide = SCNNode()
        yardSlide.name = "walkYard:slide:105"
        root.addChildNode(yardSlide)
        precondition(interaction.begin(.yardSlide(105), snapshot: snapshot, root: root, now: 37))
        _ = interaction.update(snapshot: snapshot, root: root, camera: camera, appearance: appearance, now: 37.5)
        precondition(camera.childNode(withName: "walkInteractionHands", recursively: false) != nil)
        interaction.cancel()

        let seesaw = SCNNode()
        seesaw.name = "walkYard:seesaw:105"
        seesaw.eulerAngles.z = 0.15
        root.addChildNode(seesaw)
        precondition(interaction.begin(.yardSeesaw(105), snapshot: snapshot, root: root, now: 38))
        _ = interaction.update(snapshot: snapshot, root: root, camera: camera, appearance: appearance, now: 38.25)
        precondition(abs(seesaw.eulerAngles.z - 0.15) > 0.01)
        interaction.cancel()
        precondition(abs(seesaw.eulerAngles.z - 0.15) < 0.001)
        precondition(!interaction.begin(.yardSeesaw(999), snapshot: snapshot, root: root, now: 39))

        // Exercise SceneKit's actual hit and presentation tree: the game pauses
        // the scene before starting this interaction.
        let scene = SCNScene()
        let sceneRoot = scene.rootNode
        let sceneCamera = SCNNode()
        sceneCamera.camera = SCNCamera()
        sceneCamera.position = SCNVector3(0, 0.23, 1)
        sceneRoot.addChildNode(sceneCamera)
        let marker = SCNNode()
        marker.name = "gatherableID:504"
        let model = SCNNode()
        model.name = "gatherableKind:wildAnimal"
        let body = SCNNode(geometry: SCNSphere(radius: 0.16))
        body.position.y = 0.23
        model.addChildNode(body)
        marker.addChildNode(model)
        sceneRoot.addChildNode(marker)
        let renderer = SCNRenderer(device: nil, options: nil)
        renderer.scene = scene
        renderer.pointOfView = sceneCamera
        let from = SCNVector3(0, 0.23, 1)
        let to = SCNVector3(0, 0.23, -1)
        guard let hit = sceneRoot.hitTestWithSegment(from: from, to: to, options: nil).first else {
            preconditionFailure("wildlife mesh should be hittable")
        }
        precondition(WalkInteraction.target(for: hit, snapshot: snapshot, root: sceneRoot,
                                            visitorPosition: from) == .wildlife(504))
        scene.isPaused = true
        _ = renderer.snapshot(atTime: 0, with: CGSize(width: 64, height: 64), antialiasingMode: .none)
        precondition(interaction.begin(.wildlife(504), snapshot: snapshot, root: sceneRoot, now: 41))
        _ = interaction.update(snapshot: snapshot, root: sceneRoot, camera: sceneCamera,
                               appearance: appearance, now: 41.5)
        _ = renderer.snapshot(atTime: 1, with: CGSize(width: 64, height: 64), antialiasingMode: .none)
        precondition(model.presentation.position.z < -0.1, "paused scene must display the fleeing pose")
        interaction.cancel()
        snapshot.isPaused = false
        precondition(!interaction.begin(.swing(105), snapshot: snapshot, root: root, now: 40))

        // Exercise the actual interior meshes and first hit, not just animation
        // resolution on synthetic, unrendered nodes.
        func render(_ scene: SCNScene) {
            let renderer = SCNRenderer(device: nil, options: nil)
            renderer.scene = scene
            renderer.pointOfView = scene.rootNode.childNode(withName: "mapCamera", recursively: false)
            _ = renderer.snapshot(atTime: 0, with: CGSize(width: 64, height: 64), antialiasingMode: .none)
        }
        func selectedAncestor(_ node: SCNNode) -> String? {
            var current: SCNNode? = node
            while let next = current {
                if let name = next.name, name.hasPrefix("select:") { return name }
                current = next.parent
            }
            return nil
        }
        for style in [VisualStyle.lowPoly, .realistic, .cartoon] {
            var farmSnapshot = MockWorldSnapshot.make()
            let farmIndex = farmSnapshot.buildings.firstIndex { $0.id == 106 }!
            farmSnapshot.buildings[farmIndex].type = .farmAnimals
            let pasture = WorkplaceInteriorBuilder(snapshot: farmSnapshot, id: 106, barn: false, style: style).build()
            precondition(pasture.rootNode.childNode(withName: "select:exit", recursively: false) == nil)
            WalkPastureExit.add(to: pasture, style: style, weather: farmSnapshot.season.weather)
            render(pasture)
            let gateHits = pasture.rootNode.hitTestWithSegment(from: SCNVector3(0, 0.65, 2),
                                                               to: SCNVector3(0, 0.65, 3.6), options: nil)
            precondition(gateHits.first.flatMap { selectedAncestor($0.node) } == "select:exit",
                         "the first visible pasture gate hit must select the exit")
            precondition(!WalkInteriorBounds.obstacles(in: pasture.rootNode).contains {
                $0.contains(x: 0, z: 2, radius: 0.14)
            }, "the gate must be approachable")

            var schoolSnapshot = MockWorldSnapshot.make()
            schoolSnapshot.school?.playgroundIDs = []
            let yardView = WalkBuildingSceneView()
            yardView.apply(snapshot: schoolSnapshot, buildingID: 105, isHouse: false, isSchool: true,
                           floor: -1, barn: false, style: style, fieldOfView: 60, inputEnabled: true,
                           dutch: true, classroomTitle: { $0 }, commandVersion: 0, command: .forward)
            guard let schoolYard = yardView.scene else { preconditionFailure("schoolyard scene missing") }
            render(schoolYard)
            let doorHits = schoolYard.rootNode.hitTestWithSegment(from: SCNVector3(0, 1.2, -2.5),
                                                                   to: SCNVector3(0, 1.2, -4), options: nil)
            precondition(doorHits.first.flatMap { selectedAncestor($0.node) } == "select:floor:0",
                         "schoolyard return door should be the first hit")

            let from = SCNVector3(0, 0.3, 1)
            let supportHits = schoolYard.rootNode.hitTestWithSegment(from: from, to: SCNVector3(0, 0.3, 0), options: nil)
            guard let supportHit = supportHits.first else { preconditionFailure("seesaw support should be visible") }
            precondition(WalkBuildingSceneView.yardTarget(for: supportHit, snapshot: schoolSnapshot,
                root: schoolYard.rootNode, visitorPosition: from, buildingID: 105) == .yardSeesaw(105))
            precondition(WalkBuildingSceneView.yardTarget(for: supportHit, snapshot: schoolSnapshot,
                root: schoolYard.rootNode, visitorPosition: SCNVector3(0, 0.3, 3), buildingID: 105) == nil)
            schoolSnapshot.isGameOver = true
            precondition(WalkBuildingSceneView.yardTarget(for: supportHit, snapshot: schoolSnapshot,
                root: schoolYard.rootNode, visitorPosition: from, buildingID: 105) == nil)
        }
        print("Walk interaction checks passed")
    }
}
