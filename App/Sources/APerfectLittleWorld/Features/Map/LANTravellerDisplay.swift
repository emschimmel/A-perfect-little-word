import AppKit
import GameCore
import SceneKit

@MainActor
final class LANTravellerDisplay {
    static func contains(_ node: SCNNode) -> Bool {
        var current: SCNNode? = node
        while let node = current {
            if node.name == "multiplayerTraveller" { return true }
            current = node.parent
        }
        return false
    }

    private struct Appearance: Equatable {
        let name: String
        let skin: String
        let hair: String
        let clothes: String
        let longHair: Bool
    }

    private struct Traveller {
        let node: SCNNode
        let appearance: Appearance
        var target: SCNVector3
    }

    private var travellers: [String: Traveller] = [:]

    func update(root: SCNNode, connection: LANRailConnection?,
                presentations: [String: LANTravellerPresentation]) {
        guard let connection, let placements = connection.placements() else {
            removeAll()
            return
        }
        var active = Set<String>()
        for (sourceID, presentation) in presentations {
            guard presentation.isValid,
                  connection.villages.contains(where: {
                      $0.participantID == sourceID && $0.isConnected
                  }) else { continue }
            let villageID: String
            switch presentation.phase {
            case .home:
                villageID = sourceID
            case .visitingPeer:
                guard let destination = presentation.villageID else { continue }
                villageID = destination
            case .travellingToPeer, .returningHome:
                continue
            }
            guard let x = presentation.x, let z = presentation.z,
                  let placement = placements.first(where: {
                      $0.participantID == villageID && $0.isConnected
                  }),
                  let layout = connection.villages.first(where: {
                      $0.participantID == villageID
                  })?.layout else { continue }

            active.insert(sourceID)
            let appearance = Appearance(name: presentation.visitorName,
                                        skin: presentation.skinHex, hair: presentation.hairHex,
                                        clothes: presentation.clothesHex, longHair: presentation.longHair)
            let target = SCNVector3(x + Double(placement.station.x - layout.station.x), presentation.y ?? 0,
                                    z + Double(placement.station.y - layout.station.y))
            if travellers[sourceID]?.appearance != appearance {
                travellers.removeValue(forKey: sourceID)?.node.removeFromParentNode()
                let node = makeNode(appearance)
                node.position = target
                root.addChildNode(node)
                travellers[sourceID] = Traveller(node: node, appearance: appearance, target: target)
            }
            guard var traveller = travellers[sourceID] else { continue }
            if traveller.node.parent !== root {
                traveller.node.removeFromParentNode()
                root.addChildNode(traveller.node)
                traveller.node.position = target
                traveller.target = target
            }
            if traveller.target.x != target.x || traveller.target.y != target.y || traveller.target.z != target.z {
                traveller.node.position = traveller.node.presentation.position
                traveller.node.removeAction(forKey: "remoteWalk")
                traveller.node.runAction(.move(to: target, duration: 0.25), forKey: "remoteWalk")
                if let avatar = traveller.node.childNode(withName: WalkAvatar.nodeName, recursively: false) {
                    WalkAvatar.animateMovement(on: avatar)
                }
                traveller.target = target
            }
            traveller.node.childNode(withName: WalkAvatar.nodeName, recursively: false)?
                .eulerAngles.y = CGFloat(presentation.yaw)
            travellers[sourceID] = traveller
        }
        for id in Array(travellers.keys) where !active.contains(id) {
            travellers.removeValue(forKey: id)?.node.removeFromParentNode()
        }
    }

    private func makeNode(_ appearance: Appearance) -> SCNNode {
        let root = SCNNode()
        root.name = "multiplayerTraveller"
        let figure = WalkAvatar.build(
            appearance: WalkInteractionAppearance(skin: Palette.color(appearance.skin),
                                                   clothes: Palette.color(appearance.clothes)),
            look: WalkAvatar.Look(hair: Palette.color(appearance.hair), longHair: appearance.longHair))
        root.addChildNode(figure)
        let text = SCNText(string: appearance.name, extrusionDepth: 0)
        text.font = .systemFont(ofSize: 24, weight: .semibold)
        text.firstMaterial?.diffuse.contents = NSColor.white
        text.firstMaterial?.lightingModel = .constant
        let (lower, upper) = text.boundingBox
        let width = upper.x - lower.x
        if width > 0 {
            let scale = min(0.004, 0.55 / width)
            let label = SCNNode(geometry: text)
            label.scale = SCNVector3(scale, scale, scale)
            label.position = SCNVector3(-(lower.x + upper.x) * scale / 2, 0.43, 0)
            label.constraints = [SCNBillboardConstraint()]
            label.categoryBitMask = 1 << 20
            root.addChildNode(label)
        }
        root.categoryBitMask = 1 << 20
        return root
    }

    private func removeAll() {
        for traveller in travellers.values { traveller.node.removeFromParentNode() }
        travellers.removeAll()
    }
}
