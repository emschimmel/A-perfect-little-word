import Foundation
import GameCore
import SceneKit

/// Draw the actual map only inside the window silhouettes, behind the interior.
@MainActor
final class WalkWindowVillage {
    static let nodeName = "walkWindowVillage"
    private static let villageMask = 2
    private static let windowMask = 4
    private var state: WalkWindowVillageState?
    private weak var installedRoot: SCNNode?
    private var exterior: SCNNode?

    func invalidate() {
        installedRoot = nil
    }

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
        let hostName = isHouse ? "select:house:\(buildingID)" : "select:building:\(buildingID)"
        update(view: view, snapshot: snapshot, hostName: hostName, buildingID: buildingID,
               floor: floor, style: style, language: language, indoors: indoors)
    }

    /// The hotel is a snapshot-owned map node, not an ordinary BuildingView.
    func updateHotel(view: SCNView, snapshot: WorldSnapshot, floor: Int,
                     style: VisualStyle, language: Preferences.Language) {
        update(view: view, snapshot: snapshot, hostName: "select:__hotel__", buildingID: 0,
               floor: floor, style: style, language: language, indoors: snapshot.hotel != nil)
    }

    private func update(view: SCNView, snapshot: WorldSnapshot, hostName: String, buildingID: ID,
                        floor: Int, style: VisualStyle, language: Preferences.Language, indoors: Bool) {
        guard indoors, let scene = view.scene else {
            view.technique = nil
            state = nil
            installedRoot = nil
            SceneKitPresentationSupport.removeNode(exterior)
            exterior = nil
            return
        }
        guard let technique = Self.technique else {
            NSLog("Walk window village: SceneKit window technique could not be created")
            view.technique = nil
            SceneKitPresentationSupport.removeNode(exterior)
            exterior = nil
            state = nil
            installedRoot = nil
            return
        }
        let root = scene.rootNode
        let next = WalkWindowVillageState(
            fingerprint: Self.fingerprint(snapshot, buildingID: buildingID, hostName: hostName,
                                          floor: floor, style: style, language: language),
            hasExterior: exterior != nil)
        if state != next {
            let map = SceneBuilder(snapshot: snapshot, style: style, language: language).build()
            guard let host = map.rootNode.childNode(withName: hostName, recursively: false) else {
                NSLog("Walk window village: building %@ is absent from the map", hostName)
                SceneKitPresentationSupport.removeNode(exterior)
                exterior = nil
                state = nil
                installedRoot = nil
                view.technique = nil
                return
            }
            let origin = host.position
            let facing = host.eulerAngles.y
            host.removeFromParentNode()
            let replacement = SCNNode()
            replacement.name = Self.nodeName
            replacement.eulerAngles.y = -facing
            let scale = 1.58 / WalkAvatar.eyeHeight
            replacement.scale = SCNVector3(scale, scale, scale)
            replacement.position.y = -CGFloat(max(0, floor)) * 4
            let offset = SCNNode()
            offset.position = SCNVector3(-origin.x, 0, -origin.z)
            replacement.addChildNode(offset)
            for node in map.rootNode.childNodes where node.camera == nil && node.light == nil && node.name != "weather" {
                SceneKitPresentationSupport.removeNode(node)
                node.categoryBitMask = Self.villageMask
                node.enumerateChildNodes { child, _ in child.categoryBitMask = Self.villageMask }
                offset.addChildNode(node)
            }
            exterior = replacement
            state = WalkWindowVillageState(fingerprint: next.fingerprint, hasExterior: true)
        }
        if let exterior, exterior.parent !== root {
            SceneKitPresentationSupport.removeNode(root.childNode(withName: Self.nodeName, recursively: false))
            SceneKitPresentationSupport.removeNode(exterior)
            root.addChildNode(exterior)
        }
        if let exterior { updateActors(root: exterior, snapshot: snapshot) }
        if installedRoot !== root {
            for node in root.childNodes {
                let name = node.name ?? ""
                guard name.hasPrefix("window:") || name == "window" || name == "walkWindow",
                      let geometry = node.geometry?.copy() as? SCNGeometry else { continue }
                node.geometry = geometry
                for material in geometry.materials { material.colorBufferWriteMask = [] }
                node.categoryBitMask = Self.windowMask
                for outline in node.childNodes where outline.renderingOrder == -1 {
                    SceneKitPresentationSupport.removeNode(outline)
                }
            }
            installedRoot = root
        }
        view.pointOfView?.camera?.zFar = 5000
        view.technique = technique
    }

    private static func fingerprint(_ snapshot: WorldSnapshot, buildingID: ID, hostName: String,
                                    floor: Int, style: VisualStyle, language: Preferences.Language) -> Int {
        var hash = Hasher()
        hash.combine(buildingID)
        hash.combine(hostName)
        hash.combine(snapshot.hotel?.position)
        hash.combine(snapshot.hotel?.entranceRoad)
        hash.combine(floor)
        hash.combine(style.rawValue)
        hash.combine(language.rawValue)
        hash.combine(snapshot.season)
        FairSiteScenery.hash(snapshot, into: &hash)
        hash.combine(snapshot.fair?.isFairWeek == true)
        hash.combine(snapshot.dayProgress < 7.0 / 24 || snapshot.dayProgress >= 19.0 / 24)
        hash.combine(snapshot.roads)
        hash.combine(snapshot.squareCells)
        hash.combine(snapshot.squareFootpaths)
        hash.combine(snapshot.castleClearance)
        hash.combine(snapshot.trainStation)
        for house in snapshot.houses {
            hash.combine(house.id); hash.combine(house.position); hash.combine(house.appearance)
            hash.combine(house.immigrantLanguage); hash.combine(house.name)
        }
        for building in snapshot.buildings {
            hash.combine(building.id); hash.combine(building.position); hash.combine(building.type)
            hash.combine(building.appearance); hash.combine(building.farmType); hash.combine(building.name)
        }
        for worker in snapshot.workers {
            hash.combine(worker.id)
            hash.combine(worker.position != nil || worker.dinnerLocation == .garden)
            hash.combine(worker.isDead)
            hash.combine(worker.kind); hash.combine(worker.sex); hash.combine(worker.isTanned)
            hash.combine(worker.homeID); hash.combine(worker.dinnerLocation)
            hash.combine(worker.activity); hash.combine(worker.hasUmbrella)
            hash.combine(worker.fairSouvenir)
        }
        hash.combine(snapshot.castle.position)
        hash.combine(snapshot.castle.name)
        hash.combine(snapshot.castle.appearance)
        hash.combine(snapshot.castle.bridge)
        hash.combine(snapshot.castle.queenPosition != nil)
        hash.combine(RoyalCarriageVisual.mapPosition(for: snapshot.castle) != nil)
        hash.combine(snapshot.school)
        hash.combine(snapshot.coops)
        for animal in snapshot.animals {
            hash.combine(animal.id); hash.combine(animal.kind); hash.combine(animal.position != nil)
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

    private func updateActors(root: SCNNode, snapshot: WorldSnapshot) {
        for worker in snapshot.workers {
            guard let carrier = root.childNode(withName: "workerID:\(worker.id)", recursively: true) else {
                continue
            }
            let position: GridPoint?
            if let workerPosition = worker.position {
                position = workerPosition
            } else if worker.dinnerLocation == .garden,
                      let house = snapshot.houses.first(where: { $0.id == worker.homeID }) {
                position = house.position
            } else {
                position = nil
            }
            guard !worker.isDead, let position else {
                carrier.isHidden = true
                continue
            }
            carrier.isHidden = false
            carrier.position = SCNVector3(Float(position.x), 0, Float(position.y))
        }
        for animal in snapshot.animals {
            guard let carrier = root.childNode(withName: "animalID:\(animal.id)", recursively: true) else {
                continue
            }
            guard let position = animal.position else {
                carrier.isHidden = true
                continue
            }
            carrier.isHidden = false
            carrier.position = SCNVector3(Float(position.x), 0, Float(position.y))
        }
        if let queen = root.childNode(withName: "queen", recursively: true) {
            if let position = snapshot.castle.queenPosition {
                queen.isHidden = false
                queen.position = SCNVector3(Float(position.x), 0, Float(position.y))
            } else {
                queen.isHidden = true
            }
        }
        if let carriage = root.childNode(withName: "carriage", recursively: true) {
            if let position = RoyalCarriageVisual.mapPosition(for: snapshot.castle) {
                carriage.isHidden = false
                carriage.position = SCNVector3(Float(position.x), 0, Float(position.y))
            } else {
                carriage.isHidden = true
            }
        }
    }
}
