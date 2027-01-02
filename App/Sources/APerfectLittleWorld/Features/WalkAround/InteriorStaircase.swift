import AppKit
import SceneKit

enum InteriorStaircase {
    @discardableResult
    static func add(to root: SCNNode, name: String, x: Float, up: Bool) -> SCNNode {
        let group = SCNNode()
        group.name = name
        group.position = SCNVector3(x, 0, 3.2)
        group.scale.z = 0.65
        root.addChildNode(group)

        let clickTarget = SCNNode(geometry: SCNPlane(width: 1.35, height: 1.8))
        clickTarget.name = name.hasPrefix("select:") ? name : "select:\(name)"
        clickTarget.position = SCNVector3(0, 0.9, -0.25)
        clickTarget.geometry?.firstMaterial?.diffuse.contents = NSColor.clear
        clickTarget.geometry?.firstMaterial?.transparency = 0.001
        clickTarget.geometry?.firstMaterial?.isDoubleSided = true
        clickTarget.geometry?.firstMaterial?.writesToDepthBuffer = false
        group.addChildNode(clickTarget)

        func box(_ name: String, _ width: CGFloat, _ height: CGFloat, _ depth: CGFloat,
                 _ x: Float, _ y: Float, _ z: Float, _ color: String) {
            let node = SCNNode(geometry: SCNBox(width: width, height: height, length: depth, chamferRadius: 0.04))
            node.name = name
            node.position = SCNVector3(x, y, z)
            node.geometry?.firstMaterial?.diffuse.contents = Palette.color(color)
            group.addChildNode(node)
        }
        box("stairWell", 1.65, 0.05, 2.15, 0, 0.03, 0, up ? "#b89468" : "#78664f")
        for i in 0..<5 {
            let height = CGFloat(up ? i + 1 : 5 - i) * 0.12
            box("stair", 1.35, height, 0.38, 0, Float(height / 2) + 0.05,
                0.75 - Float(i) * 0.37, up ? "#d2ad71" : "#c3a077")
        }
        for dx: Float in [-0.75, 0.75] {
            for dz: Float in [-0.85, 0.85] {
                box("stairPost", 0.1, 0.95, 0.1, dx, 0.48, dz, "#ad865b")
            }
            box("rail", 0.1, 0.1, 1.8, dx, 0.9, 0, "#e4c47d")
        }
        let arrow = SCNText(string: up ? "↑" : "↓", extrusionDepth: 0)
        arrow.font = .systemFont(ofSize: 24, weight: .bold)
        arrow.firstMaterial?.diffuse.contents = Palette.color("#fff7dd")
        arrow.firstMaterial?.lightingModel = .constant
        let glyph = SCNNode(geometry: arrow)
        glyph.name = "stairDirection"
        glyph.scale = SCNVector3(0.025, 0.025, 0.025)
        glyph.position = SCNVector3(-0.2, 1, 0.8)
        group.addChildNode(glyph)
        return group
    }

    static func orientForWalk(_ group: SCNNode, in root: SCNNode, z: CGFloat,
                              descending: Bool, side: CGFloat = 1) {
        group.position = SCNVector3(side * 5.1, descending ? -0.65 : 0, z)
        group.scale.x = 0.48
        group.eulerAngles.y = side * .pi / 2
        for step in group.childNodes where step.name == "stair" {
            step.position.z = -step.position.z
        }
        if descending {
            cutOpening(in: root, z: z, side: side)
            for rail in group.childNodes where rail.name == "rail" || rail.name == "stairPost" {
                rail.position.y += 0.65
            }
        }
        if let direction = group.childNode(withName: "stairDirection", recursively: false) {
            direction.removeFromParentNode()
            direction.scale = SCNVector3(0.014, 0.014, 0.014)
            direction.position = SCNVector3(side * 5.86, 1.45, z + 0.12)
            direction.eulerAngles.y = -side * .pi / 2
            if group.name?.hasPrefix("hotel:") == true { direction.name = group.name }
            root.addChildNode(direction)
        }
        if let target = group.childNodes.first(where: { $0.geometry is SCNPlane }),
           let plane = target.geometry as? SCNPlane {
            plane.height = 2.8
            target.position.y = descending ? 2.05 : 1.4
            for outline in target.childNodes where outline.renderingOrder == -1 {
                outline.removeFromParentNode()
            }
        }
    }

    private static func cutOpening(in root: SCNNode, z: CGFloat, side: CGFloat) {
        guard let floor = root.childNode(withName: "floor", recursively: false),
              let geometry = floor.geometry as? SCNBox else { return }
        let minX = floor.position.x - geometry.width / 2, maxX = floor.position.x + geometry.width / 2
        let minZ = floor.position.z - geometry.length / 2, maxZ = floor.position.z + geometry.length / 2
        let left: CGFloat = side > 0 ? 4.4 : -5.8
        let right: CGFloat = side > 0 ? 5.8 : -4.4
        let near = z - 0.4, far = z + 0.4
        let pieces: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
            ((minX + left) / 2, floor.position.z, left - minX, geometry.length),
            ((right + maxX) / 2, floor.position.z, maxX - right, geometry.length),
            ((left + right) / 2, (minZ + near) / 2, right - left, near - minZ),
            ((left + right) / 2, (far + maxZ) / 2, right - left, maxZ - far)
        ]
        for (x, z, width, length) in pieces {
            guard width > 0, length > 0, let shape = geometry.copy() as? SCNBox else { continue }
            shape.width = width
            shape.length = length
            let segment = SCNNode(geometry: shape)
            segment.name = "floor"
            segment.position = SCNVector3(x, floor.position.y, z)
            root.addChildNode(segment)
        }
        let depth: CGFloat = 2
        let lining: [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (left, (near + far) / 2, 0.08, far - near, depth),
            (right, (near + far) / 2, 0.08, far - near, depth),
            ((left + right) / 2, near, right - left, 0.08, depth),
            ((left + right) / 2, far, right - left, 0.08, depth),
            ((left + right) / 2, (near + far) / 2, right - left, far - near, 0.08)
        ]
        for (x, z, width, length, height) in lining {
            guard let shape = geometry.copy() as? SCNBox else { continue }
            shape.width = width
            shape.length = length
            shape.height = height
            let segment = SCNNode(geometry: shape)
            segment.name = "stairwellLining"
            let top = floor.position.y + geometry.height / 2
            segment.position = SCNVector3(x, height == depth ? top - depth / 2 : top - depth - height / 2, z)
            root.addChildNode(segment)
        }
        floor.removeFromParentNode()
    }
}
