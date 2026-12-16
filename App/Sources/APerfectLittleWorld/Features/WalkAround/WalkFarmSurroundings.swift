import AppKit
import GameCore
import SceneKit

enum WalkFarmSurroundings {
    static func add(to scene: SCNScene, snapshot: WorldSnapshot, style: VisualStyle, field: Bool) {
        let surroundings = SCNScene()
        let root = surroundings.rootNode

        func box(_ name: String, _ width: CGFloat, _ height: CGFloat, _ length: CGFloat,
                 _ x: Float, _ y: Float, _ z: Float, _ color: NSColor) {
            let node = SCNNode(geometry: SCNBox(width: width, height: height, length: length,
                                                chamferRadius: name == "farmSurroundingGround" ? 0 : 0.02))
            node.name = name
            node.position = SCNVector3(x, y, z)
            node.geometry?.firstMaterial?.diffuse.contents = color
            root.addChildNode(node)
        }

        box("farmSurroundingGround", 240, 0.06, 240, 0, -0.34, 0, Palette.ground(snapshot.season))
        if field {
            let rail = Palette.color("#b38c5d")
            let post = Palette.color("#9d784f")
            for x: Float in [-5.9, 5.9] {
                for y: Float in [0.42, 0.86] {
                    box("fieldFenceRail", 0.12, 0.12, 7.15, x, y, -0.275, rail)
                }
                for z: Float in [-3.85, -1.65, 0, 1.65, 3.3] {
                    box("fieldFencePost", 0.16, 1.15, 0.16, x, 0.575, z, post)
                }
            }
            for y: Float in [0.42, 0.86] {
                box("fieldFenceRail", 11.8, 0.12, 0.12, 0, y, -3.85, rail)
                for x: Float in [-3.3, 3.3] {
                    box("fieldFenceRail", 5.2, 0.12, 0.12, x, y, 3.3, rail)
                }
            }
            for x: Float in [-3.5, -1.5, 1.5, 3.5] {
                for z: Float in [-3.85, 3.3] {
                    box("fieldFencePost", 0.16, 1.15, 0.16, x, 0.575, z, post)
                }
            }
        }
        Palette.apply(style: style, weather: snapshot.season.weather, to: surroundings)
        for node in root.childNodes {
            node.removeFromParentNode()
            scene.rootNode.addChildNode(node)
        }
        if field { WalkPastureExit.add(to: scene, style: style, weather: snapshot.season.weather) }
    }
}
