import SceneKit
import GameCore

enum ScavengerSearchPresentationCatalog: String, CaseIterable {
    case redCone, blueCube, greenPyramid, purpleRing, goldSphere, orangeCapsule
    case cupcake, iceCream, carrot, crown, gift, balloon
    case cactus, ladybug, snail, bee, penguin, pig
    case owl, cat, ghost, robot, alien, pirate
    case pineapple, watermelon, cheese, teapot, anchor, star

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

    var icon: String {
        switch self {
        case .redCone: "🍄"
        case .blueCube: "🐵"
        case .greenPyramid: "🧙"
        case .purpleRing: "🦆"
        case .goldSphere: "🐸"
        case .orangeCapsule: "🧦"
        case .cupcake: "🧁"
        case .iceCream: "🍦"
        case .carrot: "🥕"
        case .crown: "👑"
        case .gift: "🎁"
        case .balloon: "🎈"
        case .cactus: "🌵"
        case .ladybug: "🐞"
        case .snail: "🐌"
        case .bee: "🐝"
        case .penguin: "🐧"
        case .pig: "🐷"
        case .owl: "🦉"
        case .cat: "🐱"
        case .ghost: "👻"
        case .robot: "🤖"
        case .alien: "👽"
        case .pirate: "🏴‍☠️"
        case .pineapple: "🍍"
        case .watermelon: "🍉"
        case .cheese: "🧀"
        case .teapot: "🫖"
        case .anchor: "⚓"
        case .star: "⭐"
        }
    }

