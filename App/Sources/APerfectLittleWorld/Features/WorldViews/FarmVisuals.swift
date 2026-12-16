import SceneKit
import GameCore

enum FarmVisuals {
    static func crop(_ type: FarmType, scale: Float) -> SCNNode {
        let group = SCNNode()
        group.name = "crop:\(type.rawValue)"
        group.scale = SCNVector3(scale, scale, scale)
        switch type {
        case .grain:
            for x: Float in [-0.16, 0, 0.16] {
                box(group, 0.045, 0.55, 0.045, x, 0.28, 0, "#71984b")
                oval(group, 0.09, 0.2, 0.09, x, 0.57, 0, "#e4c15c")
            }
        case .corn:
            box(group, 0.07, 0.68, 0.07, 0, 0.34, 0, "#5e993f")
            oval(group, 0.11, 0.24, 0.1, 0.09, 0.43, 0, "#e8c94e")
            let leaf = oval(group, 0.22, 0.07, 0.08, -0.13, 0.35, 0, "#78ae4f")
            leaf.eulerAngles.z = -0.4
        case .potatoes:
            for (x, z): (Float, Float) in [(-0.15, 0), (0.15, 0), (0, 0.15), (0, -0.15)] {
                oval(group, 0.2, 0.13, 0.14, x, 0.15, z, "#609e4b")
            }
        default: break
        }
        return group
    }

    static func animal(_ type: FarmType, scale: Float) -> SCNNode {
        let group = SCNNode()
        group.name = "farmAnimal:\(type.rawValue)"
        group.scale = SCNVector3(scale, scale, scale)
        let color: String
        switch type {
        case .cows: color = "#f3eee1"
        case .pigs: color = "#e9a6a4"
        case .goats: color = "#d9c8a9"
        case .sheep: color = "#ece6d8"
        case .chickens: color = "#f5ead6"
        default: return group
        }
        let head = SCNNode()
        head.name = "farmAnimalHead"
        group.addChildNode(head)
        if type == .chickens {
            oval(group, 0.32, 0.28, 0.4, 0, 0.36, 0, color)
            oval(head, 0.18, 0.18, 0.18, 0, 0.58, 0.28, color)
            box(head, 0.1, 0.08, 0.13, 0, 0.56, 0.46, "#e7a440")
            for z: Float in [0.2, 0.3, 0.4] {
                oval(head, 0.07, 0.1, 0.07, 0, 0.76, z, "#d94c41")
            }
            oval(head, 0.07, 0.12, 0.06, 0, 0.48, 0.43, "#d94c41")
            for x: Float in [-0.14, 0.14] {
                oval(head, 0.035, 0.035, 0.035, x, 0.62, 0.4, "#302a27")
                oval(group, 0.08, 0.18, 0.25, x * 2, 0.38, -0.02, "#e1cdb1")
                box(group, 0.06, 0.2, 0.06, x, 0.1, 0, "#d99b42")
                box(group, 0.12, 0.04, 0.16, x, 0.03, 0.06, "#d99b42")
            }
            let tail = oval(group, 0.18, 0.24, 0.12, 0, 0.54, -0.35, "#e1cdb1")
            tail.eulerAngles.x = -0.4
        } else {
            oval(group, 0.5, 0.4, 0.7, 0, 0.55, 0, color)
            oval(head, 0.24, 0.24, 0.25, 0, 0.65, 0.43, color)
            for x: Float in [-0.25, 0.25] {
                for z: Float in [-0.38, 0.3] {
                    box(group, 0.13, 0.38, 0.13, x, 0.2, z, type == .sheep ? "#806c5d" : color)
                    box(group, 0.15, 0.08, 0.17, x, 0.04, z + 0.02, type == .pigs ? "#bd7c78" : "#6f6055")
                }
                let ear = oval(head, 0.16, 0.09, 0.12, x * 1.15, 0.78, 0.4, color)
                ear.eulerAngles.z = x < 0 ? 0.3 : -0.3
                oval(head, 0.035, 0.04, 0.035, x * 0.57, 0.7, 0.64, "#332b27")
                if type == .cows || type == .goats {
                    let horn = box(head, 0.07, 0.18, 0.07, x * 0.65, 0.88, 0.41, "#bba98b")
                    horn.eulerAngles.z = x < 0 ? 0.3 : -0.3
                }
            }
            let tail = box(group, 0.07, 0.32, 0.07, 0, 0.48, -0.7, color)
            tail.eulerAngles.x = -0.35
            if type == .pigs {
                oval(head, 0.18, 0.12, 0.08, 0, 0.61, 0.68, "#d47f80")
                for x: Float in [-0.07, 0.07] {
                    oval(head, 0.025, 0.035, 0.02, x, 0.62, 0.755, "#9d5c5d")
                }
            } else if type == .cows {
                for side: Float in [-1, 1] {
                    oval(group, 0.08, 0.18, 0.24, side * 0.47, 0.66, -0.12, "#554a43")
                    oval(group, 0.07, 0.12, 0.16, side * 0.45, 0.43, 0.3, "#554a43")
                }
                oval(head, 0.19, 0.12, 0.08, 0, 0.58, 0.67, "#d69d9d")
                oval(group, 0.22, 0.14, 0.22, 0, 0.23, -0.12, "#d69d9d")
            } else if type == .goats {
                oval(head, 0.08, 0.16, 0.08, 0, 0.42, 0.59, "#b8a484")
                oval(head, 0.15, 0.09, 0.08, 0, 0.58, 0.66, "#b8a484")
            } else if type == .sheep {
                for x: Float in [-0.3, 0, 0.3] {
                    for z: Float in [-0.35, 0, 0.35] {
                        oval(group, 0.2, 0.18, 0.2, x, 0.84, z, "#fff9ec")
                    }
                }
            }
        }
        return group
    }

    @discardableResult private static func oval(_ parent: SCNNode, _ x: Float, _ y: Float, _ z: Float,
                                                _ px: Float, _ py: Float, _ pz: Float, _ color: String) -> SCNNode {
        let node = SCNNode(geometry: SCNSphere(radius: 1))
        node.scale = SCNVector3(x, y, z)
        node.position = SCNVector3(px, py, pz)
        node.geometry?.firstMaterial?.diffuse.contents = Palette.color(color)
        parent.addChildNode(node)
        return node
    }

    @discardableResult private static func box(_ parent: SCNNode, _ w: CGFloat, _ h: CGFloat, _ d: CGFloat,
                                               _ x: Float, _ y: Float, _ z: Float, _ color: String) -> SCNNode {
        let node = SCNNode(geometry: SCNBox(width: w, height: h, length: d, chamferRadius: 0.02))
        node.position = SCNVector3(x, y, z)
        node.geometry?.firstMaterial?.diffuse.contents = Palette.color(color)
        parent.addChildNode(node)
        return node
    }
}
