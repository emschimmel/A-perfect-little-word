import AppKit
import GameCore
import SceneKit

/// A caller must supply a validated site; scenery does not establish access.
enum FairFoodStallScenery {
    enum Appearance {
        case red
        case teal

        fileprivate var side: FairFoodStallSide {
            switch self {
            case .red: .west
            case .teal: .east
            }
        }

        fileprivate var canopy: String {
            switch self {
            case .red: "#b94f45"
            case .teal: "#4b8f91"
            }
        }
    }

    /// Dimensions in map units. The counter faces local negative Z.
    static let width: CGFloat = 1.52
    static let depth: CGFloat = 0.88

    /// Older snapshots and days outside fair week do not show temporary stalls.
    static func make(snapshot: WorldSnapshot, appearance: Appearance) -> SCNNode? {
        guard snapshot.fair?.isFairWeek == true else { return nil }
        let group = SCNNode()
        group.name = "fairFoodStall:\(appearance.side.rawValue)"
        box(group, "stallBody", 1.35, 0.55, 0.7, 0, 0.29, 0, "#b98253")
        box(group, "stallCounter", 1.46, 0.08, 0.82, 0, 0.60, 0, "#f0d7ae")
        for px: Float in [-0.62, 0.62] {
            for pz: Float in [-0.30, 0.30] {
                box(group, "stallPost", 0.07, 1.3, 0.07, px, 0.67, pz, "#765039")
            }
        }
        box(group, "stallCanopy", width, 0.09, depth, 0, 1.36, 0, appearance.canopy)
        for index in 0..<4 {
            box(group, "stallCanopyStripe:\(index)", 0.15, 0.015, depth,
                -0.57 + Float(index) * 0.38, 1.415, 0, "#f6e8cb")
        }
        // Fixed display props, not a projection of portions or inventory.
        let pot = SCNNode(geometry: SCNCylinder(radius: 0.13, height: 0.12))
        pot.name = "stallDisplayPot"
        pot.geometry?.firstMaterial?.diffuse.contents = Palette.color("#626d6c")
        pot.position = SCNVector3(-0.3, 0.70, 0)
        group.addChildNode(pot)
        for index in 0..<2 {
            let bread = SCNNode(geometry: SCNSphere(radius: 0.11))
            bread.name = "stallDisplayBread:\(index)"
            bread.geometry?.firstMaterial?.diffuse.contents = Palette.color("#dca65c")
            bread.scale = SCNVector3(1.3, 0.65, 0.8)
            bread.position = SCNVector3(0.18 + Float(index) * 0.26, 0.70, 0)
            group.addChildNode(bread)
        }
        if let staff = snapshot.fair?.foodStalls?.first(where: {
            $0.side == appearance.side && $0.isStaffed && $0.staffing?.residentID == nil
        }) {
            let attendant = SCNNode()
            attendant.name = "fairStallAttendant:\(staff.staffID)"
            group.addChildNode(attendant)
            box(attendant, "fairAttendantBody", 0.30, 0.50, 0.24, 0, 0.54, 0.10, "#e5d6ba")
            let head = SCNNode(geometry: SCNSphere(radius: 0.16))
            head.name = "fairAttendantHead"
            head.geometry?.firstMaterial?.diffuse.contents = Palette.color("#edc19a")
            head.position = SCNVector3(0, 0.93, 0.10)
            attendant.addChildNode(head)
            box(attendant, "fairAttendantHat", 0.30, 0.10, 0.28, 0, 1.10, 0.10, appearance.canopy)
        }
        return group
    }

    private static func box(_ parent: SCNNode, _ name: String,
                            _ width: CGFloat, _ height: CGFloat, _ depth: CGFloat,
                            _ x: Float, _ y: Float, _ z: Float, _ color: String) {
        let geometry = SCNBox(width: width, height: height, length: depth, chamferRadius: 0)
        geometry.firstMaterial?.diffuse.contents = Palette.color(color)
        let node = SCNNode(geometry: geometry)
        node.name = name
        node.position = SCNVector3(x, y, z)
        parent.addChildNode(node)
    }
}
