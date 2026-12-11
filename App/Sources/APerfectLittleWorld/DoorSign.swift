import AppKit
import SceneKit

enum DoorSign {
    enum Destination {
        case exit, outdoorArea, inside
    }

    static func add(to door: SCNNode, destination: Destination, height: Float, z: Float = 0.2) {
        let group = SCNNode()
        group.name = "doorSign"
        group.position = SCNVector3(0, height, z)
        door.addChildNode(group)
        let background = SCNBox(width: 0.82, height: 0.46, length: 0.07, chamferRadius: 0.06)
        background.firstMaterial?.diffuse.contents = Palette.color(destination == .exit ? "#277b56" : "#427a9b")
        background.firstMaterial?.lightingModel = .constant
        group.addChildNode(SCNNode(geometry: background))
        if destination == .outdoorArea {
            let trunk = SCNBox(width: 0.06, height: 0.13, length: 0.02, chamferRadius: 0)
            trunk.firstMaterial?.diffuse.contents = NSColor.white
            trunk.firstMaterial?.lightingModel = .constant
            let trunkNode = SCNNode(geometry: trunk)
            trunkNode.position = SCNVector3(0, -0.13, 0.05)
            group.addChildNode(trunkNode)
            let tree = SCNCone(topRadius: 0, bottomRadius: 0.17, height: 0.3)
            tree.firstMaterial?.diffuse.contents = NSColor.white
            tree.firstMaterial?.lightingModel = .constant
            let treeNode = SCNNode(geometry: tree)
            treeNode.position = SCNVector3(0, 0.035, 0.05)
            group.addChildNode(treeNode)
            return
        }
        let symbol: String
        switch destination {
        case .exit: symbol = "↗"
        case .outdoorArea: return
        case .inside: symbol = "⌂"
        }
        let text = SCNText(string: symbol, extrusionDepth: 0)
        text.font = NSFont.systemFont(ofSize: 1, weight: .bold)
        text.firstMaterial?.diffuse.contents = NSColor.white
        text.firstMaterial?.lightingModel = .constant
        let node = SCNNode(geometry: text)
        let (lower, upper) = node.boundingBox
        let scale = min(0.35 / max(0.01, upper.y - lower.y), 0.68 / max(0.01, upper.x - lower.x))
        node.scale = SCNVector3(scale, scale, scale)
        node.position = SCNVector3(-(lower.x + upper.x) * scale / 2, -(lower.y + upper.y) * scale / 2, 0.05)
        group.addChildNode(node)
    }
}
