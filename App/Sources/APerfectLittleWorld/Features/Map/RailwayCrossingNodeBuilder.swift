import AppKit
import SceneKit

/// An unconnected visual prototype, not an operating crossing or collision.
/// Do not add it to a live scene until the complete crossing is coordinated.
///
/// The supplied position is the track centre at ground level in the parent's
/// coordinates: tracks run along local X, the road along local Z. This matches
/// the straight multiplayer rails with lane centres at Z = -0.38 and +0.38.
enum RailwayCrossingNodeBuilder {
    static let rootName = "railwayCrossing"
    static let deckName = "railwayCrossingDeck"
    static let northHingeName = "railwayCrossingNorthHinge"
    static let southHingeName = "railwayCrossingSouthHinge"
    static let signalName = "railwayCrossingUnlitSignal"

    /// There is deliberately no open state: no live clearance exists yet.
    static func make(position: SCNVector3) -> SCNNode {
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
        addUnlitSignal(to: root, side: -1, z: -1.13)
        addUnlitSignal(to: root, side: 1, z: 1.13)
        return root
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

    /// Static, dark lenses only: they do not represent train detection or a
    /// warning state. The two faces point toward the respective approaches.
    private static func addUnlitSignal(to root: SCNNode, side: Float, z: Float) {
        let signal = SCNNode()
        signal.name = signalName
        signal.position = SCNVector3(side * 1.05, 0, z)
        if side > 0 { signal.eulerAngles.y = .pi }
        root.addChildNode(signal)

        let metal = NSColor(calibratedWhite: 0.24, alpha: 1)
        let white = NSColor(calibratedWhite: 0.91, alpha: 1)
        let red = NSColor(calibratedRed: 0.70, green: 0.10, blue: 0.08, alpha: 1)
        let darkLens = NSColor(calibratedRed: 0.19, green: 0.035, blue: 0.03, alpha: 1)

        let pole = box(width: 0.07, height: 1.05, length: 0.07, color: metal)
        pole.name = "railwayCrossingSignalPole"
        pole.position.y = 0.525
        signal.addChildNode(pole)

        // Two backed boards make the crossbuck legible from either side.
        for angle: CGFloat in [-.pi / 4, .pi / 4] {
            let board = SCNNode()
            board.eulerAngles.z = angle
            board.position.y = 0.96
            signal.addChildNode(board)
            let backing = box(width: 0.55, height: 0.115, length: 0.045, color: red)
            backing.name = "railwayCrossingCrossbuck"
            board.addChildNode(backing)
            let inset = box(width: 0.49, height: 0.065, length: 0.051, color: white)
            board.addChildNode(inset)
        }

        let housing = box(width: 0.32, height: 0.16, length: 0.09, color: metal)
        housing.name = "railwayCrossingSignalHousing"
        housing.position = SCNVector3(0, 0.70, -0.035)
        signal.addChildNode(housing)
        for x: Float in [-0.08, 0.08] {
            let lens = SCNNode(geometry: SCNSphere(radius: 0.048))
            lens.name = "railwayCrossingDarkLens"
            lens.geometry?.firstMaterial?.diffuse.contents = darkLens
            lens.position = SCNVector3(x, 0.70, -0.095)
            lens.scale = SCNVector3(1, 1, 0.25)
            signal.addChildNode(lens)
        }
    }

    private static func box(width: CGFloat, height: CGFloat, length: CGFloat, color: NSColor) -> SCNNode {
        let geometry = SCNBox(width: width, height: height, length: length, chamferRadius: 0)
        geometry.firstMaterial?.diffuse.contents = color
        return SCNNode(geometry: geometry)
    }
}
