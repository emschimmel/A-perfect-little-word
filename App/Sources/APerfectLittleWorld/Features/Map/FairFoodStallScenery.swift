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
        if let product = snapshot.fair?.stallProducts?.first(where: { $0.side == appearance.side })?.product {
            addProduct(product, to: group)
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

    private static func addProduct(_ product: FairFoodProduct, to stall: SCNNode) {
        let display = SCNNode()
        display.name = "stallProduct:\(product.rawValue)"
        stall.addChildNode(display)

        func shape(_ name: String, _ geometry: SCNGeometry, _ x: Float, _ y: Float, _ z: Float, _ color: String) {
            geometry.firstMaterial?.diffuse.contents = Palette.color(color)
            let node = SCNNode(geometry: geometry)
            node.name = name
            node.position = SCNVector3(x, y, z)
            display.addChildNode(node)
        }

        for x: Float in [-0.38, 0, 0.38] {
            switch product {
            case .popcorn:
                box(display, "popcornBox", 0.23, 0.18, 0.20, x, 0.73, 0, "#db4b40")
                for dx: Float in [-0.07, 0, 0.07] {
                    shape("popcorn", SCNSphere(radius: 0.055), x + dx, 0.85, 0, "#fff1bd")
                }
            case .chickenSkewers:
                box(display, "skewerStick", 0.30, 0.025, 0.025, x, 0.70, 0, "#d5b27b")
                for dx: Float in [-0.09, 0, 0.09] {
                    shape("skewerChicken", SCNSphere(radius: 0.065), x + dx, 0.73, 0, "#b46a38")
                }
            case .iceCream:
                shape("iceCreamCone", SCNCone(topRadius: 0.09, bottomRadius: 0.015, height: 0.20),
                      x, 0.75, 0, "#d9a362")
                shape("iceCreamScoop", SCNSphere(radius: 0.09), x, 0.89, 0, "#f5b5c5")
            case .fries:
                box(display, "friesBox", 0.22, 0.15, 0.18, x, 0.72, 0, "#c83e32")
                for dx: Float in [-0.07, 0, 0.07] {
                    box(display, "fry", 0.035, 0.16, 0.035, x + dx, 0.86, 0, "#efcb61")
                }
            }
        }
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
