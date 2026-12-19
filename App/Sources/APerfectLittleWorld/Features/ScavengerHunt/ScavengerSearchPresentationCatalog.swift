import SceneKit
import GameCore

enum ScavengerSearchPresentationCatalog: String, CaseIterable {
    case redCone, blueCube, greenPyramid, purpleRing, goldSphere, orangeCapsule

    // The base is the widest part of every search marker.
    static let footprintRadius = 0.21

    static var presentations: [ScavengerSearchPresentation] {
        allCases.map { ScavengerSearchPresentation(kindKey: $0.rawValue, displayKey: $0.displayKey) }
    }

    static func marker(for item: ScavengerSearchItemState) -> SCNNode {
        let marker = SCNNode()
        marker.name = "scavengerSearchItem:\(item.id)"
        if let presentation = Self(rawValue: item.kindKey) {
            presentation.addGeometry(to: marker)
        } else {
            let geometry = SCNNode(geometry: SCNSphere(radius: 0.18))
            geometry.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f8c64b")
            geometry.position.y = 0.23
            marker.addChildNode(geometry)
        }
        return marker
    }

    private var displayKey: String { "hunt.find.\(rawValue)" }

    func addGeometry(to marker: SCNNode) {
        let base = SCNNode(geometry: SCNCylinder(radius: Self.footprintRadius, height: 0.08))
        base.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f5f0d9")
        base.position.y = 0.04
        marker.addChildNode(base)

        let shape: SCNGeometry
        let color: String
        switch self {
        case .redCone:
            shape = SCNCone(topRadius: 0, bottomRadius: 0.18, height: 0.38)
            color = "#da2946"
        case .blueCube:
            shape = SCNBox(width: 0.3, height: 0.3, length: 0.3, chamferRadius: 0.015)
            color = "#286cdd"
        case .greenPyramid:
            shape = SCNPyramid(width: 0.36, height: 0.36, length: 0.36)
            color = "#27a45f"
        case .purpleRing:
            shape = SCNTorus(ringRadius: 0.14, pipeRadius: 0.055)
            color = "#a438c4"
        case .goldSphere:
            shape = SCNSphere(radius: 0.18)
            color = "#edaa12"
        case .orangeCapsule:
            shape = SCNCapsule(capRadius: 0.12, height: 0.38)
            color = "#e56619"
        }
        shape.firstMaterial?.diffuse.contents = Palette.color(color)
        let node = SCNNode(geometry: shape)
        node.position.y = 0.27
        if self == .purpleRing { node.eulerAngles.x = .pi / 2 }
        marker.addChildNode(node)
    }
}
