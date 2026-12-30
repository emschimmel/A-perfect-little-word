import AppKit
import SceneKit
import SwiftUI

struct LANInteriorEnvironment {
    let villageID: String
    let travellers: [String: LANTravellerPresentation]
    let publish: (UUID, LANTravellerPresentation.Interior, SCNVector3, CGFloat, LANTravellerPresentation.Posture?) -> Void
    let finish: (UUID) -> Void
}

private struct LANInteriorEnvironmentKey: EnvironmentKey {
    static let defaultValue: LANInteriorEnvironment? = nil
}

extension EnvironmentValues {
    var lanInterior: LANInteriorEnvironment? {
        get { self[LANInteriorEnvironmentKey.self] }
        set { self[LANInteriorEnvironmentKey.self] = newValue }
    }
}

@MainActor
final class LANInteriorBridge: ObservableObject {
    private var activeID: UUID?

    func publish(_ id: UUID, action: () -> Void) {
        activeID = id
        action()
    }

    func finish(_ id: UUID, action: () -> Void) {
        guard activeID == id else { return }
        activeID = nil
        action()
    }
}

@MainActor
final class LANInteriorPresence {
    private struct Appearance: Equatable {
        let name: String
        let skin: String
        let hair: String
        let clothes: String
        let longHair: Bool
        let posture: LANTravellerPresentation.Posture?
    }

    private struct Figure {
        let node: SCNNode
        let appearance: Appearance
        var target: SCNVector3
    }

    private let id = UUID()
    private var figures: [String: Figure] = [:]
    private var timer: Timer?
    private var environment: LANInteriorEnvironment?
    private var place: LANTravellerPresentation.Interior?
    private var pose: (() -> (SCNVector3, CGFloat, LANTravellerPresentation.Posture?)?)?

    var hasSleepingFigure: Bool {
        figures.values.contains { $0.appearance.posture == .sleeping }
    }

    func update(root: SCNNode?, environment: LANInteriorEnvironment?,
                place: LANTravellerPresentation.Interior,
                pose: @escaping () -> (SCNVector3, CGFloat, LANTravellerPresentation.Posture?)?) {
        guard let root, let environment else {
            stop()
            return
        }
        self.environment = environment
        self.place = place
        self.pose = pose
        var active = Set<String>()
        for (sourceID, traveller) in environment.travellers {
            let villageID = traveller.phase == .home ? sourceID : traveller.villageID
            guard traveller.isValid, traveller.interior == place,
                  villageID == environment.villageID,
                  let x = traveller.x, let y = traveller.y, let z = traveller.z else { continue }
            active.insert(sourceID)
            let appearance = Appearance(name: traveller.visitorName, skin: traveller.skinHex,
                                        hair: traveller.hairHex, clothes: traveller.clothesHex,
                                        longHair: traveller.longHair, posture: traveller.posture)
            let target = SCNVector3(x, y - 1.58, z)
            if figures[sourceID]?.appearance != appearance {
                figures.removeValue(forKey: sourceID)?.node.removeFromParentNode()
                let node = makeFigure(appearance)
                node.position = target
                root.addChildNode(node)
                figures[sourceID] = Figure(node: node, appearance: appearance, target: target)
            }
            guard var figure = figures[sourceID] else { continue }
            if figure.node.parent !== root {
                figure.node.removeFromParentNode()
                root.addChildNode(figure.node)
                figure.node.position = target
                figure.target = target
            }
            if figure.target.x != target.x || figure.target.y != target.y || figure.target.z != target.z {
                figure.node.position = figure.node.presentation.position
                figure.node.removeAction(forKey: "remoteWalk")
                figure.node.runAction(.move(to: target, duration: 0.25), forKey: "remoteWalk")
                if appearance.posture == nil,
                   let avatar = figure.node.childNode(withName: WalkAvatar.nodeName, recursively: false) {
                    WalkAvatar.animateMovement(on: avatar)
                }
                figure.target = target
            }
            if appearance.posture != .sleeping {
                figure.node.childNode(withName: WalkAvatar.nodeName, recursively: false)?
                    .eulerAngles.y = CGFloat(traveller.yaw)
            }
            figures[sourceID] = figure
        }
        for id in Array(figures.keys) where !active.contains(id) {
            figures.removeValue(forKey: id)?.node.removeFromParentNode()
        }
        if timer == nil {
            let timer = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.report() }
            }
            self.timer = timer
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        environment?.finish(id)
        environment = nil
        pose = nil
        removeFigures()
    }

    private func report() {
        guard let environment, let place, let (position, yaw, posture) = pose?() else { return }
        environment.publish(id, place, position, yaw, posture)
    }

    private func removeFigures() {
        for figure in figures.values { figure.node.removeFromParentNode() }
        figures.removeAll()
    }

    private func makeFigure(_ appearance: Appearance) -> SCNNode {
        let root = SCNNode()
        root.name = "multiplayerTraveller"
        let avatar = WalkAvatar.build(
            appearance: WalkInteractionAppearance(skin: Palette.color(appearance.skin),
                                                   clothes: Palette.color(appearance.clothes)),
            look: WalkAvatar.Look(hair: Palette.color(appearance.hair), longHair: appearance.longHair))
        let scale = 1.58 / WalkAvatar.eyeHeight
        avatar.scale = SCNVector3(scale, scale, scale)
        if appearance.posture == .seated {
            for name in ["walkAvatarLeg:left", "walkAvatarLeg:right"] {
                avatar.childNode(withName: name, recursively: false)?.eulerAngles.x = .pi / 2
            }
        }
        if appearance.posture == .sleeping {
            avatar.eulerAngles = SCNVector3(-CGFloat.pi / 2, CGFloat.pi, 0)
        }
        root.addChildNode(avatar)
        let text = SCNText(string: appearance.name, extrusionDepth: 0)
        text.font = .systemFont(ofSize: 24, weight: .semibold)
        text.firstMaterial?.diffuse.contents = NSColor.white
        text.firstMaterial?.lightingModel = .constant
        let (lower, upper) = text.boundingBox
        let width = upper.x - lower.x
        if width > 0 {
            let textScale = min(0.004, 0.55 / width) * scale
            let label = SCNNode(geometry: text)
            label.scale = SCNVector3(textScale, textScale, textScale)
            label.position = SCNVector3(-(lower.x + upper.x) * textScale / 2, 0.43 * scale, 0)
            label.constraints = [SCNBillboardConstraint()]
            label.categoryBitMask = 1 << 20
            root.addChildNode(label)
        }
        root.categoryBitMask = 1 << 20
        return root
    }
}
