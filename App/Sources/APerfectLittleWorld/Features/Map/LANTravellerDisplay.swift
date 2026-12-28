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
        let isTrain: Bool
        let name: String
        let skin: String
        let hair: String
        let clothes: String
        let longHair: Bool
        let posture: LANTravellerPresentation.Posture?
    }

    private struct Traveller {
        let node: SCNNode
        let appearance: Appearance
        var target: SCNVector3
    }

    private var travellers: [String: Traveller] = [:]
    private var hiddenVillageFigures: [SCNNode] = []

    func update(root: SCNNode, connection: LANRailConnection?,
                presentations: [String: LANTravellerPresentation]) {
        for node in hiddenVillageFigures { node.isHidden = false }
        hiddenVillageFigures.removeAll()
        guard let connection, let placements = connection.placements() else {
            removeAll()
            return
        }
        var active = Set<String>()
        for (sourceID, presentation) in presentations {
            guard presentation.isValid, presentation.interior == nil,
                  connection.villages.contains(where: {
                      $0.participantID == sourceID && $0.isConnected
                  }) else { continue }
            let villageID: String
            let isTrain: Bool
            switch presentation.phase {
            case .home:
                villageID = sourceID
                isTrain = false
            case .visitingPeer:
                guard let destination = presentation.villageID else { continue }
                villageID = destination
                isTrain = false
            case .travellingToPeer, .returningHome:
                villageID = sourceID
                isTrain = true
            }
            guard let x = presentation.x, let z = presentation.z,
                  let placement = placements.first(where: {
                      $0.participantID == villageID && $0.isConnected
                  }),
                  let layout = connection.villages.first(where: {
                      $0.participantID == villageID
                  })?.layout else { continue }

            let village = root.childNode(withName: "multiplayerRemoteVisual:\(villageID)", recursively: false) ??
                (villageID == connection.localParticipantID ? root : nil)
            if sourceID == villageID, case .bus(let index) = presentation.posture {
                let busName = index == 1 ? "bus:1" : "bus"
                if let passenger = village?.childNode(withName: busName, recursively: true)?
                    .childNode(withName: "busVisitor", recursively: true) {
                    passenger.isHidden = true
                    hiddenVillageFigures.append(passenger)
                }
            }
            if case .mounted(let horseID) = presentation.posture,
               let horse = village?.childNode(withName: "walkMeadowHorse:\(horseID)", recursively: true) {
                horse.isHidden = true
                hiddenVillageFigures.append(horse)
            }
            active.insert(sourceID)
            let appearance = Appearance(isTrain: isTrain, name: presentation.visitorName,
                                        skin: presentation.skinHex, hair: presentation.hairHex,
                                        clothes: presentation.clothesHex, longHair: presentation.longHair,
                                        posture: presentation.posture)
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
                if appearance.posture == nil,
                   let avatar = traveller.node.childNode(withName: WalkAvatar.nodeName, recursively: false) {
                    WalkAvatar.animateMovement(on: avatar)
                }
                traveller.target = target
            }
            traveller.node.childNode(withName: WalkAvatar.nodeName, recursively: false)?
                .eulerAngles.y = CGFloat(presentation.yaw)
            traveller.node.childNode(withName: "multiplayerTrain", recursively: false)?
                .eulerAngles.y = CGFloat(presentation.yaw)
            traveller.node.childNode(withName: "multiplayerHorse", recursively: false)?
                .eulerAngles.y = CGFloat(presentation.yaw) + .pi
            travellers[sourceID] = traveller
        }
        for id in Array(travellers.keys) where !active.contains(id) {
            travellers.removeValue(forKey: id)?.node.removeFromParentNode()
        }
    }

    private func makeNode(_ appearance: Appearance) -> SCNNode {
        let root = SCNNode()
        root.name = "multiplayerTraveller"
        if appearance.isTrain {
            root.addChildNode(makeTrain())
        } else {
            let figure = WalkAvatar.build(
                appearance: WalkInteractionAppearance(skin: Palette.color(appearance.skin),
                                                       clothes: Palette.color(appearance.clothes)),
                look: WalkAvatar.Look(hair: Palette.color(appearance.hair), longHair: appearance.longHair))
            if let posture = appearance.posture {
                for name in ["walkAvatarLeg:left", "walkAvatarLeg:right"] {
                    figure.childNode(withName: name, recursively: false)?.eulerAngles.x = .pi / 2
                }
                if case .mounted(let horseID) = posture {
                    let horse = SceneBuilder.meadowHorse(name: "", id: horseID)
                    horse.name = "multiplayerHorse"
                    horse.eulerAngles.y = .pi
                    root.addChildNode(horse)
                    figure.position.y = 0.22
                }
                if case .bus = posture {
                    figure.scale = SCNVector3(0.6, 0.6, 0.6)
                    figure.position.y = -0.084
                }
            }
            root.addChildNode(figure)
        }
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
            let mounted: Bool
            if case .mounted = appearance.posture { mounted = true } else { mounted = false }
            let height: CGFloat = appearance.isTrain || mounted ? 0.65 : 0.43
            label.position = SCNVector3(-(lower.x + upper.x) * scale / 2, height, 0)
            label.constraints = [SCNBillboardConstraint()]
            label.categoryBitMask = 1 << 20
            root.addChildNode(label)
        }
        root.categoryBitMask = 1 << 20
        return root
    }

    private func makeTrain() -> SCNNode {
        let train = SCNNode()
        train.name = "multiplayerTrain"
        func box(_ name: String, _ width: CGFloat, _ height: CGFloat, _ depth: CGFloat,
                 _ x: Float, _ y: Float, _ z: Float, _ color: String) {
            let geometry = SCNBox(width: width, height: height, length: depth, chamferRadius: 0.01)
            geometry.firstMaterial?.diffuse.contents = Palette.color(color)
            let node = SCNNode(geometry: geometry)
            node.name = name
            node.position = SCNVector3(x, y, z)
            train.addChildNode(node)
        }
        box("trainBody", 0.80, 0.20, 0.36, 0, 0.18, 0, "#765137")
        box("trainRoof", 0.82, 0.05, 0.38, 0, 0.51, 0, "#65452f")
        for x: Float in [-0.38, -0.13, 0.13, 0.38] {
            for z: Float in [-0.17, 0.17] {
                box("trainWindowPost", 0.035, 0.29, 0.025, x, 0.35, z, "#765137")
            }
        }
        for x: Float in [-0.28, 0.28] {
            for z: Float in [-0.18, 0.18] {
                let wheel = SCNCylinder(radius: 0.07, height: 0.035)
                wheel.firstMaterial?.diffuse.contents = Palette.color("#3b3b38")
                let node = SCNNode(geometry: wheel)
                node.name = "trainWheel"
                node.position = SCNVector3(x, 0.09, z)
                node.eulerAngles.x = .pi / 2
                train.addChildNode(node)
            }
        }
        return train
    }

    private func removeAll() {
        for traveller in travellers.values { traveller.node.removeFromParentNode() }
        travellers.removeAll()
    }
}
