import AppKit
import GameCore
import SceneKit

/// Walk-only surroundings: keep the yard bounded without rendering a second map.
enum WalkSchoolPlayground {
    static func addSurroundings(to scene: SCNScene, snapshot: WorldSnapshot, style: VisualStyle) {
        let surroundings = SCNScene()
        let root = surroundings.rootNode

        func box(_ name: String, _ width: CGFloat, _ height: CGFloat, _ length: CGFloat,
                 _ x: Float, _ y: Float, _ z: Float, color: NSColor) {
            let node = SCNNode(geometry: SCNBox(width: width, height: height, length: length,
                                                chamferRadius: name == "terrain" ? 0 : 0.02))
            node.name = name
            node.position = SCNVector3(x, y, z)
            node.geometry?.firstMaterial?.diffuse.contents = color
            root.addChildNode(node)
        }

        // The yard slab ends at its fence. A single, low terrain slab fills
        // the view out to the walk camera's far plane without z-fighting.
        box("terrain", 240, 0.06, 240, 0, -0.34, 0, color: Palette.ground(snapshot.season))

        let posts = Palette.color("#8a6546")
        let rails = Palette.color("#b48b60")
        for x: Float in [-5.7, 5.7] {
            for z: Float in [-3.6, -2.1, -0.6, 0.9, 2.4, 3.75] {
                box("schoolFencePost", 0.14, 1.15, 0.14, x, 0.575, z, color: posts)
            }
            for y: Float in [0.35, 0.85] {
                box("schoolFenceRail", 0.12, 0.12, 7.35, x, y, 0.075, color: rails)
            }
        }
        for x: Float in [-4.25, -2.8, -1.4, 0, 1.4, 2.8, 4.25] {
            box("schoolFencePost", 0.14, 1.15, 0.14, x, 0.575, 3.75, color: posts)
        }
        for y: Float in [0.35, 0.85] {
            box("schoolFenceRail", 11.4, 0.12, 0.12, 0, y, 3.75, color: rails)
        }

        Palette.apply(style: style, weather: snapshot.season.weather, to: surroundings)
        for node in root.childNodes {
            node.removeFromParentNode()
            scene.rootNode.addChildNode(node)
        }
    }
}
