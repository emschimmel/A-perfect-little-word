import SceneKit

enum WalkStorageChest {
    static func add(to root: SCNNode, name: String, position: SCNVector3, rotation: CGFloat) {
        let chest = SCNNode()
        chest.name = name
        chest.position = position
        chest.eulerAngles.y = rotation
        root.addChildNode(chest)

        func box(_ parent: SCNNode, _ name: String, _ width: CGFloat, _ height: CGFloat,
                 _ length: CGFloat, _ x: Float, _ y: Float, _ z: Float, _ color: String) {
            let node = SCNNode(geometry: SCNBox(width: width, height: height, length: length,
                                                chamferRadius: 0.04))
            node.name = name
            node.position = SCNVector3(x, y, z)
            node.geometry?.firstMaterial?.diffuse.contents = Palette.color(color)
            parent.addChildNode(node)
        }

        box(chest, "chestBase", 0.9, 0.62, 0.64, 0, 0.31, 0, "#a87545")
        for x: Float in [-0.32, 0.32] {
            box(chest, "chestBand", 0.07, 0.62, 0.66, x, 0.31, 0, "#765239")
        }
        let lid = SCNNode()
        lid.name = "houseChestHinge"
        lid.position = SCNVector3(0, 0.62, -0.32)
        chest.addChildNode(lid)
        box(lid, "chestLid", 0.94, 0.16, 0.68, 0, 0.08, 0.32, "#bb8953")
        for x: Float in [-0.32, 0.32] {
            box(lid, "chestLidBand", 0.07, 0.17, 0.7, x, 0.08, 0.32, "#765239")
        }
        box(lid, "chestClasp", 0.12, 0.18, 0.05, 0, 0.01, 0.67, "#d5b35e")
    }
}
