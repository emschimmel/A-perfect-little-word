import Foundation
import GameCore
import SceneKit

enum WalkGardenBackdrop {
    static func add(to gardenView: SCNNode, snapshot: WorldSnapshot, buildingID: ID,
                    style: VisualStyle, language: Preferences.Language) {
        let village = SceneBuilder(snapshot: snapshot, style: style, language: language).build()
        let gardenName = "houseGarden:\(buildingID)"
        guard let sourceGarden = village.rootNode.childNode(withName: gardenName, recursively: false) else {
            NSLog("Walk garden: house %@ has no rendered garden", String(buildingID))
            return
        }

        let offset = SCNNode()
        offset.name = "gardenVillageBackdrop"
        offset.position = SCNVector3(gardenView.position.x - sourceGarden.position.x, 0,
                                     gardenView.position.z - sourceGarden.position.z)
        let houseName = "select:house:\(buildingID)"
        for node in Array(village.rootNode.childNodes) {
            let name = node.name ?? ""
            guard node.camera == nil, node.light == nil, name != "weather",
                  name != gardenName, name != houseName else { continue }
            node.removeFromParentNode()
            offset.addChildNode(node)
        }
        gardenView.addChildNode(offset)
    }
}
