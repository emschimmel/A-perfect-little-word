import AppKit
import SceneKit

/// Presentation only. The caller owns placement, visibility and barrier state.
///
/// The supplied position is the track centre at ground level in the parent's
/// coordinates: tracks run along local X, the road along local Z. This matches
/// the straight multiplayer rails with lane centres at Z = -0.38 and +0.38.
enum RailwayCrossingNodeBuilder {
    static let rootName = "railwayCrossing"
    static let deckName = "railwayCrossingDeck"
    static let northHingeName = "railwayCrossingNorthHinge"
    static let southHingeName = "railwayCrossingSouthHinge"

    /// `isClosed` refers to the road: closed means horizontal barriers.
    static func make(position: SCNVector3, isClosed: Bool) -> SCNNode {
        let root = SCNNode()
        root.name = rootName
        root.position = position

        let deck = SCNNode()
        deck.name = deckName
        root.addChildNode(deck)

        // The gaps leave the existing rails visible: their centres are at
        // -0.49, -0.27, +0.27 and +0.49, and their width is 0.07.
        let strips: [(CGFloat, CGFloat)] = [
            (-0.80, -0.53), (-0.45, -0.31), (-0.23, 0.23),
            (0.31, 0.45), (0.53, 0.80)
        ]
        let paving = NSColor(calibratedRed: 0.48, green: 0.47, blue: 0.42, alpha: 1)
        for (index, strip) in strips.enumerated() {
            let slab = box(width: 2, height: 0.035, length: strip.1 - strip.0, color: paving)
            slab.name = "railwayCrossingDeckStrip:\(index)"
            slab.position = SCNVector3(0, 0.0645, Float((strip.0 + strip.1) / 2))
            deck.addChildNode(slab)
        }

        addBarrier(to: root, hingeName: northHingeName, side: -1, z: -0.90)
        addBarrier(to: root, hingeName: southHingeName, side: 1, z: 0.90)
        setClosed(isClosed, on: root)
        return root
    }

    /// Changes only the two hinge transforms; no animation or safety logic.
    static func setClosed(_ isClosed: Bool, on root: SCNNode) {
        root.childNode(withName: northHingeName, recursively: false)?.eulerAngles.z =
            isClosed ? 0 : .pi / 2
        root.childNode(withName: southHingeName, recursively: false)?.eulerAngles.z =
            isClosed ? 0 : -.pi / 2
    }

    /// `side` is the post's X side. Each arm points across the full road.
    private static func addBarrier(to root: SCNNode, hingeName: String, side: Float, z: Float) {
        let baseColor = NSColor(calibratedRed: 0.28, green: 0.29, blue: 0.28, alpha: 1)
        let white = NSColor(calibratedWhite: 0.93, alpha: 1)
        let red = NSColor(calibratedRed: 0.76, green: 0.13, blue: 0.10, alpha: 1)
        let x = side * 1.05

        let post = box(width: 0.14, height: 0.46, length: 0.14, color: baseColor)
        post.name = hingeName + ":post"
        post.position = SCNVector3(x, 0.23, z)
        root.addChildNode(post)

        let hinge = SCNNode()
        hinge.name = hingeName
        hinge.position = SCNVector3(x, 0.46, z)
        root.addChildNode(hinge)

        let hub = SCNNode(geometry: SCNSphere(radius: 0.065))
        hub.name = hingeName + ":hub"
        hub.geometry?.firstMaterial?.diffuse.contents = baseColor
        hinge.addChildNode(hub)

        // Alternating solid segments form a striped arm on every visible face.
        let segmentLength: CGFloat = 2.08 / 8
        for index in 0..<8 {
            let segment = box(width: segmentLength, height: 0.075, length: 0.075,
                              color: index.isMultiple(of: 2) ? white : red)
            segment.name = hingeName + ":arm:\(index)"
            segment.position = SCNVector3(-side * Float((CGFloat(index) + 0.5) * segmentLength), 0, 0)
            hinge.addChildNode(segment)
        }
    }

    private static func box(width: CGFloat, height: CGFloat, length: CGFloat, color: NSColor) -> SCNNode {
        let geometry = SCNBox(width: width, height: height, length: length, chamferRadius: 0)
        geometry.firstMaterial?.diffuse.contents = color
        return SCNNode(geometry: geometry)
    }
}
