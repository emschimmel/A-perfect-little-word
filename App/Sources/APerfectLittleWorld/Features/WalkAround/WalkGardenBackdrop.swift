import Foundation
import GameCore
import SceneKit

@MainActor
final class WalkGardenBackdrop {
    static let nodeName = "gardenVillageBackdrop"
    private var fingerprint: Int?
    private var backdrop: SCNNode?

    func update(root: SCNNode?, snapshot: WorldSnapshot, buildingID: ID,
                style: VisualStyle, language: Preferences.Language, visible: Bool) {
        guard visible, let root else {
            SceneKitPresentationSupport.removeNode(backdrop)
            backdrop = nil
            fingerprint = nil
            return
        }
        let houseName = "select:house:\(buildingID)"
        let next = WalkWindowVillage.fingerprint(snapshot, buildingID: buildingID, hostName: houseName,
                                                 floor: -1, style: style, language: language)
        if fingerprint != next || backdrop == nil {
            let village = SceneBuilder(snapshot: snapshot, style: style, language: language).build()
            guard let house = village.rootNode.childNode(withName: houseName, recursively: false) else {
                NSLog("Walk garden: house %@ is absent from the map", String(buildingID))
                SceneKitPresentationSupport.removeNode(backdrop)
                backdrop = nil
                fingerprint = nil
                return
            }
            let gardenName = "houseGarden:\(buildingID)"
            let garden = village.rootNode.childNode(withName: gardenName, recursively: false)
            let origin = garden?.position ?? SCNVector3(
                house.position.x - sin(house.eulerAngles.y), 0,
                house.position.z - cos(house.eulerAngles.y))
            let dx = origin.x - house.position.x
            let dz = origin.z - house.position.z
            let replacement = SCNNode()
            replacement.name = Self.nodeName
            replacement.eulerAngles.y = atan2(-dx, dz)
            let scale: CGFloat = 12 / 0.84
            replacement.scale = SCNVector3(scale, scale, scale)
            let offset = SCNNode()
            offset.position = SCNVector3(-origin.x, 0, -origin.z)
            replacement.addChildNode(offset)
            for node in Array(village.rootNode.childNodes) {
                let name = node.name ?? ""
                guard node.camera == nil, node.light == nil, name != "weather",
                      name != gardenName, name != houseName,
                      name != "houseGardenPath:\(buildingID)" else { continue }
                node.removeFromParentNode()
                offset.addChildNode(node)
            }
            SceneKitPresentationSupport.removeNode(backdrop)
            backdrop = replacement
            fingerprint = next
        }
        if let backdrop {
            if backdrop.parent !== root {
                SceneKitPresentationSupport.removeNode(backdrop)
                root.addChildNode(backdrop)
            }
            WalkWindowVillage.updateActors(root: backdrop, snapshot: snapshot)
        }
    }
}
