// Standalone checks: App has no SwiftPM test target. Compile alongside
// WalkInteraction.swift and the GameCore object files from an isolated build.
import Foundation
import GameCore
import SceneKit

@main
struct WalkInteractionChecks {
    @MainActor static func main() {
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
        precondition(interaction.begin(.animal(401, .cat), snapshot: snapshot, root: root, now: 10))
        precondition(!interaction.begin(.animal(401, .cat), snapshot: snapshot, root: root, now: 10))
        if case .running = interaction.update(snapshot: snapshot, root: root, camera: camera, now: 10.25) {} else {
            preconditionFailure("cat interaction should run")
        }
        precondition(visual.position.y > 0)
        precondition(snapshot.animals.first(where: { $0.id == 401 })?.position?.x == 1)
        if case .finished = interaction.update(snapshot: snapshot, root: root, camera: camera, now: 12) {} else {
            preconditionFailure("interaction should finish after two seconds")
        }
        precondition(visual.position.y == 0 && interaction.target == nil)

        precondition(interaction.begin(.animal(401, .cat), snapshot: snapshot, root: root, now: 20))
        _ = interaction.update(snapshot: snapshot, root: root, camera: camera, now: 20.25)
        snapshot.animals.removeAll { $0.id == 401 }
        if case .cancelled = interaction.update(snapshot: snapshot, root: root, camera: camera, now: 20.5) {} else {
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
        _ = interaction.update(snapshot: snapshot, root: root, camera: camera, now: 22.125)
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
        _ = interaction.update(snapshot: snapshot, root: root, camera: camera, now: 24.5)
        precondition(mouseModel.position.z > 0)
        // Scene replacement must rebind the same snapshot ID and restore the old pose.
        let replacement = SCNNode()
        let replacementMouse = SCNNode()
        replacementMouse.name = "animalID:402"
        let replacementModel = SCNNode()
        replacementModel.name = "animalVisual"
        replacementMouse.addChildNode(replacementModel)
        replacement.addChildNode(replacementMouse)
        _ = interaction.update(snapshot: snapshot, root: replacement, camera: camera, now: 24.75)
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
        _ = interaction.update(snapshot: snapshot, root: root, camera: camera, now: 26.5)
        precondition(wildlifeModel.position.z > 0)
        precondition(snapshot.gatherables.first(where: { $0.id == 504 })?.position.x == -9)
        snapshot.isGameOver = true
        if case .cancelled = interaction.update(snapshot: snapshot, root: root, camera: camera, now: 26.75) {} else {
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
        _ = interaction.update(snapshot: snapshot, root: root, camera: camera, now: 30.25)
        precondition(swing.eulerAngles.x != 0)
        precondition(camera.childNode(withName: "walkInteractionHands", recursively: false) != nil)
        interaction.cancel()
        precondition(swing.eulerAngles.x == 0)
        precondition(camera.childNode(withName: "walkInteractionHands", recursively: false) == nil)
        let slide = SCNNode()
        slide.name = "walkPlayground:slide:105"
        yard.addChildNode(slide)
        precondition(interaction.begin(.slide(105), snapshot: snapshot, root: root, now: 35))
        _ = interaction.update(snapshot: snapshot, root: root, camera: camera, now: 35.5)
        precondition(camera.childNode(withName: "walkInteractionHands", recursively: false)?.position.y ?? 0 < 0)
        interaction.cancel()
        snapshot.isPaused = false
        precondition(!interaction.begin(.swing(105), snapshot: snapshot, root: root, now: 40))
        print("Walk interaction checks passed")
    }
}
