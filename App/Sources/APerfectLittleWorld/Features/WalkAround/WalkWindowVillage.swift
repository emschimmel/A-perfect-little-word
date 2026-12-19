import Foundation
import GameCore
import SceneKit

/// Draw the actual map only inside the window silhouettes, behind the interior.
@MainActor
final class WalkWindowVillage {
    static let nodeName = "walkWindowVillage"
    private static let villageMask = 2
    private static let windowMask = 4
    private var fingerprint: Int?
    private weak var installedRoot: SCNNode?

    private static let technique: SCNTechnique? = SCNTechnique(dictionary: [
        "sequence": ["windows", "village", "interior"],
        "passes": [
            "windows": [
                "draw": "DRAW_SCENE", "outputs": ["color": "COLOR", "depth": "DEPTH"],
                "includeCategoryMask": windowMask,
                "colorStates": ["clear": true, "clearColor": "sceneBackground"],
                "depthStates": ["clear": true, "enableRead": false, "enableWrite": false],
                "stencilStates": ["clear": true, "enable": true, "behavior": [
                    "function": "always", "referenceValue": 1, "pass": "replace"
                ]]
            ],
            "village": [
                "draw": "DRAW_SCENE", "outputs": ["color": "COLOR", "depth": "DEPTH"],
                "includeCategoryMask": villageMask,
                "stencilStates": ["enable": true, "behavior": [
                    "function": "equal", "referenceValue": 1, "pass": "keep"
                ]]
            ],
            "interior": [
                "draw": "DRAW_SCENE", "outputs": ["color": "COLOR", "depth": "DEPTH"],
                "excludeCategoryMask": villageMask | windowMask,
                "depthStates": ["clear": true]
            ]
        ]
    ])

    func update(view: SCNView, snapshot: WorldSnapshot, buildingID: ID, isHouse: Bool,
                floor: Int, style: VisualStyle, language: Preferences.Language, indoors: Bool) {
        guard indoors, let scene = view.scene else {
            view.technique = nil
            fingerprint = nil
            installedRoot = nil
            return
        }
        guard let technique = Self.technique else {
            NSLog("Walk window village: SceneKit window technique could not be created")
            view.technique = nil
            return
        }
        let root = scene.rootNode
        if installedRoot !== root {
            fingerprint = nil
        }
        let next = Self.fingerprint(snapshot, buildingID: buildingID, floor: floor, style: style,
                                    language: language)
        if fingerprint != next {
            let map = SceneBuilder(snapshot: snapshot, style: style, language: language).build()
            let hostName = isHouse ? "select:house:\(buildingID)" : "select:building:\(buildingID)"
            guard let host = map.rootNode.childNode(withName: hostName, recursively: false) else {
                NSLog("Walk window village: building %@ is absent from the map", hostName)
                if installedRoot !== root { view.technique = nil }
                return
            }
            let origin = host.position
            let facing = host.eulerAngles.y
            host.removeFromParentNode()
            let exterior = SCNNode()
            exterior.name = Self.nodeName
            exterior.eulerAngles.y = -facing
            let scale = 1.58 / WalkAvatar.eyeHeight
            exterior.scale = SCNVector3(scale, scale, scale)
            exterior.position.y = -CGFloat(max(0, floor)) * 4
            let offset = SCNNode()
            offset.position = SCNVector3(-origin.x, 0, -origin.z)
            exterior.addChildNode(offset)
            for node in map.rootNode.childNodes where node.camera == nil && node.light == nil && node.name != "weather" {
                node.removeFromParentNode()
                node.categoryBitMask = Self.villageMask
                node.enumerateChildNodes { child, _ in child.categoryBitMask = Self.villageMask }
                offset.addChildNode(node)
            }
            root.childNode(withName: Self.nodeName, recursively: false)?.removeFromParentNode()
            root.addChildNode(exterior)
            if installedRoot !== root {
                for node in root.childNodes {
                    let name = node.name ?? ""
                    guard name.hasPrefix("window:") || name == "window" || name == "walkWindow",
                          let geometry = node.geometry?.copy() as? SCNGeometry else { continue }
                    node.geometry = geometry
                    for material in geometry.materials { material.colorBufferWriteMask = [] }
                    node.categoryBitMask = Self.windowMask
                    for outline in node.childNodes where outline.renderingOrder == -1 {
                        outline.removeFromParentNode()
                    }
                }
                installedRoot = root
            }
            fingerprint = next
        }
        view.pointOfView?.camera?.zFar = 5000
        view.technique = technique
    }

    private static func fingerprint(_ snapshot: WorldSnapshot, buildingID: ID,
                                    floor: Int, style: VisualStyle, language: Preferences.Language) -> Int {
        var hash = Hasher()
        hash.combine(buildingID)
        hash.combine(floor)
        hash.combine(style.rawValue)
        hash.combine(language.rawValue)
        hash.combine(snapshot.season)
        hash.combine(Int(snapshot.dayProgress * 48))
        hash.combine(snapshot.roads)
        hash.combine(snapshot.squareCells)
        for house in snapshot.houses {
            hash.combine(house.id); hash.combine(house.position); hash.combine(house.appearance)
            hash.combine(house.immigrantLanguage); hash.combine(house.name)
        }
        for building in snapshot.buildings {
            hash.combine(building.id); hash.combine(building.position); hash.combine(building.type)
            hash.combine(building.appearance); hash.combine(building.farmType); hash.combine(building.name)
        }
        for worker in snapshot.workers {
            hash.combine(worker.id); hash.combine(worker.position); hash.combine(worker.isDead)
            hash.combine(worker.kind); hash.combine(worker.sex); hash.combine(worker.isTanned)
            hash.combine(worker.homeID); hash.combine(worker.dinnerLocation)
            hash.combine(worker.activity); hash.combine(worker.hasUmbrella)
        }
        hash.combine(snapshot.castle.position)
        hash.combine(snapshot.castle.name)
        hash.combine(snapshot.castle.appearance)
        hash.combine(snapshot.castle.bridge)
        hash.combine(snapshot.castle.queenPosition)
        hash.combine(snapshot.castle.carriagePosition)
        hash.combine(snapshot.school)
        hash.combine(snapshot.coops)
        for animal in snapshot.animals {
            hash.combine(animal.id); hash.combine(animal.kind); hash.combine(animal.position)
            hash.combine(animal.homeID); hash.combine(animal.chickenGroupLeaderID)
        }
        hash.combine(snapshot.gatherables)
        for item in snapshot.scavengerHunt?.searchItems ?? [] where item.buildingID == nil {
            hash.combine(item.id)
            hash.combine(item.kindKey)
            hash.combine(item.position)
            hash.combine(item.isCollected)
        }
        return hash.finalize()
    }
}
