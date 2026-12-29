import AppKit
import SceneKit

/// A miniature carousel and bunting on the station, not a fair site or entrance.
enum FairStationDecoration {
    static let nodeName = "fairStationDecoration"

    static func make() -> SCNNode {
        let root = SCNNode()
        root.name = nodeName

        let cord = SCNBox(width: 1.12, height: 0.018, length: 0.018, chamferRadius: 0)
        cord.firstMaterial?.diffuse.contents = Palette.color("#f4e4c4")
        let cordNode = SCNNode(geometry: cord)
        cordNode.name = nodeName
        cordNode.position = SCNVector3(0, 1.50, 0.64)
        root.addChildNode(cordNode)

        let colors = ["#d8584c", "#e7b749", "#54a4a4", "#bc739d", "#e7b749", "#d8584c"]
        for (index, color) in colors.enumerated() {
            let flag = SCNPyramid(width: 0.13, height: 0.16, length: 0.025)
            flag.firstMaterial?.diffuse.contents = Palette.color(color)
            let node = SCNNode(geometry: flag)
            node.name = nodeName
            node.eulerAngles.z = .pi
            node.position = SCNVector3(-0.46 + Float(index) * 0.184, 1.42, 0.64)
            root.addChildNode(node)
        }

        let emblem = SCNNode()
        emblem.name = nodeName
        emblem.position = SCNVector3(0, 1.78, 0)
        root.addChildNode(emblem)
        let platform = SCNCylinder(radius: 0.24, height: 0.05)
        platform.firstMaterial?.diffuse.contents = Palette.color("#d8584c")
        let platformNode = SCNNode(geometry: platform)
        platformNode.name = nodeName
        platformNode.position.y = 0.025
        emblem.addChildNode(platformNode)
        let roof = SCNCone(topRadius: 0, bottomRadius: 0.25, height: 0.17)
        roof.firstMaterial?.diffuse.contents = Palette.color("#d8584c")
        let roofNode = SCNNode(geometry: roof)
        roofNode.name = nodeName
        roofNode.position.y = 0.35
        emblem.addChildNode(roofNode)
        for (x, z): (Float, Float) in [(-0.13, -0.13), (-0.13, 0.13), (0.13, -0.13), (0.13, 0.13)] {
            let pole = SCNCylinder(radius: 0.012, height: 0.25)
            pole.firstMaterial?.diffuse.contents = Palette.color("#e7c56e")
            let poleNode = SCNNode(geometry: pole)
            poleNode.name = nodeName
            poleNode.position = SCNVector3(x, 0.175, z)
            emblem.addChildNode(poleNode)
        }
        return root
    }
}
