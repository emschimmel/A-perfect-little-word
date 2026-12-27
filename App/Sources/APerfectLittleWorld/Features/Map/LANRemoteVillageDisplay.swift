import Foundation
import GameCore
import SceneKit

@MainActor
final class LANRemoteVillageDisplay {
    private static let villageNodePrefix = "multiplayerRemoteVisual:"

    static func contains(_ node: SCNNode) -> Bool {
        var current: SCNNode? = node
        while let node = current {
            if node.name?.hasPrefix(villageNodePrefix) == true { return true }
            current = node.parent
        }
        return false
    }

    static func stationBoardVillageID(_ node: SCNNode) -> String? {
        var current: SCNNode? = node
        var isBoard = false
        while let node = current {
            if node.name == "trainStationBoard" { isBoard = true }
            if let name = node.name, name.hasPrefix(villageNodePrefix) {
                return isBoard ? String(name.dropFirst(villageNodePrefix.count)) : nil
            }
            current = node.parent
        }
        return nil
    }

    private struct Village {
        let node: SCNNode
        let fingerprint: Data
        let placement: LANRemoteVillagePlacement
        let style: VisualStyle
        let language: Preferences.Language
    }

    private var villages: [String: Village] = [:]

    func update(root: SCNNode, connection: LANRailConnection?,
                snapshots: [String: WorldSnapshot], style: VisualStyle,
                language: Preferences.Language) {
        let placements = connection?.placements() ?? []
        var active = Set<String>()
        if let connection {
            for placement in placements where placement.isConnected &&
                placement.participantID != connection.localParticipantID {
                guard let snapshot = snapshots[placement.participantID],
                      let station = snapshot.trainStation,
                      let village = connection.villages.first(where: {
                          $0.participantID == placement.participantID
                      }),
                      village.name == snapshot.villageName,
                      village.layout?.station == station.position else { continue }
                let id = placement.participantID
                let encoder = JSONEncoder()
                encoder.outputFormatting = [.sortedKeys]
                let fingerprint: Data
                do {
                    fingerprint = try encoder.encode(snapshot)
                } catch {
                    NSLog("Cannot render multiplayer village %@: %@", id, String(describing: error))
                    continue
                }
                active.insert(id)
                if let existing = villages[id], existing.fingerprint == fingerprint,
                   existing.placement == placement, existing.style == style,
                   existing.language == language {
                    if existing.node.parent !== root {
                        existing.node.removeFromParentNode()
                        root.addChildNode(existing.node)
                    }
                    continue
                }
                villages.removeValue(forKey: id)?.node.removeFromParentNode()
                let scene = SceneBuilder(snapshot: snapshot, style: style, language: language).build()
                let node = SCNNode()
                node.name = Self.villageNodePrefix + id
                let offsetX = placement.station.x - station.position.x
                let offsetY = placement.station.y - station.position.y
                node.position = SCNVector3(CGFloat(offsetX), 0, CGFloat(offsetY))
                let bounds = placement.bounds
                let ground = SCNBox(width: CGFloat(bounds.maxX - bounds.minX + 1),
                                    height: 0.02,
                                    length: CGFloat(bounds.maxY - bounds.minY + 1), chamferRadius: 0)
                ground.firstMaterial?.diffuse.contents = Palette.ground(snapshot.season)
                let groundNode = SCNNode(geometry: ground)
                groundNode.position = SCNVector3(
                    CGFloat((Double(bounds.minX) + Double(bounds.maxX)) / 2 - Double(offsetX)),
                    -0.02,
                    CGFloat((Double(bounds.minY) + Double(bounds.maxY)) / 2 - Double(offsetY)))
                node.addChildNode(groundNode)
                for child in Array(scene.rootNode.childNodes) {
                    if ["mapCamera", "mapAmbientLight", "mapSunLight", "weather",
                        "ground", "moatGround"].contains(child.name ?? "") { continue }
                    // The local ground has no cut-outs for a remote pond or moat.
                    if child.name == "pondGroup" { child.position.y += 0.065 }
                    if child.name == "castleMoatWater" { child.position.y += 0.095 }
                    child.removeFromParentNode()
                    if child.name != "bus" && child.name != "bus:1" { child.name = nil }
                    child.enumerateChildNodes { descendant, _ in
                        if !["trainStationBoard", "busModel", "busVisitor"].contains(descendant.name ?? "") &&
                            descendant.name?.hasPrefix("walkMeadowHorse:") != true {
                            descendant.name = nil
                        }
                    }
                    node.addChildNode(child)
                }
                root.addChildNode(node)
                villages[id] = Village(node: node, fingerprint: fingerprint, placement: placement,
                                       style: style, language: language)
            }
        }
        for id in Array(villages.keys) where !active.contains(id) {
            villages.removeValue(forKey: id)?.node.removeFromParentNode()
        }
        for placeholder in root.childNodes where placeholder.name == "multiplayerRemoteLayout" {
            placeholder.isHidden = active.contains { id in
                placeholder.childNode(withName: "multiplayerRemoteStation:\(id)", recursively: true) != nil
            }
        }
    }
}
