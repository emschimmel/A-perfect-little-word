import GameCore
import SceneKit
import SwiftUI

/// A call portrait, not a claim about a residents room or simulated position.
struct TelephoneIndoorPortrait: View {
    let worker: WorkerView

    var body: some View {
        InteriorSceneContainer(key: "telephonePortrait:\(worker.id):\(worker.sex.rawValue):\(worker.isTanned)",
                               resetVersion: 0, build: { Self.makeScene(for: worker) }, onSelect: { _ in })
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .accessibilityLabel(worker.name)
    }

    static func makeScene(for worker: WorkerView) -> SCNScene {
        let scene = SCNScene()
        scene.background.contents = Palette.color("#e9e1d3")
        let figure = SCNNode()
        scene.rootNode.addChildNode(figure)
        func part(_ geometry: SCNGeometry, _ color: String, _ position: SCNVector3) {
            geometry.firstMaterial?.diffuse.contents = Palette.color(color)
            let node = SCNNode(geometry: geometry)
            node.position = position
            figure.addChildNode(node)
        }
        let skin = worker.isTanned ? "#c98e65" : "#f2c9a2"
        part(SCNCylinder(radius: 0.2, height: 0.55), worker.sex == .female ? "#cb7595" : "#5c88b8", SCNVector3(0, 0.28, 0))
        part(SCNSphere(radius: 0.19), skin, SCNVector3(0, 0.74, 0))
        part(SCNCapsule(capRadius: 0.065, height: 0.34), skin, SCNVector3(-0.23, 0.37, 0))
        if let pose = TelephonePhonePresentation.install(on: figure, worker: worker) {
            pose.runAction(.repeatForever(.sequence([
                .rotateTo(x: 0, y: 0, z: 0.06, duration: 0.65),
                .rotateTo(x: 0, y: 0, z: -0.06, duration: 1.3),
                .rotateTo(x: 0, y: 0, z: 0, duration: 0.65)
            ])))
        }
        let light = SCNLight(); light.type = .ambient; light.intensity = 1000
        let lightNode = SCNNode(); lightNode.light = light; scene.rootNode.addChildNode(lightNode)
        let camera = SCNCamera(); camera.usesOrthographicProjection = true; camera.orthographicScale = 0.68
        let cameraNode = SCNNode(); cameraNode.name = "mapCamera"; cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 0.6, 3); cameraNode.look(at: SCNVector3(0, 0.6, 0))
        scene.rootNode.addChildNode(cameraNode)
        return scene
    }
}
