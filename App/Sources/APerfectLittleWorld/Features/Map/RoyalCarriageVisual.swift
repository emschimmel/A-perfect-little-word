import AppKit
import GameCore
import SceneKit

enum RoyalCarriageVisual {
    /// Map position for the carriage model, or nil when it is parked in the
    /// courtyard. A carriage that is still on its first edge reports the
    /// castle anchor as its position, but it is already driving: its saved
    /// route is present, so it must be drawn and animated on the map.
    static func mapPosition(for castle: CastleView) -> GridPoint? {
        guard let position = castle.carriagePosition else { return nil }
        if position != castle.position { return position }
        if let route = castle.carriageRoute, route.count > 1 { return position }
        return nil
    }

    /// The caller positions this model from authoritative carriage state.
    static func make() -> SCNNode {
        let root = SCNNode()
        root.name = "royalCarriage"
        let gold = Palette.color("#d8ad40")
        let trim = Palette.color("#f5d875")
        let darkGold = Palette.color("#8a672d")
        let velvet = Palette.color("#983d58")
        let glass = Palette.color("#b6dce5")
        let dark = Palette.color("#463b37")

        box(root, "carriageChassis", 0.52, 0.09, 0.64, 0, 0.18, -0.22, darkGold)
        box(root, "carriageCabin", 0.48, 0.38, 0.46, 0, 0.43, -0.28, gold, chamfer: 0.05)
        box(root, "carriageRoof", 0.55, 0.08, 0.53, 0, 0.66, -0.28, trim, chamfer: 0.04)
        box(root, "carriageRearWindow", 0.26, 0.19, 0.01, 0, 0.46, -0.516, glass)
        for side: CGFloat in [-1, 1] {
            box(root, "carriageSideWindow", 0.01, 0.19, 0.26, side * 0.246, 0.46, -0.28, glass)
            box(root, "carriageWindowTrim", 0.018, 0.24, 0.018, side * 0.255, 0.46, -0.28, darkGold)
            for z: CGFloat in [-0.44, 0.02] {
                let wheel = SCNNode(geometry: SCNCylinder(radius: 0.16, height: 0.045))
                wheel.name = "carriageWheel"
                wheel.geometry?.firstMaterial?.diffuse.contents = darkGold
                wheel.eulerAngles.z = .pi / 2
                wheel.position = SCNVector3(side * 0.30, 0.16, z)
                root.addChildNode(wheel)
                let hub = SCNNode(geometry: SCNSphere(radius: 0.042))
                hub.geometry?.firstMaterial?.diffuse.contents = trim
                hub.position = SCNVector3(side * 0.33, 0.16, z)
                root.addChildNode(hub)
            }
        }
        box(root, "driverSeat", 0.38, 0.08, 0.18, 0, 0.39, 0.075, velvet)
        box(root, "driverSeatBack", 0.38, 0.19, 0.05, 0, 0.48, -0.015, gold)
        let driver = SCNNode()
        driver.name = "carriageGuard"
        driver.position = SCNVector3(0, 0.42, 0.09)
        root.addChildNode(driver)
        box(driver, "guardBody", 0.16, 0.21, 0.12, 0, 0.12, 0, Palette.color("#536784"))
        box(driver, "guardLegs", 0.16, 0.07, 0.18, 0, 0.035, 0.09, dark)
        sphere(driver, "guardHead", 0.075, 0, 0.28, 0, Palette.color("#e8bf9c"))
        box(driver, "guardHat", 0.17, 0.055, 0.15, 0, 0.35, 0, dark)
        for side: CGFloat in [-1, 1] {
            let horse = makeHorse()
            horse.position = SCNVector3(side * 0.20, 0, 0.52)
            root.addChildNode(horse)
            box(root, "carriageShaft", 0.018, 0.018, 0.51, side * 0.27, 0.24, 0.25, darkGold)
            box(root, "carriageRein", 0.012, 0.012, 0.43, side * 0.14, 0.44, 0.34, dark)
        }
        return root
    }

    static func makeHorse() -> SCNNode {
        let horse = SCNNode()
        horse.name = "carriageHorse"
        let coat = Palette.color("#865a41")
        let mane = Palette.color("#4e382f")
        let harness = Palette.color("#c6a652")
        box(horse, "horseBody", 0.19, 0.21, 0.34, 0, 0.27, 0, coat, chamfer: 0.045)
        box(horse, "horseNeck", 0.14, 0.26, 0.14, 0, 0.39, 0.16, coat, chamfer: 0.03)
        box(horse, "horseHead", 0.15, 0.14, 0.21, 0, 0.49, 0.245, coat, chamfer: 0.035)
        box(horse, "horseMane", 0.08, 0.20, 0.07, 0, 0.43, 0.105, mane)
        box(horse, "horseTail", 0.06, 0.19, 0.06, 0, 0.23, -0.19, mane)
        box(horse, "horseHarness", 0.205, 0.035, 0.04, 0, 0.29, 0.04, harness)
        for x: CGFloat in [-0.065, 0.065] {
            for z: CGFloat in [-0.12, 0.12] {
                box(horse, "horseLeg", 0.045, 0.19, 0.045, x, 0.095, z, coat)
                box(horse, "horseHoof", 0.05, 0.035, 0.06, x, 0.018, z + 0.008, mane)
            }
            box(horse, "horseEar", 0.035, 0.09, 0.035, x * 0.65, 0.59, 0.19, coat)
        }
        return horse
    }

    @discardableResult
    private static func box(_ parent: SCNNode, _ name: String, _ width: CGFloat, _ height: CGFloat,
                            _ length: CGFloat, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat,
                            _ color: NSColor, chamfer: CGFloat = 0) -> SCNNode {
        let geometry = SCNBox(width: width, height: height, length: length, chamferRadius: chamfer)
        geometry.firstMaterial?.diffuse.contents = color
        let node = SCNNode(geometry: geometry)
        node.name = name
        node.position = SCNVector3(x, y, z)
        parent.addChildNode(node)
        return node
    }

    private static func sphere(_ parent: SCNNode, _ name: String, _ radius: CGFloat,
                               _ x: CGFloat, _ y: CGFloat, _ z: CGFloat, _ color: NSColor) {
        let geometry = SCNSphere(radius: radius)
        geometry.firstMaterial?.diffuse.contents = color
        let node = SCNNode(geometry: geometry)
        node.name = name
        node.position = SCNVector3(x, y, z)
        parent.addChildNode(node)
    }
}