    func addGeometry(to marker: SCNNode) {
        let base = SCNNode(geometry: SCNCylinder(radius: Self.footprintRadius, height: 0.08))
        base.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f5f0d9")
        base.position.y = 0.04
        marker.addChildNode(base)

        @discardableResult
        func add(_ geometry: SCNGeometry, _ color: String, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat,
                 scale: SCNVector3 = SCNVector3(1, 1, 1)) -> SCNNode {
            geometry.firstMaterial?.diffuse.contents = Palette.color(color)
            let node = SCNNode(geometry: geometry)
            node.position = SCNVector3(x, y, z)
            node.scale = scale
            marker.addChildNode(node)
            return node
        }
        func ball(_ radius: CGFloat, _ color: String, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat,
                  scale: SCNVector3 = SCNVector3(1, 1, 1)) {
            add(SCNSphere(radius: radius), color, x, y, z, scale: scale)
        }
        func eyes(_ y: CGFloat, _ z: CGFloat, spacing: CGFloat = 0.055) {
            for x in [-spacing, spacing] { ball(0.014, "#20232a", x, y, z) }
        }
        switch self {
        case .redCone:
            add(SCNCylinder(radius: 0.07, height: 0.22), "#f4e3bf", 0, 0.19, 0)
            ball(0.18, "#cf2941", 0, 0.32, 0, scale: SCNVector3(1, 0.52, 1))
            let spots: [(CGFloat, CGFloat)] = [(-0.09, -0.07), (0.08, -0.06), (0, 0.10)]
            for (x, z) in spots {
                ball(0.025, "#fff8e6", x, 0.39, z, scale: SCNVector3(1, 0.35, 1))
            }
        case .blueCube:
            ball(0.15, "#885333", 0, 0.25, 0)
            ball(0.065, "#885333", -0.145, 0.27, 0)
            ball(0.065, "#885333", 0.145, 0.27, 0)
            ball(0.085, "#d4a47b", 0, 0.21, 0.10, scale: SCNVector3(1, 0.7, 0.45))
            for x: CGFloat in [-0.065, 0.065] {
                add(SCNBox(width: 0.11, height: 0.065, length: 0.025, chamferRadius: 0.018),
                    "#182338", x, 0.29, 0.132)
            }
            add(SCNBox(width: 0.04, height: 0.015, length: 0.03, chamferRadius: 0),
                "#182338", 0, 0.29, 0.14)
        case .greenPyramid:
            ball(0.115, "#315d9c", 0, 0.19, 0)
            ball(0.085, "#eebd92", 0, 0.29, 0.035)
            ball(0.075, "#f7f2e7", 0, 0.235, 0.095, scale: SCNVector3(1, 1, 0.45))
            add(SCNCone(topRadius: 0, bottomRadius: 0.10, height: 0.21), "#d43d44", 0, 0.405, 0)
            ball(0.025, "#eebd92", 0, 0.29, 0.12)
        case .purpleRing:
            ball(0.13, "#f3ca35", 0, 0.20, 0, scale: SCNVector3(1.1, 0.8, 1))
            ball(0.09, "#f3ca35", 0, 0.31, 0.06)
            add(SCNBox(width: 0.09, height: 0.035, length: 0.07, chamferRadius: 0.012),
                "#ed7c25", 0, 0.29, 0.15)
            for x: CGFloat in [-0.04, 0.04] { ball(0.012, "#272728", x, 0.33, 0.138) }
        case .goldSphere:
            ball(0.145, "#68a84e", 0, 0.20, 0, scale: SCNVector3(1.1, 0.8, 1))
            for x: CGFloat in [-0.085, 0.085] {
                ball(0.045, "#68a84e", x, 0.31, 0.045)
                ball(0.014, "#232b20", x, 0.32, 0.083)
            }
            add(SCNCylinder(radius: 0.065, height: 0.04), "#efc43b", 0, 0.35, 0)
            for x: CGFloat in [-0.045, 0, 0.045] {
                add(SCNCone(topRadius: 0, bottomRadius: 0.023, height: 0.055), "#efc43b", x, 0.395, 0)
            }
        case .orangeCapsule:
            add(SCNCapsule(capRadius: 0.075, height: 0.28), "#ee7848", 0, 0.22, 0)
            ball(0.075, "#ee7848", 0, 0.13, 0.085, scale: SCNVector3(1, 0.8, 1.4))
            add(SCNCylinder(radius: 0.078, height: 0.04), "#f7e8d0", 0, 0.35, 0)
            for y: CGFloat in [0.20, 0.25] {
                add(SCNCylinder(radius: 0.076, height: 0.022), "#f7e8d0", 0, y, 0)
            }
        case .cupcake:
            add(SCNCone(topRadius: 0.13, bottomRadius: 0.09, height: 0.19), "#a86545", 0, 0.175, 0)
            ball(0.14, "#f18faf", 0, 0.30, 0, scale: SCNVector3(1, 0.65, 1))
            ball(0.035, "#d62d43", 0, 0.405, 0)
        case .iceCream:
            add(SCNCone(topRadius: 0.105, bottomRadius: 0.01, height: 0.24), "#c68e52", 0, 0.20, 0)
            ball(0.12, "#f5b5c5", 0, 0.36, 0)
            ball(0.025, "#c52b47", 0, 0.49, 0)
        case .carrot:
            let carrot = add(SCNCone(topRadius: 0.105, bottomRadius: 0, height: 0.29), "#f58324", 0, 0.225, 0)
            carrot.eulerAngles.z = 0.15
            for x: CGFloat in [-0.05, 0, 0.05] {
                let leaf = add(SCNCone(topRadius: 0, bottomRadius: 0.035, height: 0.15), "#4d9d4e", x, 0.42, 0)
                leaf.eulerAngles.z = x * -4
            }
        case .crown:
            add(SCNCylinder(radius: 0.13, height: 0.11), "#e8b82d", 0, 0.15, 0)
            for x: CGFloat in [-0.095, 0, 0.095] {
                add(SCNCone(topRadius: 0, bottomRadius: 0.042, height: 0.13), "#e8b82d", x, 0.27, 0)
            }
            ball(0.025, "#d74152", 0, 0.16, 0.13)
        case .gift:
            add(SCNBox(width: 0.26, height: 0.23, length: 0.23, chamferRadius: 0.01), "#e85372", 0, 0.195, 0)
            add(SCNBox(width: 0.04, height: 0.25, length: 0.24, chamferRadius: 0), "#f7de66", 0, 0.20, 0)
            add(SCNBox(width: 0.27, height: 0.025, length: 0.04, chamferRadius: 0), "#f7de66", 0, 0.32, 0)
            for x: CGFloat in [-0.055, 0.055] {
                ball(0.055, "#f7de66", x, 0.365, 0, scale: SCNVector3(1, 0.6, 0.5))
            }
        case .balloon:
            add(SCNCylinder(radius: 0.008, height: 0.21), "#716257", 0, 0.185, 0)
            ball(0.13, "#ed536e", 0, 0.38, 0, scale: SCNVector3(0.85, 1.2, 0.85))
            add(SCNCone(topRadius: 0.035, bottomRadius: 0, height: 0.04), "#ed536e", 0, 0.23, 0)
        case .cactus:
            add(SCNCone(topRadius: 0.11, bottomRadius: 0.075, height: 0.13), "#bb7651", 0, 0.145, 0)
            add(SCNCapsule(capRadius: 0.065, height: 0.28), "#4f9b59", 0, 0.32, 0)
            for x: CGFloat in [-0.10, 0.10] {
                add(SCNCapsule(capRadius: 0.035, height: 0.13), "#4f9b59", x, 0.30, 0)
                ball(0.04, "#4f9b59", x / 2, 0.27, 0)
            }
            ball(0.025, "#f292aa", 0, 0.47, 0)
        case .ladybug:
            ball(0.15, "#d83e3d", 0, 0.20, 0, scale: SCNVector3(1, 0.7, 1))
            ball(0.065, "#292930", 0, 0.19, 0.13)
            for (x, z): (CGFloat, CGFloat) in [(-0.07, -0.05), (0.07, -0.05), (-0.07, 0.05), (0.07, 0.05)] {
                ball(0.025, "#292930", x, 0.285, z)
            }
        case .snail:
            ball(0.075, "#a9bb74", 0.06, 0.15, 0.03, scale: SCNVector3(1.7, 0.6, 1))
            ball(0.13, "#c8834e", -0.04, 0.235, 0)
            ball(0.07, "#e5b573", -0.04, 0.235, 0.11, scale: SCNVector3(1, 1, 0.25))
            for x: CGFloat in [0.045, 0.10] {
                add(SCNCylinder(radius: 0.01, height: 0.10), "#a9bb74", x, 0.245, 0.09)
                ball(0.018, "#252b25", x, 0.30, 0.09)
            }
        case .bee:
            ball(0.13, "#f1c634", 0, 0.24, 0, scale: SCNVector3(1, 0.8, 1.2))
            for z: CGFloat in [-0.05, 0.04] {
                add(SCNBox(width: 0.24, height: 0.035, length: 0.035, chamferRadius: 0.01),
                    "#2c2b2a", 0, 0.31, z)
            }
            for x: CGFloat in [-0.105, 0.105] {
                ball(0.07, "#c6e8ed", x, 0.34, 0, scale: SCNVector3(1, 0.35, 0.7))
            }
            eyes(0.25, 0.15, spacing: 0.045)
        case .penguin:
            ball(0.14, "#303844", 0, 0.235, 0, scale: SCNVector3(0.85, 1.15, 0.85))
            ball(0.10, "#f7f5e9", 0, 0.215, 0.09, scale: SCNVector3(0.8, 1, 0.35))
            eyes(0.30, 0.115, spacing: 0.04)
            add(SCNCone(topRadius: 0, bottomRadius: 0.035, height: 0.08), "#e89732", 0, 0.245, 0.15).eulerAngles.x = .pi / 2
        case .pig:
            ball(0.14, "#ef9aa8", 0, 0.24, 0)
            for x: CGFloat in [-0.09, 0.09] {
                add(SCNCone(topRadius: 0, bottomRadius: 0.045, height: 0.09), "#ef9aa8", x, 0.38, 0)
            }
            ball(0.07, "#e8798b", 0, 0.21, 0.125, scale: SCNVector3(1, 0.7, 0.45))
            eyes(0.28, 0.13)
            eyes(0.21, 0.16, spacing: 0.022)
        case .owl:
            ball(0.14, "#976540", 0, 0.23, 0, scale: SCNVector3(1, 1.05, 1))
            for x: CGFloat in [-0.065, 0.065] {
                ball(0.05, "#f4e3ba", x, 0.28, 0.115, scale: SCNVector3(1, 1, 0.35))
                ball(0.018, "#232326", x, 0.28, 0.135)
                add(SCNCone(topRadius: 0, bottomRadius: 0.045, height: 0.09), "#976540", x, 0.37, 0)
            }
            ball(0.025, "#ec9a31", 0, 0.23, 0.14)
        case .cat:
            ball(0.13, "#a7a5a1", 0, 0.23, 0)
            for x: CGFloat in [-0.09, 0.09] {
                add(SCNCone(topRadius: 0, bottomRadius: 0.055, height: 0.10), "#a7a5a1", x, 0.36, 0)
            }
            eyes(0.26, 0.12)
            ball(0.022, "#ef9ca5", 0, 0.205, 0.135)
        case .ghost:
            ball(0.13, "#f3f1e8", 0, 0.27, 0)
            add(SCNCylinder(radius: 0.13, height: 0.13), "#f3f1e8", 0, 0.155, 0)
            eyes(0.29, 0.12)
            ball(0.022, "#252630", 0, 0.23, 0.13)
        case .robot:
            add(SCNBox(width: 0.25, height: 0.23, length: 0.20, chamferRadius: 0.025), "#8caab2", 0, 0.20, 0)
            add(SCNBox(width: 0.23, height: 0.15, length: 0.18, chamferRadius: 0.025), "#acc5ca", 0, 0.38, 0)
            eyes(0.39, 0.095)
            add(SCNCylinder(radius: 0.01, height: 0.08), "#556b70", 0, 0.49, 0)
            ball(0.025, "#eb5261", 0, 0.54, 0)
            ball(0.025, "#efc83e", 0, 0.21, 0.105)
        case .alien:
            ball(0.13, "#8bcf72", 0, 0.24, 0, scale: SCNVector3(1.1, 1, 0.85))
            for x: CGFloat in [-0.065, 0.065] {
                ball(0.04, "#263734", x, 0.27, 0.105, scale: SCNVector3(0.8, 1.2, 0.3))
                add(SCNCylinder(radius: 0.01, height: 0.09), "#65aa5c", x, 0.40, 0)
                ball(0.025, "#65aa5c", x, 0.45, 0)
            }
        case .pirate:
            ball(0.12, "#e9b38e", 0, 0.24, 0)
            add(SCNBox(width: 0.26, height: 0.07, length: 0.16, chamferRadius: 0.03), "#30343c", 0, 0.37, 0)
            add(SCNCylinder(radius: 0.105, height: 0.07), "#30343c", 0, 0.40, 0)
            ball(0.035, "#22252a", -0.055, 0.26, 0.105, scale: SCNVector3(1, 1, 0.3))
            ball(0.014, "#20232a", 0.055, 0.26, 0.105)
            ball(0.018, "#f5f2e8", 0, 0.41, 0.105)
        case .pineapple:
            ball(0.13, "#e9b738", 0, 0.22, 0, scale: SCNVector3(0.9, 1.15, 0.9))
            for x: CGFloat in [-0.06, 0, 0.06] {
                let leaf = add(SCNCone(topRadius: 0, bottomRadius: 0.04, height: 0.18), "#5e9c4a", x, 0.43, 0)
                leaf.eulerAngles.z = -x * 4
            }
        case .watermelon:
            ball(0.15, "#4a9952", 0, 0.22, 0, scale: SCNVector3(1, 0.8, 1))
            ball(0.12, "#ec6875", 0, 0.23, 0.10, scale: SCNVector3(1, 0.8, 0.35))
            for x: CGFloat in [-0.06, 0, 0.06] { ball(0.012, "#313132", x, 0.23, 0.14) }
        case .cheese:
            add(SCNBox(width: 0.26, height: 0.18, length: 0.20, chamferRadius: 0.02), "#f0c84e", 0, 0.17, 0)
            for (x, y): (CGFloat, CGFloat) in [(-0.075, 0.20), (0.02, 0.14), (0.08, 0.22)] {
                ball(0.025, "#cda23b", x, y, 0.101, scale: SCNVector3(1, 1, 0.2))
            }
        case .teapot:
            ball(0.13, "#91bfda", 0, 0.22, 0)
            add(SCNCylinder(radius: 0.085, height: 0.025), "#699ab8", 0, 0.35, 0)
            ball(0.025, "#699ab8", 0, 0.38, 0)
            let spout = add(SCNCone(topRadius: 0.025, bottomRadius: 0.055, height: 0.14), "#91bfda", 0.14, 0.25, 0)
            spout.eulerAngles.z = -.pi / 3
            let handle = add(SCNTorus(ringRadius: 0.065, pipeRadius: 0.015), "#699ab8", -0.13, 0.24, 0)
            handle.eulerAngles.x = .pi / 2
        case .anchor:
            add(SCNCylinder(radius: 0.018, height: 0.29), "#6a8490", 0, 0.25, 0)
            add(SCNBox(width: 0.23, height: 0.035, length: 0.035, chamferRadius: 0.01), "#6a8490", 0, 0.32, 0)
            let ring = add(SCNTorus(ringRadius: 0.045, pipeRadius: 0.014), "#6a8490", 0, 0.43, 0)
            ring.eulerAngles.x = .pi / 2
            let curve = add(SCNTorus(ringRadius: 0.11, pipeRadius: 0.018), "#6a8490", 0, 0.17, 0)
            curve.eulerAngles.x = .pi / 2
        case .star:
            ball(0.095, "#f3cd3f", 0, 0.25, 0)
            for angle in 0..<5 {
                let radians = CGFloat(angle) * 2 * .pi / 5
                let point = add(SCNCone(topRadius: 0, bottomRadius: 0.07, height: 0.16), "#f3cd3f",
                                sin(radians) * 0.08, 0.25 + cos(radians) * 0.08, 0)
                point.eulerAngles.z = -radians
            }
            eyes(0.27, 0.09, spacing: 0.035)
        }
    }
}
