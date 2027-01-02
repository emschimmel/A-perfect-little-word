import AppKit
import SwiftUI
import SceneKit
import GameCore
import simd

enum WalkMeadowHorseHitSelection {
    static func actionHorse(id: ID, in root: SCNNode) -> SCNNode? {
        root.childNode(withName: "walkMeadowHorseWaiting:\(id)", recursively: true)
            ?? root.childNode(withName: "walkMeadowHorse:\(id)", recursively: true)
    }

    static func resolve(firstHit: SCNNode, allHits: [SCNNode]) -> SCNNode? {
        if let horse = horseAncestor(of: firstHit) { return horse }
        guard firstHit.name == "meadowGround" || firstHit.name == "meadowGrass" else { return nil }
        return allHits.dropFirst().compactMap { horseAncestor(of: $0) }.first
    }

    static func isInMeadow(_ node: SCNNode) -> Bool {
        var current: SCNNode? = node
        while let node = current {
            let name = node.name ?? ""
            if name.hasPrefix("walkMeadow:") || name.hasPrefix("walkMeadowStable:") { return true }
            current = node.parent
        }
        return false
    }

    private static func horseAncestor(of node: SCNNode) -> SCNNode? {
        var current: SCNNode? = node
        while let node = current {
            let name = node.name ?? ""
            if name.hasPrefix("walkMeadowHorseReturning:") { return nil }
            if name.hasPrefix("walkMeadowHorse:") || name.hasPrefix("walkMeadowHorseWaiting:") {
                return node
            }
            current = node.parent
        }
        return nil
    }
}

enum WalkMeadowRideStartPosition {
    static func resolve(meadow: GridPoint, candidates: [GridPoint],
                        canOccupy: (CGFloat, CGFloat) -> Bool) -> GridPoint? {
        candidates
            .filter { $0 != meadow && canOccupy(CGFloat($0.x), CGFloat($0.y)) }
            .min { lhs, rhs in
                let lhsDistance = hypot(Double(lhs.x) - Double(meadow.x),
                                        Double(lhs.y) - Double(meadow.y))
                let rhsDistance = hypot(Double(rhs.x) - Double(meadow.x),
                                        Double(rhs.y) - Double(meadow.y))
                if lhsDistance != rhsDistance { return lhsDistance < rhsDistance }
                return lhs.y == rhs.y ? lhs.x < rhs.x : lhs.y < rhs.y
            }
    }
}

enum WalkHorseDismountPosition {
    static func resolve(from position: SCNVector3, yaw: CGFloat,
                        canMove: (CGFloat, CGFloat) -> Bool) -> SCNVector3? {
        for side: CGFloat in [1, -1] {
            let x = position.x + side * cos(yaw) * 0.4
            let z = position.z - side * sin(yaw) * 0.4
            if canMove(x, z) { return SCNVector3(x, position.y, z) }
        }
        return nil
    }
}

enum WalkAutomaticEntrance {
    static func buildingID(root: SCNNode, from: SCNVector3, to: SCNVector3) -> ID? {
        let dx = to.x - from.x, dz = to.z - from.z
        let distance = hypot(dx, dz)
        guard distance > 0 else { return nil }
        let rayEnd = SCNVector3(to.x + dx / distance * 0.11, WalkAvatar.eyeHeight,
                                to.z + dz / distance * 0.11)
        let rayStart = SCNVector3(from.x, WalkAvatar.eyeHeight, from.z)
        guard let hit = root.hitTestWithSegment(from: rayStart, to: rayEnd, options: nil).first,
              hit.node.name == "walkEntrance" else { return nil }
        var node = hit.node.parent
        while let current = node {
            for prefix in ["select:house:", "select:building:"] {
                if let name = current.name, name.hasPrefix(prefix) {
                    return ID(name.dropFirst(prefix.count))
                }
            }
            node = current.parent
        }
        return nil
    }
}

enum WalkMeadowHorseReturnRoute {
    static func resolve(from start: SCNVector3, home: SCNVector3, meadow: MeadowView,
                        collision: WalkCollision, settledCollision: WalkCollision) -> [SCNVector3]? {
        let centerX = CGFloat(meadow.position.x), centerZ = CGFloat(meadow.position.y)
        let gate = SCNVector3(centerX, 0, centerZ + MeadowAccess.gateOffset)
        let approach = SCNVector3(centerX, 0, centerZ + MeadowAccess.approachOffset)
        var candidates = [home]
        for x in -7...7 {
            for z in -7...7 {
                candidates.append(SCNVector3(centerX + CGFloat(x) * 0.05, home.y,
                                             centerZ + CGFloat(z) * 0.05))
            }
        }
        candidates.sort {
            let left = hypot($0.x - home.x, $0.z - home.z)
            let right = hypot($1.x - home.x, $1.z - home.z)
            if left != right { return left < right }
            return $0.z == $1.z ? $0.x < $1.x : $0.z < $1.z
        }
        let clearCandidates = candidates.filter { settledCollision.allows(x: $0.x, z: $0.z) }
        if let direct = clearCandidates.first(where: {
            collision.allows(x: $0.x, z: $0.z, fromX: start.x, fromZ: start.z)
        }) {
            return [start, direct]
        }
        guard collision.allows(x: gate.x, z: gate.z, fromX: approach.x, fromZ: approach.z),
              let destination = clearCandidates.first(where: {
                  collision.allows(x: $0.x, z: $0.z, fromX: gate.x, fromZ: gate.z)
              }) else { return nil }
        let approachRoute = collision.allows(x: approach.x, z: approach.z,
                                              fromX: start.x, fromZ: start.z)
            ? [start, approach] : collision.route(from: start, to: approach)
        return approachRoute.map { $0 + [gate, destination] }
    }
}

enum WalkMeadowHorseFollowRoute {
    static func resolve(from start: SCNVector3, to target: SCNVector3, meadow: MeadowView,
                        collision: WalkCollision, settledCollision: WalkCollision) -> [SCNVector3]? {
        if collision.allows(x: target.x, z: target.z, fromX: start.x, fromZ: start.z) {
            return [start, target]
        }
        let x = CGFloat(meadow.position.x), z = CGFloat(meadow.position.y)
        if abs(start.x - x) < 0.5 && abs(start.z - z) < 0.5 {
            guard let homeward = WalkMeadowHorseReturnRoute.resolve(
                from: target, home: start, meadow: meadow,
                collision: collision, settledCollision: settledCollision
            ) else { return nil }
            let outward = Array(homeward.reversed())
            guard let first = outward.first,
                  collision.allows(x: first.x, z: first.z, fromX: start.x, fromZ: start.z) else { return nil }
            return [start] + outward
        }
        return collision.route(from: start, to: target)
    }
}

enum WalkHitchingPostLayout {
    static let height = WalkAvatar.height * 0.5
    static let ringHeight = height * 0.75

    static func addPosts(to root: SCNNode, snapshot: WorldSnapshot) {
        var targets = snapshot.houses.map { ("house:\($0.id)", $0.position) } +
            snapshot.buildings.map { ("building:\($0.id)", $0.position) }
        targets.append(("castle", snapshot.castle.position))
        if let hotel = snapshot.hotel { targets.append(("hotel", hotel.position)) }
        if let station = snapshot.trainStation { targets.append(("station:\(station.id)", station.position)) }
        targets.sort { $0.0 < $1.0 }
        let personCollision = WalkCollision(root: root, visitorRadius: 0.12)
        let horseCollision = WalkCollision(root: root, visitorRadius: MeadowAccess.horseRadius)
        let directions: [(CGFloat, CGFloat)] = [
            (1, 0), (-1, 0), (0, 1), (0, -1),
            (0.707, 0.707), (-0.707, 0.707), (0.707, -0.707), (-0.707, -0.707)
        ]
        var placed: [SCNVector3] = []
        for (key, position) in targets {
            let center = SCNVector3(CGFloat(position.x), 0, CGFloat(position.y))
            let sourceName: String
            switch key {
            case "castle": sourceName = "select:__castle__"
            case "hotel": sourceName = "select:__hotel__"
            case let name where name.hasPrefix("station:"):
                sourceName = "trainStation:" + name.dropFirst("station:".count)
            default: sourceName = "select:\(key)"
            }
            guard let source = root.childNode(withName: sourceName, recursively: false) else {
                NSLog("Walk hitching post %@: building not found.", key)
                continue
            }
            let entranceNode = ["walkEntrance", "hotelEntrance", "castleEntranceTarget"]
                .compactMap { source.childNode(withName: $0, recursively: true) }.first
            let entrance: SCNVector3
            if let entranceNode {
                entrance = root.convertPosition(entranceNode.worldPosition, from: nil)
            } else if let market = source.childNode(withName: "marketNameEntrance", recursively: true) {
                entrance = market.convertPosition(SCNVector3(0, 0, 0.72), to: root)
            } else {
                entrance = source.convertPosition(SCNVector3(0, 0, 0.6), to: root)
            }
            let frontX = entrance.x - center.x, frontZ = entrance.z - center.z
            let frontDepth = hypot(frontX, frontZ)
            guard frontDepth > 0 else {
                NSLog("Walk hitching post %@: entrance has no outward direction.", key)
                continue
            }
            let front = (x: frontX / frontDepth, z: frontZ / frontDepth)
            let maxStep = key == "castle" ? 22 : 7
            var chosen: SCNVector3?
            for step in 0...maxStep {
                let radius = CGFloat(0.6) + CGFloat(step) * 0.2
                for (dx, dz) in directions {
                    let point = SCNVector3(center.x + dx * radius, 0, center.z + dz * radius)
                    let forward = (point.x - center.x) * front.x + (point.z - center.z) * front.z
                    let lateral = abs((point.x - center.x) * front.z - (point.z - center.z) * front.x)
                    guard forward > frontDepth, lateral >= 0.35 else { continue }
                    guard personCollision.allows(x: point.x, z: point.z),
                          placed.allSatisfy({ hypot($0.x - point.x, $0.z - point.z) >= 0.45 }),
                          hypot(entrance.x - point.x, entrance.z - point.z) >= 0.55,
                          directions.contains(where: {
                              horseCollision.allows(x: point.x + $0.0 * 0.6, z: point.z + $0.1 * 0.6)
                          }) else { continue }
                    chosen = point
                    break
                }
                if chosen != nil { break }
            }
            guard let chosen else {
                NSLog("Walk hitching post %@: no clear position.", key)
                continue
            }
            let post = SCNNode()
            post.name = "hitchPost:\(key)"
            post.position = chosen
            let geometry = SCNBox(width: 0.06, height: height, length: 0.06, chamferRadius: 0.006)
            geometry.firstMaterial?.diffuse.contents = Palette.color("#80583d")
            let wood = SCNNode(geometry: geometry)
            wood.position.y = height / 2
            post.addChildNode(wood)
            let ringGeometry = SCNTorus(ringRadius: 0.04, pipeRadius: 0.006)
            ringGeometry.firstMaterial?.diffuse.contents = Palette.color("#8a8f94")
            let ring = SCNNode(geometry: ringGeometry)
            ring.name = "hitchRing"
            ring.position = SCNVector3(0, ringHeight, 0.03)
            post.addChildNode(ring)
            root.addChildNode(post)
            placed.append(chosen)
        }
    }
}

enum BridgePresentation {
    static func transfer(from oldScene: SCNScene?, to newScene: SCNScene, snapshot: WorldSnapshot) {
        guard let bridge = newScene.rootNode.childNode(withName: "drawbridge", recursively: true) else { return }
        guard snapshot.castle.bridge == .opening || snapshot.castle.bridge == .closing else { return }
        let target = bridge.eulerAngles.x
        let old = oldScene?.rootNode.childNode(withName: "drawbridge", recursively: true)
        let current = old?.presentation.eulerAngles.x ?? (snapshot.castle.bridge == .opening
            ? DrawbridgeGeometry.raisedAngle : DrawbridgeGeometry.loweredAngle)
        guard abs(target - current) > 0.001 else { return }
        bridge.eulerAngles.x = current
        let sweep = DrawbridgeGeometry.loweredAngle - DrawbridgeGeometry.raisedAngle
        let duration = (Balance.realSecondsPerDay / Double(Balance.minutesPerDay)) / max(snapshot.speed, 1) * Double(abs(target - current) / sweep)
        bridge.runAction(.rotateTo(x: target, y: 0, z: 0, duration: duration), forKey: "bridgeTransition")

        // The lever arm and its red top button are one assembly. Animate that
        // assembly with the deck instead of leaving the button visually fixed.
        for side in ["castle", "bank"] {
            let name = "bridgeLever:\(side)"
            guard let lever = newScene.rootNode.childNode(withName: name, recursively: true),
                  let arm = lever.childNode(withName: "bridgeLeverArm", recursively: true) else { continue }
            let oldLever = oldScene?.rootNode.childNode(withName: name, recursively: true)
            let oldArm = oldLever?.childNode(withName: "bridgeLeverArm", recursively: true)
            let targetAngle = arm.eulerAngles.x
            let currentAngle = oldArm?.presentation.eulerAngles.x ??
                (snapshot.castle.bridge == .opening ? 0.35 : -0.35)
            guard abs(targetAngle - currentAngle) > 0.001 else { continue }
            arm.eulerAngles.x = currentAngle
            arm.runAction(.rotateTo(x: targetAngle, y: 0, z: 0, duration: max(duration, 0.18)),
                          forKey: "bridgeLeverTransition")
        }
    }
}

enum WalkCastleEntryFailure {
    case bridgeNotOpen
    case notAtApproach
}

struct MapScene: NSViewRepresentable {
    let snapshot: WorldSnapshot
    let style: VisualStyle
    @ObservedObject var preferences: Preferences
    @Binding var selection: String?
    @Binding var zoom: Double
    @Binding var rotation: Double
    let lowAngle: Bool
    let resetVersion: Int
    let panCommand: MapPanCommand
    var onManualPan: () -> Void
    var onMeadowHorseAvailability: (Set<ID>) -> Void = { _ in }
    var canWhistleFavoriteHorse = true
    var initialWalkPosition: GridPoint? = nil
    var railConnection: LANRailConnection? = nil
    var remoteSnapshots: [String: WorldSnapshot] = [:]
    var remoteTravellers: [String: LANTravellerPresentation] = [:]
    var onWalkPose: (((position: SCNVector3, yaw: CGFloat, posture: LANTravellerPresentation.Posture?)?) -> Void)? = nil
    var followWorkerID: ID? = nil
    var followQueen = false
    @ObservedObject var walk: WalkModeState
    let walkFieldOfView: Double
    let walkAppearance: WalkInteractionAppearance
    var onWalkResident: (ID) -> Void
    var onWalkResidentTooFar: () -> Void
    var onWalkTelephone: (TelephoneBoothPosition) -> Void
    var onWalkBusStop: (ID, SCNVector3) -> Void = { _, _ in }
    var onWalkTrainBoard: (String?) -> Void = { _ in }
    var fairLocalAllowed = false
    var fairVisitAllowed = false
    var remoteFairReplies: [RemoteFairActionReply] = []
    var onFairAdmission: (FairSiteView, Int) -> EngineController.FairAdmissionOutcome = { _, _ in .unavailable }
    var confirmFairAdmission: (@escaping () -> EngineController.FairAdmissionOutcome) -> Void = { _ in }
    var onFairAdmissionResult: (EngineController.FairAdmissionOutcome) -> Void = { _ in }
    var onFairEviction: (Bool) -> Void = { _ in }
    var onFairRideStart: (FairWalkAttraction, FairSiteView, Int) -> EngineController.FairRideStartOutcome = { _, _, _ in .unavailable }
    var onFairRideResult: (EngineController.FairRideStartOutcome) -> Void = { _ in }
    var onFairRideEnded: () -> Void = {}
    var onFairFood: (FairFoodStallSide, FairSiteView, Int) -> EngineController.FairFoodOutcome = { _, _, _ in .unavailable }
    var onFairFoodResult: (EngineController.FairFoodOutcome) -> Void = { _ in }
    var onWalkBusStep: () -> Bool = { true }
    var onWalkBusEnd: (VisitorBusAction.Phase) -> Bool = { _ in false }
    var onWalkBusExitFailure: () -> Void = {}
    /// Host must move the visitor to the lounge before presenting WalkHotelInterior.
    var onWalkHotel: () -> Void = {}
    var onWalkBuilding: (ID) -> Void
    var onWalkCastleEntryFailure: (WalkCastleEntryFailure) -> Void
    var onWalkEntranceFailure: () -> Void
    var onOpenBridge: () -> Void
    var onWalkModeChange: (Bool) -> Void
    var walkInteractionAllowed: Bool
    var busLookAllowed = false
    var beginWalkInteraction: () -> (WorldSnapshot, () -> Void)?
    var beginWalkSchoolBell: (ID, WalkSchoolBell.Context) -> WalkSchoolBell.Session?
    var beginWalkGathering: (GatherableView) -> WalkGatheringSession?
    var onGatheringTooFar: () -> Void
    var onGatheringUnavailable: () -> Void
    var onGatheringWalkedAway: () -> Void = {}
    var cancelStaleGathering: () -> Void
    var reportOutdoorPlacement: (Result<(map: OutdoorWalkMap, diagnostics: WalkCollision.PlacementDiagnostics), OutdoorWalkPlacementError>) -> Void
    var onWalkSearchItem: (ID) -> Void
    var onWalkAnimalInteraction: (ID, GridPoint) -> Void
    var interiorVisible: Bool
    var telephoneBoothPositions: [TelephoneBoothPosition]? = nil
    var telephoneResidentID: ID? = nil

    func makeNSView(context: Context) -> MapSceneView {
        let view = MapSceneView()
        view.allowsCameraControl = false
        view.isPlaying = false
        view.antialiasingMode = .multisampling4X
        view.audio = preferences.audio
        view.onSelect = { selection = $0 }
        view.onZoom = { zoom = $0 }
        view.onRotation = { rotation = $0 }
        view.onManualPan = onManualPan
        view.onWalkPose = onWalkPose
        view.onMeadowHorseAvailability = onMeadowHorseAvailability
        view.canWhistleFavoriteHorse = canWhistleFavoriteHorse
        view.initialWalkPosition = initialWalkPosition
        view.onWalkResident = onWalkResident
        view.onWalkResidentTooFar = onWalkResidentTooFar
        view.onWalkTelephone = onWalkTelephone
        view.onWalkBusStop = onWalkBusStop
        view.onWalkTrainBoard = onWalkTrainBoard
        view.fairLocalAllowed = fairLocalAllowed
        view.fairVisitAllowed = fairVisitAllowed
        view.onFairAdmission = onFairAdmission
        view.confirmFairAdmission = confirmFairAdmission
        view.onFairAdmissionResult = onFairAdmissionResult
        view.onFairEviction = onFairEviction
        view.onFairRideStart = onFairRideStart
        view.onFairRideResult = onFairRideResult
        view.onFairRideEnded = onFairRideEnded
        view.onFairFood = onFairFood
        view.onFairFoodResult = onFairFoodResult
        view.onWalkBusStep = onWalkBusStep
        view.onWalkBusEnd = onWalkBusEnd
        view.onWalkBusExitFailure = onWalkBusExitFailure
        view.onWalkHotel = onWalkHotel
        view.onWalkBuilding = onWalkBuilding
        view.onWalkCastleEntryFailure = onWalkCastleEntryFailure
        view.onWalkEntranceFailure = onWalkEntranceFailure
        view.onOpenBridge = onOpenBridge
        view.onWalkModeChange = onWalkModeChange
        view.beginWalkInteraction = beginWalkInteraction
        view.beginWalkSchoolBell = beginWalkSchoolBell
        view.beginWalkGathering = beginWalkGathering
        view.onGatheringTooFar = onGatheringTooFar
        view.onGatheringUnavailable = onGatheringUnavailable
        view.onGatheringWalkedAway = onGatheringWalkedAway
        view.cancelStaleGathering = cancelStaleGathering
        view.reportOutdoorPlacement = reportOutdoorPlacement
        view.onWalkSearchItem = onWalkSearchItem
        view.onWalkAnimalInteraction = onWalkAnimalInteraction
        view.isHidden = interiorVisible
        view.walkAppearance = walkAppearance
        view.busLookAllowed = busLookAllowed
        view.setWalkInputEnabled(walkInteractionAllowed)
        view.update(snapshot: snapshot, style: style, language: preferences.language,
                    railConnection: railConnection,
                    telephoneBoothPositions: telephoneBoothPositions,
                    telephoneResidentID: telephoneResidentID)
        view.updateRemoteVillages(connection: railConnection, snapshots: remoteSnapshots,
                                  style: style, language: preferences.language)
        view.updateRemoteTravellers(connection: railConnection, presentations: remoteTravellers)
        view.reportMeadowHorseAvailability()
        view.applyWalk(walk, snapshot: snapshot, fieldOfView: walkFieldOfView)
        remoteFairReplies.forEach { view.applyRemoteFairReply($0) }
        view.applyCamera(zoom: zoom, rotation: rotation, lowAngle: lowAngle, resetVersion: resetVersion)
        view.ignorePreviousPanCommand(panCommand)
        view.follow(id: followWorkerID, snapshot: snapshot)
        view.setQueenFollow(followQueen, snapshot: snapshot)
        view.isPlaying = !interiorVisible
        return view
    }

    func updateNSView(_ view: MapSceneView, context: Context) {
        view.onSelect = { selection = $0 }
        view.audio = preferences.audio
        view.onZoom = { zoom = $0 }
        view.onRotation = { rotation = $0 }
        view.onManualPan = onManualPan
        view.onWalkPose = onWalkPose
        view.onMeadowHorseAvailability = onMeadowHorseAvailability
        view.canWhistleFavoriteHorse = canWhistleFavoriteHorse
        view.initialWalkPosition = initialWalkPosition
        view.onWalkResident = onWalkResident
        view.onWalkResidentTooFar = onWalkResidentTooFar
        view.onWalkTelephone = onWalkTelephone
        view.onWalkBusStop = onWalkBusStop
        view.onWalkTrainBoard = onWalkTrainBoard
        view.fairLocalAllowed = fairLocalAllowed
        view.fairVisitAllowed = fairVisitAllowed
        view.onFairAdmission = onFairAdmission
        view.confirmFairAdmission = confirmFairAdmission
        view.onFairAdmissionResult = onFairAdmissionResult
        view.onFairEviction = onFairEviction
        view.onFairRideStart = onFairRideStart
        view.onFairRideResult = onFairRideResult
        view.onFairRideEnded = onFairRideEnded
        view.onFairFood = onFairFood
        view.onFairFoodResult = onFairFoodResult
        view.onWalkBusStep = onWalkBusStep
        view.onWalkBusEnd = onWalkBusEnd
        view.onWalkBusExitFailure = onWalkBusExitFailure
        view.onWalkHotel = onWalkHotel
        view.onWalkBuilding = onWalkBuilding
        view.onWalkCastleEntryFailure = onWalkCastleEntryFailure
        view.onWalkEntranceFailure = onWalkEntranceFailure
        view.onOpenBridge = onOpenBridge
        view.onWalkModeChange = onWalkModeChange
        view.beginWalkInteraction = beginWalkInteraction
        view.beginWalkSchoolBell = beginWalkSchoolBell
        view.beginWalkGathering = beginWalkGathering
        view.onGatheringTooFar = onGatheringTooFar
        view.onGatheringUnavailable = onGatheringUnavailable
        view.onGatheringWalkedAway = onGatheringWalkedAway
        view.cancelStaleGathering = cancelStaleGathering
        view.reportOutdoorPlacement = reportOutdoorPlacement
        view.onWalkSearchItem = onWalkSearchItem
        view.onWalkAnimalInteraction = onWalkAnimalInteraction
        if interiorVisible != view.isHidden { view.invalidatePendingMotion() }
        if interiorVisible { view.isPlaying = false }
        view.isHidden = interiorVisible
        view.walkAppearance = walkAppearance
        view.busLookAllowed = busLookAllowed
        view.setWalkInputEnabled(walkInteractionAllowed)
        if !walkInteractionAllowed {
            view.finishWalkInteraction()
            view.finishWalkGathering()
        }
        preferences.audio.setFeastMusicActive(
            !interiorVisible && snapshot.feast?.decorationsAndMusicActive == true &&
                !snapshot.isPaused
        )
        // Catch up to the latest snapshot when the outdoor map becomes visible.
        if !interiorVisible || view.scene == nil {
            view.update(snapshot: snapshot, style: style, language: preferences.language,
                        railConnection: railConnection,
                        telephoneBoothPositions: telephoneBoothPositions,
                        telephoneResidentID: telephoneResidentID)
            view.updateRemoteVillages(connection: railConnection, snapshots: remoteSnapshots,
                                      style: style, language: preferences.language)
            view.updateRemoteTravellers(connection: railConnection, presentations: remoteTravellers)
        }
        view.reportMeadowHorseAvailability()
        view.validateWalkGathering()
        view.applyWalk(walk, snapshot: snapshot, fieldOfView: walkFieldOfView)
        remoteFairReplies.forEach { view.applyRemoteFairReply($0) }
        view.applyCamera(zoom: zoom, rotation: rotation, lowAngle: lowAngle, resetVersion: resetVersion)
        view.applyPanCommand(panCommand)
        view.follow(id: followWorkerID, snapshot: snapshot)
        view.setQueenFollow(followQueen, snapshot: snapshot)
        if !interiorVisible && !view.isPlaying { view.isPlaying = true }
    }

    static func dismantleNSView(_ view: MapSceneView, coordinator: ()) {
        view.audio?.setFeastMusicActive(false)
        view.finishWalkInteraction()
        view.finishWalkGathering()
        view.finishWalkSchoolBell()
        view.stopWalkPresentation()
        view.stopTelephonePresentation()
    }
}

struct MapPanCommand {
    var version = 0
    var dx: CGFloat = 0
    var dy: CGFloat = 0
}

final class MapSceneView: SCNView, SCNSceneRendererDelegate {
    private let remoteVillages = LANRemoteVillageDisplay()
    private let remoteTravellers = LANTravellerDisplay()
    var onWalkPose: (((position: SCNVector3, yaw: CGFloat, posture: LANTravellerPresentation.Posture?)?) -> Void)?
    private var walkPoseTimer: Timer?
    var onSelect: ((String?) -> Void)?
    var onMeadowHorseAvailability: ((Set<ID>) -> Void)?
    var initialWalkPosition: GridPoint?
    var audio: GameAudio?
    var onZoom: ((Double) -> Void)?
    var onRotation: ((Double) -> Void)?
    var onManualPan: (() -> Void)?
    var onWalkResident: ((ID) -> Void)?
    var onWalkResidentTooFar: (() -> Void)?
    var onWalkTelephone: ((TelephoneBoothPosition) -> Void)?
    var onWalkBusStop: ((ID, SCNVector3) -> Void)?
    var onWalkTrainBoard: ((String?) -> Void)?
    var fairLocalAllowed = false
    var fairVisitAllowed = false
    var onFairAdmission: ((FairSiteView, Int) -> EngineController.FairAdmissionOutcome)?
    var confirmFairAdmission: ((@escaping () -> EngineController.FairAdmissionOutcome) -> Void)?
    var onFairAdmissionResult: ((EngineController.FairAdmissionOutcome) -> Void)?
    var onFairEviction: ((Bool) -> Void)?
    var onFairRideStart: ((FairWalkAttraction, FairSiteView, Int) -> EngineController.FairRideStartOutcome)?
    var onFairRideResult: ((EngineController.FairRideStartOutcome) -> Void)?
    var onFairRideEnded: (() -> Void)?
    var onFairFood: ((FairFoodStallSide, FairSiteView, Int) -> EngineController.FairFoodOutcome)?
    var onFairFoodResult: ((EngineController.FairFoodOutcome) -> Void)?
    var onWalkBusStep: (() -> Bool)?
    var onWalkBusEnd: ((VisitorBusAction.Phase) -> Bool)?
    var onWalkBusExitFailure: (() -> Void)?
    var onWalkBuilding: ((ID) -> Void)?
    var onWalkHotel: (() -> Void)?
    var onWalkCastleEntryFailure: ((WalkCastleEntryFailure) -> Void)?
    var onWalkEntranceFailure: (() -> Void)?
    var onOpenBridge: (() -> Void)?
    var onWalkModeChange: ((Bool) -> Void)?
    var beginWalkInteraction: (() -> (WorldSnapshot, () -> Void)?)?
    var beginWalkSchoolBell: ((ID, WalkSchoolBell.Context) -> WalkSchoolBell.Session?)?
    var beginWalkGathering: ((GatherableView) -> WalkGatheringSession?)?
    var onGatheringTooFar: (() -> Void)?
    var onGatheringUnavailable: (() -> Void)?
    var onGatheringWalkedAway: (() -> Void)?
    var cancelStaleGathering: (() -> Void)?
    var reportOutdoorPlacement: ((Result<(map: OutdoorWalkMap, diagnostics: WalkCollision.PlacementDiagnostics), OutdoorWalkPlacementError>) -> Void)?
    var onWalkSearchItem: ((ID) -> Void)?
    var onWalkAnimalInteraction: ((ID, GridPoint) -> Void)?
    var walkAppearance = WalkInteractionAppearance(skin: Palette.color("#c98e65"),
                                                   clothes: Palette.color("#66819e"))
    private var releaseInteraction: (() -> Void)?
    private let walkInteraction = WalkInteraction()
    private let walkGathering = WalkGathering()
    private var gatheringSession: WalkGatheringSession?
    private var gatheringTimer: Timer?
    private var lastPersistedGatheringSecond: Int?
    private var interactionTimer: Timer?
    struct MeadowHorseReturn {
        let horse: SCNNode
        let home: SCNVector3
        var nextAttempt: TimeInterval
        var lastUpdate: TimeInterval
        var route: [SCNVector3] = []
        var nextPoint = 0
        var reportedFailure = false

        mutating func sendHome(now: TimeInterval) {
            nextAttempt = now
            reportedFailure = false
        }
    }
    private var meadowHorseReturns: [ID: MeadowHorseReturn] = [:]
    private struct MeadowHorseFollower {
        let id: ID
        let horse: SCNNode
        let home: SCNVector3
        var route: [SCNVector3] = []
        var nextPoint = 0
        var nextPlan: TimeInterval = 0
        var lastUpdate: TimeInterval
        var target: SCNVector3?
        var reportedFailure = false
        var collision: WalkCollision?
        var candidateOffset = 0
    }
    private var meadowHorseFollower: MeadowHorseFollower?
    private struct TiedMeadowHorse {
        let horse: SCNNode
        let home: SCNVector3
        let postName: String
        let rope: SCNNode
    }
    private var tiedMeadowHorses: [ID: TiedMeadowHorse] = [:]
    var canWhistleFavoriteHorse = true
    private var meadowHorseReturnTimer: Timer?
    private var interactionSnapshot: WorldSnapshot?
    private var schoolBellRun: WalkSchoolBellRun?
    private var schoolBellTimer: Timer?
    private var schoolBellPlaybackID: UUID?
    private var interactionTelephoneBooths: [TelephoneBoothPosition] = []
    private var castleBuildingID: ID?
    private var castleBridge: DrawbridgeState = .closed
    private var bridgeEscapeAvailable = false
    private var castleMapPosition: GridPoint?
    private var lastData: Data?
    // Only the fields consumed by SceneBuilder's outdoor presentation belong
    // here. Moving positions and simulation-only counters still update below,
    // without forcing the entire scene to be reconstructed every minute.
    private struct WalkSceneKey: Equatable {
        struct House: Equatable {
            let id: ID; let name: String; let level: Int; let position: GridPoint
            let appearance: BuildingAppearance; let immigrantLanguage: String?
        }
        struct Building: Equatable {
            let id: ID; let name: String?; let level: Int; let position: GridPoint
            let appearance: BuildingAppearance; let type: BuildingType; let farmType: FarmType?
        }
        struct Worker: Equatable {
            let id: ID; let sex: Sex; let kind: WorkerKind; let age: Int?
            let isDead: Bool; let isOutdoors: Bool; let homeID: ID?
            let insideBuildingID: ID?; let dinnerLocation: DinnerLocation?
            let hasUmbrella: Bool; let isTanned: Bool
            let activity: WorkerActivity; let hasMovingRoute: Bool
            let fairSouvenir: FairSouvenirKind?
        }
        struct Animal: Equatable {
            let id: ID; let kind: AnimalKind; let isOutdoors: Bool
        }
        struct Coop: Equatable {
            let buildingID: ID; let animals: [CoopAnimalView]
        }
        struct FeastStall: Equatable {
            let id: ID; let sellerID: ID; let position: GridPoint
            let isFoodStall: Bool; let item: String?; let remaining: Int
        }
        struct FairStaff: Equatable {
            let side: FairFoodStallSide; let staffID: ID
            let isStaffed: Bool; let isOpen: Bool?; let residentID: ID?
        }
        let roads: [GridPoint]; let squareCells: [GridPoint]; let squareFootpaths: [GridPoint]
        let castleClearance: [GridPoint]
        let houses: [House]; let buildings: [Building]; let trainStation: TrainStationView?
        let workers: [Worker]
        let animals: [Animal]; let coops: [Coop]; let gatherables: [GatherableView]
        let searchItems: [ScavengerSearchItemState]; let schoolID: ID?
        let busStation: GridPoint?; let busStops: [BusStopView]; let busPassenger: Bool
        let busResidentPassengers: [ID]
        let busVisitorIndex: Int?; let secondBusPassengers: [ID]
        let hotelPosition: GridPoint?; let hotelEntranceRoad: GridPoint?
        let restaurantDinners: [RestaurantDinnerView]
        let feastDay: Int?; let feastStalls: [FeastStall]
        let feastQueenPosition: GridPoint?; let feastJesterPosition: GridPoint?
        let season: SeasonView; let isNight: Bool; let usesNightLights: Bool
        let showsFeastDecorations: Bool; let showsFairDecorations: Bool; let fairSite: FairSiteView?
        let fairStaff: [FairStaff]
        let fairStallProducts: [FairFoodStallProductView]
        let fairAttractionNames: FairAttractionNames?
        let speed: Double
        let castleID: ID; let castleName: String; let castlePosition: GridPoint
        let castleAppearance: BuildingAppearance; let bridge: DrawbridgeState
        let queenOutdoors: Bool; let carriageOutdoors: Bool
        let railConnection: LANRailConnection?
    }
    private var lastWalkSceneKey: WalkSceneKey?
    private var lastFingerprintWasWalking: Bool?
    private struct LampLayoutKey: Equatable {
        let roads: [GridPoint]; let squareCells: [GridPoint]
        let houseCount: Int; let buildingCount: Int
        let busStops: [BusStopView]
        let meadowPositions: [GridPoint]
    }
    private var lastLampLayoutKey: LampLayoutKey?
    private var lampPositions: [SidewalkLocation] = []
    private var lastStyle: VisualStyle?
    private var lastLanguage: Preferences.Language?
    private var lastTelephoneBoothPositions: [TelephoneBoothPosition]?
    private var lastTelephoneResidentID: ID?
    private var telephoneTimer: Timer?
    private weak var telephonePose: SCNNode?
    private var lastWeather: Weather?
    private var lastPondFrozen: Bool?
    private var lastPondSwimmers: Bool?
    private var lastPondCastlePosition: GridPoint?
    private struct RouteMotion {
        let position: GridPoint
        let route: [GridPoint]
        let progress: Double
        let stepMinutes: [Double]
        let isDelayed: Bool
        var baselineTime: TimeInterval?
        let speed: Double
        let isPaused: Bool
        var prefersSidewalk = false
        var sidewalkRoads: Set<GridPoint> = []
        var sidewalkFixtures: Set<SidewalkLocation> = []
        var projectedRoute: [WorkerRouteInterpolator.Position] = []
        var chickenID: ID? = nil
        var chickenLeaderID: ID? = nil
        var chickenRank: Int = 0
        var simulationMinute: Double = 0
        var chickenOffsetX: Double = 0
        var chickenOffsetZ: Double = 0
    }
    // Transient drawing state only: neither the trail nor these positions are
    // simulation locations, and nothing here is saved.
    private struct ChickenPoint {
        var x: Double
        var z: Double
    }
    private struct ChickenDisplay {
        var position: ChickenPoint
        var heading: Double = 0
    }
    private var chickenDisplays: [ID: ChickenDisplay] = [:]
    private var chickenTrails: [ID: [ChickenPoint]] = [:]
    private var chickenFrameTime: TimeInterval?
    private var chickenSnapshotMinute: Double?
    private var visualMinute = 0.0
    private var visualSpeed = 1.0
    private var visualPaused = false
    private var visualBaseline: TimeInterval?
    // Gait follows actual rendered distance, not a separately guessed route
    // speed. This also keeps pre-change saved journeys at their old pace.
    private struct WalkingGait {
        var position: WorkerRouteInterpolator.Position
        var distance: Double = 0
    }
    private var walkingGaits: [String: WalkingGait] = [:]
    private let weatherTraces = WeatherTraces()
    private var footprintDistance: [String: Double] = [:]
    private struct PuddleStomp {
        var position: WorkerRouteInterpolator.Position
        var elapsed = 0.0
    }
    private var childNames: Set<String> = []
    private var puddleStomps: [String: PuddleStomp] = [:]
    private var visitedPuddles: [String: SCNNode] = [:]
    private var puddleFrameTime: TimeInterval?
    private var snowballClock = 0.0
    private var nextSnowballTime = 3.0
    private var snowballThrowIndex = 0
    private struct SnowballThrow {
        var elapsed = 0.0
        let direction: CGFloat
    }
    private var snowballThrows: [String: SnowballThrow] = [:]
    private var motions: [String: RouteMotion] = [:]
    private let motionLock = NSLock()
    private var motionGeneration = 0
    private var motionUpdatePending = false
    private var motionPaused = false
    private var motionNeedsBaseline = false
    private var mouseStart: NSPoint?
    private var lastMouse: NSPoint?
    private var dragged = false
    private var followID: ID?
    private var isFollowingQueen = false
    private var isMap = false
    private var rotation = 0.0
    private var lowAngle = false
    private var resetVersion = 0
    private var panVersion = 0
    private var initialTarget: SCNVector3?
    private var walking = false
    var busLookAllowed = false
    private var busEndPending = false
    private var busExitReported = false
    private var walkInputEnabled = false
    private var walkState: WalkModeState?
    private let meadowPetting = WalkStablePetting()
    private var mountedHorseNode: SCNNode?
    private var automaticEntrancePending = false
    private var meadowHorseHomes: [ID: SCNVector3] = [:]
    private var mountedHorseRideActive = false
    private var mountedHorseRideID: ID?
    private var lastReportedUnavailableMeadowHorseIDs: Set<ID>?
    private var appliedCarriageExitVersion = 0
    private var lastWalkInputFocusVersion: Int?
    private var walkCommandVersion = 0
    private var walkPosition = SCNVector3Zero
    private var walkRailConnection: LANRailConnection?
    // A missing connection after a multiplayer session is not proof that all
    // trains have stopped. Keep this uncertainty for this map's lifetime.
    private var hasSeenWalkRailContext = false
    // Historical geometry only: never use this as a live connection or grant.
    private var lastWalkRailConnection: LANRailConnection?
    private var lastWalkMultiplayerActive = false
    private var fairVisit: (site: FairSiteView, day: Int)?
    private var fairPendingAdmission: (id: UUID, site: FairSiteView, day: Int, sent: Bool)?
    private var fairRide: WalkFairRide?
    private var fairPendingRide: (id: UUID, attraction: FairWalkAttraction, site: FairSiteView,
                                  day: Int, ride: WalkFairRide)?
    private var fairPendingFood: (id: UUID, sent: Bool)?
    private var fairRideReservation: UUID?
    private weak var fairRideReservationOwner: WalkModeState?
    private var fairResidentRiderPoses: [ID: FairRideNodeBuilder.FairResidentRiderPose] = [:]
    private var fairRideTimer: Timer?
    private var fairRideLastTime: TimeInterval?
    private var walkYaw: CGFloat = 0
    private var walkPitch: CGFloat = 0
    private var busCameraActive = false
    private var busCameraYawOffset: CGFloat = 0
    private var busCameraWorldYaw: CGFloat = 0
    private var parkSeat: (name: String, yaw: CGFloat, pitch: CGFloat)?
    private var savedMapTransform = SCNMatrix4Identity
    private var savedOrthographic = true
    private var savedFieldOfView: CGFloat = 60
    private var savedNear: CGFloat = 1
    private let heldKeys = WalkHeldKeys()
    private var walkCollision: WalkCollision?
    private var walkJumpVersion = 0
    private var walkJumpStart: TimeInterval?
    private var walkJumpStartPosition: SCNVector3?
    private var walkJumpTimer: Timer?
    private var walkAvatar: SCNNode?
    private var walkAvatarKey = ""
    private let pausedWalkGait = WalkPausedGait()
    var minimumZoom: Double = 9 / 1.7
    var maximumZoom: Double = 900
    static let initialZoom = 7.5
    static let mapMinimumZoom = 1.5
    static let mapMaximumZoom = 900.0

    static func sliderValue(for scale: Double) -> Double {
        1 - log(scale / mapMinimumZoom) / log(mapMaximumZoom / mapMinimumZoom)
    }

    static func zoomScale(for slider: Double) -> Double {
        mapMinimumZoom * pow(mapMaximumZoom / mapMinimumZoom, 1 - min(1, max(0, slider)))
    }

    func updateRemoteVillages(connection: LANRailConnection?, snapshots: [String: WorldSnapshot],
                              style: VisualStyle, language: Preferences.Language) {
        guard let root = scene?.rootNode else { return }
        remoteVillages.update(root: root, connection: connection, snapshots: snapshots,
                              style: style, language: language)
    }

    func updateRemoteTravellers(connection: LANRailConnection?,
                                presentations: [String: LANTravellerPresentation]) {
        guard let root = scene?.rootNode else { return }
        remoteTravellers.update(root: root, connection: connection, presentations: presentations)
    }

    func update(snapshot: WorldSnapshot, style: VisualStyle, language: Preferences.Language = .defaultLanguage,
                railConnection: LANRailConnection? = nil,
                telephoneBoothPositions: [TelephoneBoothPosition]? = nil,
                telephoneResidentID: ID? = nil) {
        walkRailConnection = railConnection
        if let railConnection {
            hasSeenWalkRailContext = true
            lastWalkRailConnection = railConnection
        }
        if let pending = fairPendingAdmission,
           !fairVisitAllowed || snapshot.fair?.isOpen != true ||
            snapshot.day != pending.day || FairSiteScenery.site(in: snapshot) != pending.site {
            fairPendingAdmission = nil
        }
        let revokedFairVisit: FairSiteView?
        if let visit = fairVisit,
           !fairVisitAllowed || snapshot.fair?.isOpen != true ||
            snapshot.day != visit.day || FairSiteScenery.site(in: snapshot) != visit.site {
            revokedFairVisit = visit.site
            fairVisit = nil
            fairPendingFood = nil
            stopFairRide()
        } else {
            revokedFairVisit = nil
        }
        audio?.setFeastMusicActive(
            !isHidden && snapshot.feast?.decorationsAndMusicActive == true && !snapshot.isPaused
        )
        audio?.updateAmbient(snapshot: snapshot, isVisible: !isHidden)
        let previousSeason = interactionSnapshot?.season.season
        interactionSnapshot = snapshot
        childNames = Set(snapshot.workers.filter { $0.kind == .child && !$0.isDead && $0.position != nil }
            .map { "workerID:\($0.id)" })
        weatherTraces.configure(snapshot: snapshot)
        let boothPositions = telephoneBoothPositions ?? TelephoneBoothLayout.positions(in: snapshot)
        interactionTelephoneBooths = boothPositions
        let fingerprintChanged: Bool
        if walking {
            let key = walkSceneKey(snapshot, railConnection: railConnection)
            fingerprintChanged = lastFingerprintWasWalking != true || key != lastWalkSceneKey
            lastWalkSceneKey = key
        } else {
            let data = mapSceneFingerprintData(snapshot, railConnection: railConnection)
            fingerprintChanged = lastFingerprintWasWalking != false || data != lastData
            lastData = data
        }
        lastFingerprintWasWalking = walking
        let shouldRebuildScene = revokedFairVisit != nil || fingerprintChanged || style != lastStyle || language != lastLanguage ||
            boothPositions != lastTelephoneBoothPositions ||
            telephoneResidentID != lastTelephoneResidentID || scene == nil
        let wasBridgeOpen = castleBridge == .open
        let isBridgeOpen = snapshot.castle.bridge == .open
        let bridgePassabilityChanged = wasBridgeOpen != isBridgeOpen
        if walking && wasBridgeOpen && !isBridgeOpen {
            bridgeEscapeAvailable = WalkBridgePassage.isOnDeck(visitor: walkPosition,
                                                                 castle: snapshot.castle.position)
        } else if isBridgeOpen {
            bridgeEscapeAvailable = false
        }
        castleBuildingID = snapshot.castle.id
        castleBridge = snapshot.castle.bridge
        castleMapPosition = snapshot.castle.position
        let sameStyle = style == lastStyle
        lastStyle = style
        lastLanguage = language
        lastTelephoneBoothPositions = boothPositions
        lastTelephoneResidentID = telephoneResidentID
        let currentScene = scene
        let previousCamera = pointOfView
        let newScene: SCNScene
        if shouldRebuildScene {
            newScene = SceneBuilder(snapshot: snapshot, style: style,
                                    telephoneBoothPositions: boothPositions, language: language,
                                    railConnection: railConnection).build()
        } else if let currentScene {
            newScene = currentScene
        } else {
            return
        }
        let phonePose = shouldRebuildScene
            ? TelephonePhonePresentation.install(in: newScene.rootNode, snapshot: snapshot,
                                                 residentID: telephoneResidentID)
            : nil
        if shouldRebuildScene, let schoolBellRun {
            let school = newScene.rootNode.childNode(
                withName: "select:building:\(schoolBellRun.schoolID)", recursively: false)
            let bell = school?.childNode(withName: "schoolExteriorBell", recursively: true)
            if let bell,
               schoolBellRun.rebind(schoolID: schoolBellRun.schoolID,
                                    context: .exterior, root: currentScene?.rootNode ?? newScene.rootNode,
                                    bell: bell) {
            } else {
                finishWalkSchoolBell()
            }
        }
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        if shouldRebuildScene, sameStyle, previousSeason == .autumn, snapshot.season.season == .autumn,
           let previousRoot = currentScene?.rootNode {
            for marker in newScene.rootNode.childNodes where marker.name?.hasPrefix("gatherableID:") == true {
                guard let name = marker.name,
                      let previous = previousRoot.childNode(withName: name, recursively: false),
                      previous.position.x == marker.position.x, previous.position.z == marker.position.z,
                      let oldLeaves = previous.childNode(withName: "autumnWindLeaves", recursively: true),
                      let newLeaves = marker.childNode(withName: "autumnWindLeaves", recursively: true),
                      let parent = newLeaves.parent else { continue }
                oldLeaves.removeFromParentNode()
                newLeaves.removeFromParentNode()
                parent.addChildNode(oldLeaves)
            }
        }
        // Snapshots arrive frequently. Keep existing precipitation alive instead of
        // restarting the particle system before its particles reach the ground.
        if shouldRebuildScene, lastWeather == snapshot.season.weather,
           let previous = currentScene?.rootNode.childNode(withName: "weather", recursively: false),
           let replacement = newScene.rootNode.childNode(withName: "weather", recursively: false) {
            previous.removeFromParentNode()
            replacement.removeFromParentNode()
            newScene.rootNode.addChildNode(previous)
        }
        let keepPond = sameStyle && lastWeather == snapshot.season.weather &&
            lastPondFrozen == snapshot.season.isPondFrozen &&
            lastPondSwimmers == snapshot.season.hasPondSwimmers &&
            lastPondCastlePosition == snapshot.castle.position &&
            currentScene?.rootNode.childNode(withName: "pondGroup", recursively: false) != nil
        if shouldRebuildScene {
            lastWeather = snapshot.season.weather
            lastPondFrozen = snapshot.season.isPondFrozen
            lastPondSwimmers = snapshot.season.hasPondSwimmers
            lastPondCastlePosition = snapshot.castle.position
            let camera = newScene.rootNode.childNode(withName: "mapCamera", recursively: false)
            isMap = true
            minimumZoom = Self.mapMinimumZoom
            if initialTarget == nil, let camera {
                initialTarget = SCNVector3(camera.position.x - 18, 0, camera.position.z - 25)
            }
            if let oldCamera = pointOfView, let camera {
                camera.position = oldCamera.position
                camera.camera?.orthographicScale = oldCamera.camera?.orthographicScale ?? 9
            }
        }
        let sidewalkRoads = Set(snapshot.roads)
        let booths = Set(interactionTelephoneBooths)
        let lampKey = LampLayoutKey(roads: snapshot.roads, squareCells: snapshot.squareCells,
                                    houseCount: snapshot.houses.count, buildingCount: snapshot.buildings.count,
                                    busStops: snapshot.busService?.stops ?? [],
                                    meadowPositions: snapshot.meadows.map(\.position))
        if lampKey != lastLampLayoutKey {
            lampPositions = StreetLampLayout.positions(in: snapshot)
            lastLampLayoutKey = lampKey
        }
        let busFixtures = (snapshot.busService?.stops ?? []).map {
            SidewalkLocation(road: $0.road, offsetX: $0.offsetX, offsetY: $0.offsetY)
        }
        let sidewalkFixtures = booths.union(lampPositions).union(busFixtures)
        let queenMotion: [(String, RouteMotion)] =
            (snapshot.feast?.queenPosition ?? snapshot.castle.queenPosition).map { position in
            [("queen", RouteMotion(position: position,
                route: snapshot.feast == nil ? snapshot.castle.queenRoute ?? [] : [],
                progress: snapshot.feast == nil ? snapshot.castle.queenRouteProgress ?? 0 : 0,
                stepMinutes: snapshot.feast == nil ? snapshot.castle.queenRouteStepMinutes ?? [] : [],
                isDelayed: false, baselineTime: nil, speed: snapshot.speed, isPaused: snapshot.isPaused,
                prefersSidewalk: true, sidewalkRoads: sidewalkRoads, sidewalkFixtures: sidewalkFixtures))]
        } ?? []
        let carriageMotion: [(String, RouteMotion)] = {
            guard let position = RoyalCarriageVisual.mapPosition(for: snapshot.castle) else { return [] }
            return [("carriage", RouteMotion(position: position, route: snapshot.castle.carriageRoute ?? [],
                progress: snapshot.castle.carriageRouteProgress ?? 0,
                stepMinutes: snapshot.castle.carriageRouteStepMinutes ?? [],
                isDelayed: false, baselineTime: nil, speed: snapshot.speed, isPaused: snapshot.isPaused))]
        }()
        let busMotion: [(String, RouteMotion)] = snapshot.busService.map { bus in
            var result = [("bus", RouteMotion(position: bus.position, route: bus.route,
                progress: bus.routeProgress, stepMinutes: bus.routeStepMinutes,
                isDelayed: false, baselineTime: nil, speed: snapshot.speed, isPaused: snapshot.isPaused,
                prefersSidewalk: false))]
            if let second = bus.secondBus {
                result.append(("bus:1", RouteMotion(position: second.position, route: second.route,
                    progress: second.routeProgress, stepMinutes: second.routeStepMinutes,
                    isDelayed: false, baselineTime: nil, speed: snapshot.speed, isPaused: snapshot.isPaused,
                    prefersSidewalk: false)))
            }
            return result
        } ?? []
        let birds = snapshot.animals.filter { [.rooster, .hen, .chick].contains($0.kind) && $0.position != nil }
        let minute = Double(snapshot.day) * 1440 + snapshot.dayProgress * 1440
        visualMinute = minute
        visualSpeed = snapshot.speed
        visualPaused = snapshot.isPaused
        visualBaseline = nil
        if let previous = chickenSnapshotMinute, minute < previous {
            chickenDisplays.removeAll()
            chickenTrails.removeAll()
            chickenFrameTime = nil
        }
        chickenSnapshotMinute = minute
        let birdIDs = Set(birds.map(\.id))
        chickenDisplays = chickenDisplays.filter { birdIDs.contains($0.key) }
        let leaders = Set(birds.compactMap(\.chickenGroupLeaderID))
        chickenTrails = chickenTrails.filter { leaders.contains($0.key) }
        let groups = Dictionary(grouping: birds.filter { $0.chickenGroupLeaderID != nil },
                                by: { $0.chickenGroupLeaderID! })
        var chickenRanks: [ID: Int] = [:]
        for (leader, members) in groups {
            let followers = members.filter { $0.id != leader }.sorted { $0.id < $1.id }
            for (index, bird) in followers.enumerated() { chickenRanks[bird.id] = index + 1 }
        }
        var chickenOffsets: [ID: (Double, Double)] = [:]
        for bird in birds {
            let neighbours = birds.filter { $0.position == bird.position }.sorted {
                let a = $0.chickenGroupLeaderID ?? $0.id
                let b = $1.chickenGroupLeaderID ?? $1.id
                if a != b { return a < b }
                if ($0.id == a) != ($1.id == b) { return $0.id == a }
                return $0.id < $1.id
            }
            guard let index = neighbours.firstIndex(where: { $0.id == bird.id }) else { continue }
            let columns = max(1, Int(ceil(sqrt(Double(neighbours.count)))))
            let rows = (neighbours.count + columns - 1) / columns
            chickenOffsets[bird.id] = ((Double(index % columns) - Double(columns - 1) / 2) * 0.32,
                                       (Double(index / columns) - Double(rows - 1) / 2) * 0.32)
        }
        let unprojectedMotions = Dictionary(uniqueKeysWithValues: snapshot.workers.compactMap { worker in
            guard let position = worker.position, !worker.isDead else { return nil }
            return ("workerID:\(worker.id)", RouteMotion(position: position, route: worker.route,
                progress: worker.routeProgress, stepMinutes: worker.routeStepMinutes,
                isDelayed: worker.isRouteDelayed, baselineTime: nil,
                speed: snapshot.speed, isPaused: snapshot.isPaused,
                prefersSidewalk: true, sidewalkRoads: sidewalkRoads,
                sidewalkFixtures: sidewalkFixtures))
        } + snapshot.animals.compactMap { animal in
            guard let position = animal.position else { return nil }
            return ("animalID:\(animal.id)", RouteMotion(position: position, route: animal.route,
                progress: animal.routeProgress, stepMinutes: animal.routeStepMinutes,
                isDelayed: false, baselineTime: nil, speed: snapshot.speed, isPaused: snapshot.isPaused,
                chickenID: [.rooster, .hen, .chick].contains(animal.kind) ? animal.id : nil,
                chickenLeaderID: animal.chickenGroupLeaderID,
                chickenRank: chickenRanks[animal.id] ?? 0,
                simulationMinute: minute,
                chickenOffsetX: chickenOffsets[animal.id]?.0 ?? 0,
                chickenOffsetZ: chickenOffsets[animal.id]?.1 ?? 0))
        } + queenMotion + carriageMotion + busMotion)
        // Routes and sidewalk fixtures are fixed for this snapshot. Projecting
        // them every rendered frame repeats the same allocations and searches.
        let newMotions = unprojectedMotions.mapValues { motion in
            var motion = motion
            let route = motion.route.isEmpty ? [motion.position] : motion.route
            motion.projectedRoute = motion.prefersSidewalk
                ? PedestrianRouteProjection.positions(route: route, roads: motion.sidewalkRoads,
                                                       fixtures: motion.sidewalkFixtures)
                : route.map { .init(x: Double($0.x), y: Double($0.y)) }
            return motion
        }
        walkingGaits = walkingGaits.filter { newMotions[$0.key] != nil }
        footprintDistance = footprintDistance.filter { newMotions[$0.key] != nil }
        puddleStomps = puddleStomps.filter { newMotions[$0.key] != nil && childNames.contains($0.key) }
        visitedPuddles = visitedPuddles.filter { newMotions[$0.key] != nil && childNames.contains($0.key) }
        snowballThrows = snowballThrows.filter { newMotions[$0.key] != nil && childNames.contains($0.key) }
        if shouldRebuildScene {
            BridgePresentation.transfer(from: currentScene, to: newScene, snapshot: snapshot)
            let camera = newScene.rootNode.childNode(withName: "mapCamera", recursively: false)
            if let currentScene, let previousCamera {
                preserveTransientMeadowHorses(from: currentScene.rootNode, to: newScene.rootNode)
                for child in currentScene.rootNode.childNodes
                    where child !== previousCamera && !(keepPond && child.name == "pondGroup") {
                    child.removeFromParentNode()
                }
                for child in newScene.rootNode.childNodes
                    where child !== camera && !(keepPond && child.name == "pondGroup") {
                    currentScene.rootNode.addChildNode(child)
                }
                currentScene.background.contents = newScene.background.contents
                SceneKitPresentationSupport.setPaused(newScene.isPaused, on: currentScene)
                currentScene.rootNode.addChildNode(weatherTraces.node)
            } else {
                scene = newScene
                pointOfView = camera
                newScene.rootNode.addChildNode(weatherTraces.node)
            }
        } else {
            SceneKitPresentationSupport.setPaused(snapshot.isPaused, on: currentScene)
            if let currentScene {
                Palette.updateLighting(scene: currentScene, snapshot: snapshot, style: style)
            }
        }
        if walking, (shouldRebuildScene || bridgePassabilityChanged ||
                     revokedFairVisit != nil || walkCollision == nil),
           let root = scene?.rootNode {
            root.childNode(withName: FairSiteScenery.gateName, recursively: true)?.isHidden = fairVisit != nil
            walkCollision = makeWalkCollision(root: root, bridgeOpen: snapshot.castle.bridge == .open)
            if let site = revokedFairVisit, let collision = walkCollision,
               FairSiteScenery.contains(walkPosition, site: site, margin: 0.7),
               (!collision.allows(x: walkPosition.x, z: walkPosition.z) ||
                FairSiteScenery.contains(walkPosition, site: site, margin: 0)) {
                heldKeys.stop()
                cancelWalkJump()
                let canEvacuate: (CGFloat, CGFloat) -> Bool = { x, z in
                    collision.allows(x: x, z: z) &&
                        self.fairEvacuationAvoidsTracks(snapshot: snapshot, x: x, z: z)
                }
                let gate = FairSiteScenery.entrance(site)?.outside
                let destination = gate.flatMap {
                    canEvacuate($0.x, $0.z) ? $0 : nil
                } ?? FairSiteScenery.nearestOutside(walkPosition, site: site,
                                                    allows: canEvacuate)
                if let destination {
                    walkPosition = destination
                    onFairEviction?(true)
                } else {
                    onFairEviction?(false)
                    DispatchQueue.main.async { [weak self] in self?.walkState?.isActive = false }
                }
            }
            // A reservation may appear around the transient Walk visitor, who
            // is not included in the engine's site obstruction check.
            if fairVisit == nil, let collision = walkCollision,
               !moveVisitorOutOfFairSite(snapshot, collision: collision) {
                // Fail closed rather than trapping the visitor inside the display.
                DispatchQueue.main.async { [weak self] in self?.walkState?.isActive = false }
            }
        }
        if walking {
            if walkJumpStart != nil && walkCollision?.allowsJump(x: walkPosition.x, z: walkPosition.z) != true {
                cancelWalkJump()
            }
            if let seat = parkSeat, let root = scene?.rootNode,
               (root.childNode(withName: seat.name, recursively: true) == nil ||
                outdoorSeatOccupied(named: seat.name, in: root)) {
                parkSeat = nil
                walkYaw = seat.yaw
                walkPitch = seat.pitch
            }
            applyWalkCamera()
        } else {
            orientCameraUpright()
        }
        positionWeather()
        delegate = self
        motionLock.lock()
        motions = newMotions
        motionPaused = snapshot.isPaused
        motionNeedsBaseline = true
        motionGeneration += 1
        motionLock.unlock()
        updatePositions(newMotions, at: 0)
        SCNTransaction.commit()
        if shouldRebuildScene { setTelephonePose(phonePose) }
    }

    private func walkSceneKey(_ snapshot: WorldSnapshot, railConnection: LANRailConnection?) -> WalkSceneKey {
        WalkSceneKey(
            roads: snapshot.roads, squareCells: snapshot.squareCells, squareFootpaths: snapshot.squareFootpaths,
            castleClearance: snapshot.castleClearance,
            houses: snapshot.houses.map {
                .init(id: $0.id, name: $0.name, level: $0.level, position: $0.position,
                      appearance: $0.appearance, immigrantLanguage: $0.immigrantLanguage)
            },
            buildings: snapshot.buildings.map {
                .init(id: $0.id, name: $0.name, level: $0.level, position: $0.position,
                      appearance: $0.appearance, type: $0.type, farmType: $0.farmType)
            },
            trainStation: snapshot.trainStation,
            workers: snapshot.workers.map {
                .init(id: $0.id, sex: $0.sex, kind: $0.kind, age: $0.age,
                      isDead: $0.isDead, isOutdoors: $0.position != nil, homeID: $0.homeID,
                      insideBuildingID: $0.insideBuildingID, dinnerLocation: $0.dinnerLocation,
                      hasUmbrella: $0.hasUmbrella, isTanned: $0.isTanned,
                      activity: $0.activity, hasMovingRoute: $0.route.count > 1,
                      fairSouvenir: $0.fairSouvenir)
            },
            animals: snapshot.animals.map { .init(id: $0.id, kind: $0.kind, isOutdoors: $0.position != nil) },
            coops: snapshot.coops.map { .init(buildingID: $0.buildingID, animals: $0.animals) },
            gatherables: snapshot.gatherables,
            searchItems: (snapshot.scavengerHunt?.searchItems ?? []).filter {
                !$0.isCollected && $0.buildingID == nil && $0.position != nil
            },
            schoolID: snapshot.school?.buildingID,
            busStation: snapshot.busService?.station, busStops: snapshot.busService?.stops ?? [],
            busPassenger: {
                if case .bus(let action) = snapshot.visitorAction { return action.phase == .riding }
                return false
            }(),
            busResidentPassengers: (snapshot.busService?.passengerIDs ?? []) +
                (snapshot.busService?.secondBus?.passengerIDs ?? []),
            busVisitorIndex: {
                if case .bus(let action) = snapshot.visitorAction, action.phase == .riding {
                    return action.busIndex ?? 0
                }
                return nil
            }(),
            secondBusPassengers: snapshot.busService?.secondBus?.passengerIDs ?? [],
            hotelPosition: snapshot.hotel?.position, hotelEntranceRoad: snapshot.hotel?.entranceRoad,
            restaurantDinners: snapshot.restaurantDinners,
            feastDay: snapshot.feast?.day,
            feastStalls: (snapshot.feast?.stalls ?? []).map {
                .init(id: $0.id, sellerID: $0.sellerID, position: $0.position,
                      isFoodStall: $0.isFoodStall, item: $0.item, remaining: $0.remaining)
            },
            feastQueenPosition: snapshot.feast?.queenPosition,
            feastJesterPosition: snapshot.feast?.jesterPosition,
            season: snapshot.season,
            isNight: snapshot.dayProgress < 7.0 / 24 || snapshot.dayProgress >= 19.0 / 24,
            usesNightLights: Palette.usesNightLights(snapshot),
            showsFeastDecorations: SeasonalScenery.showsFeastDecorations(snapshot),
            showsFairDecorations: snapshot.fair?.isFairWeek == true,
            fairSite: FairSiteScenery.site(in: snapshot),
            fairStaff: (snapshot.fair?.foodStalls ?? []).map {
                .init(side: $0.side, staffID: $0.staffID, isStaffed: $0.isStaffed, isOpen: $0.isOpen,
                      residentID: $0.staffing?.residentID)
            },
            fairStallProducts: snapshot.fair?.stallProducts ?? [],
            fairAttractionNames: snapshot.fair?.attractionNames,
            speed: snapshot.speed,
            castleID: snapshot.castle.id, castleName: snapshot.castle.name,
            castlePosition: snapshot.castle.position, castleAppearance: snapshot.castle.appearance,
            bridge: snapshot.castle.bridge, queenOutdoors: snapshot.castle.queenPosition != nil,
            carriageOutdoors: RoyalCarriageVisual.mapPosition(for: snapshot.castle) != nil,
            railConnection: railConnection)
    }

    private func mapSceneFingerprintData(_ snapshot: WorldSnapshot,
                                         railConnection: LANRailConnection?) -> Data? {
        var sceneSnapshot = snapshot
        if case .gathering(var action) = sceneSnapshot.visitorAction {
            action.remainingMilliseconds = 0
            sceneSnapshot.visitorAction = .gathering(action)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        struct Fingerprint: Encodable {
            let snapshot: WorldSnapshot
            let railConnection: LANRailConnection?
        }
        return try? encoder.encode(Fingerprint(snapshot: sceneSnapshot, railConnection: railConnection))
    }

    private func setTelephonePose(_ pose: SCNNode?) {
        stopTelephonePresentation()
        guard let pose else { return }
        telephonePose = pose
        TelephonePhonePresentation.animate(pose, at: ProcessInfo.processInfo.systemUptime)
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] timer in
            guard let pose = self?.telephonePose else { timer.invalidate(); return }
            guard self?.isHidden == false else { return }
            SCNTransaction.begin()
            SCNTransaction.disableActions = true
            TelephonePhonePresentation.animate(pose, at: ProcessInfo.processInfo.systemUptime)
            SCNTransaction.commit()
            self?.needsDisplay = true
        }
        telephoneTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func stopTelephonePresentation() {
        telephoneTimer?.invalidate()
        telephoneTimer = nil
        telephonePose = nil
    }

    func invalidatePendingMotion() {
        motionLock.lock()
        motionGeneration += 1
        motionLock.unlock()
    }

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        guard time.isFinite else { return }
        motionLock.lock()
        guard !motionPaused else {
            motionLock.unlock()
            return
        }
        if motionNeedsBaseline {
            motions = motions.mapValues { motion in
                var motion = motion
                if motion.baselineTime == nil { motion.baselineTime = time }
                return motion
            }
            motionNeedsBaseline = false
        }
        let currentMotions = motions
        let generation = motionGeneration
        if Thread.isMainThread {
            motionLock.unlock()
            updatePositions(currentMotions, at: time)
            return
        }
        guard !motionUpdatePending else {
            motionLock.unlock()
            return
        }
        motionUpdatePending = true
        motionLock.unlock()
        // Keep SceneKit and camera changes on the main thread, outside motionLock.
        // A queued frame from a replaced scene must not update its successor.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.motionLock.lock()
            self.motionUpdatePending = false
            let isCurrent = self.motionGeneration == generation && !self.motionPaused
            self.motionLock.unlock()
            guard isCurrent, !self.isHidden else { return }
            self.updatePositions(currentMotions, at: time)
        }
    }

    private func updatePositions(_ motions: [String: RouteMotion], at time: TimeInterval) {
        guard let root = scene?.rootNode else { return }
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        defer { SCNTransaction.commit() }
        let activeRiders = Set(fairRide == nil
            ? interactionSnapshot?.fair?.residentRides?.active?.riderIDs ?? []
            : [])
        for id in Array(fairResidentRiderPoses.keys) {
            guard let pose = fairResidentRiderPoses[id] else { continue }
            if !activeRiders.contains(id) ||
                root.childNode(withName: "workerID:\(id)", recursively: false) !== pose.worker {
                fairResidentRiderPoses.removeValue(forKey: id)?.restore()
            }
        }
        if time > 0, visualBaseline == nil { visualBaseline = time }
        let elapsed = visualPaused ? 0 : min(1, max(0, time - (visualBaseline ?? time)) * visualSpeed * Double(Balance.minutesPerDay) / Balance.realSecondsPerDay)
        VisualMovement.updateFish(in: root, minute: visualMinute + elapsed)
        VisualMovement.updateMoatCrocodiles(in: root, minute: visualMinute + elapsed)
        if let snapshot = interactionSnapshot { weatherTraces.update(time: time, snapshot: snapshot) }
        let puddleDelta: TimeInterval
        if time > 0 {
            puddleDelta = visualPaused ? 0 : min(0.1, max(0, time - (puddleFrameTime ?? time)))
            puddleFrameTime = time
        } else {
            puddleDelta = 0
        }
        var chickens: [(String, RouteMotion, WorkerRouteInterpolator.Sample)] = []
        for (name, motion) in motions {
            guard let node = root.childNode(withName: name, recursively: false) else { continue }
            guard let sample = WorkerRouteInterpolator.sample(
                positions: motion.projectedRoute,
                progress: motion.progress,
                stepMinutes: motion.stepMinutes,
                elapsedRealSeconds: motion.baselineTime.map { max(0, time - $0) } ?? 0,
                speed: motion.speed,
                isPaused: motion.isPaused,
                isDelayed: motion.isDelayed,
                maximumElapsedMinutes: 1
            ) else { continue }
            if motion.chickenID != nil {
                chickens.append((name, motion, sample))
                continue
            }
            let pose = sample.position
            var x = pose.x, z = pose.y
            if name == "bus:1", motion.route.isEmpty,
               let service = interactionSnapshot?.busService, motion.position == service.station {
                x -= Double(service.station.y - service.stationRoad.y) * 0.5
                z += Double(service.station.x - service.stationRoad.x) * 0.5
            }
            var lift: CGFloat = name == "bus" || name == "bus:1" ? 0.03 : 0
            if name == "carriage", let castle = interactionSnapshot?.castle {
                let dx = CGFloat(x) - CGFloat(castle.position.x)
                let d = CGFloat(z) - CGFloat(castle.position.y)
                if abs(dx) <= DrawbridgeGeometry.deckWidth / 2, d >= 0, d <= DrawbridgeGeometry.passageEnd {
                    lift = DrawbridgeGeometry.walkLift(dx: 0, d: max(0.08, d), open: castle.bridge == .open)
                }
            }
            node.position = SCNVector3(Float(x), Float(lift), Float(z))
            if name.hasPrefix("workerID:") {
                var gait = walkingGaits[name] ?? WalkingGait(position: pose)
                let distance = hypot(pose.x - gait.position.x, pose.y - gait.position.y)
                if childNames.contains(name), time > 0, !motion.isPaused, !motion.isDelayed,
                   distance > 0.0001, distance < 2.5, puddleStomps[name] == nil {
                    if let visited = visitedPuddles[name], !weatherTraces.contains(visited, position: gait.position) {
                        visitedPuddles.removeValue(forKey: name)
                    }
                    if visitedPuddles[name] == nil,
                       let (puddle, position) = weatherTraces.puddleCrossed(from: gait.position, to: pose) {
                        puddleStomps[name] = PuddleStomp(position: position)
                        visitedPuddles[name] = puddle
                        weatherTraces.splash(at: position)
                    }
                }
                if distance < 2.5 {
                    gait.distance += distance
                    if time > 0, !motion.isPaused, !motion.isDelayed,
                       interactionSnapshot?.season.hasSnowCover == true, distance > 0.0001 {
                        let last = footprintDistance[name] ?? (gait.distance - distance)
                        if gait.distance - last >= 0.12 {
                            weatherTraces.footprint(x: pose.x, z: pose.y,
                                                    directionX: pose.x - gait.position.x,
                                                    directionZ: pose.y - gait.position.y,
                                                    left: Int(gait.distance / 0.12).isMultiple(of: 2))
                            footprintDistance[name] = gait.distance
                        }
                    }
                }
                gait.position = pose
                walkingGaits[name] = gait
                if motion.route.count > 1, !motion.isDelayed {
                    let step = sin(gait.distance * 2 * .pi * 3)
                    node.childNode(withName: "workerWalkArm:left", recursively: true)?.eulerAngles.x = CGFloat(step * 0.45)
                    node.childNode(withName: "workerWalkArm:right", recursively: true)?.eulerAngles.x = CGFloat(-step * 0.45)
                    node.childNode(withName: "workerWalkBody", recursively: true)?.eulerAngles.z = CGFloat(step * 0.12)
                }
                if var stomp = puddleStomps[name] {
                    stomp.elapsed += puddleDelta
                    let rejoin = min(1, max(0, (stomp.elapsed - 2.4) / 0.6))
                    node.position = SCNVector3(stomp.position.x + (pose.x - stomp.position.x) * rejoin,
                                               0, stomp.position.y + (pose.y - stomp.position.y) * rejoin)
                    if let figure = node.childNode(withName: "mapFigure:worker:\(name.dropFirst("workerID:".count))",
                                                   recursively: true) {
                        let intensity = 1 - rejoin
                        let step = sin(stomp.elapsed * .pi * 5)
                        figure.position.y = CGFloat(abs(step) * 0.035 * intensity)
                        for (side, lift) in [("left", max(0, step)), ("right", max(0, -step))] {
                            figure.childNode(withName: "workerWalkLeg:\(side)", recursively: false)?.position.y =
                                CGFloat(0.16 + lift * 0.2 * intensity)
                            figure.childNode(withName: "workerWalkFoot:\(side)", recursively: false)?.position.y =
                                CGFloat(0.025 + lift * 0.2 * intensity)
                        }
                        figure.childNode(withName: "workerWalkArm:left", recursively: false)?.eulerAngles.x = CGFloat(step * 0.6 * intensity)
                        figure.childNode(withName: "workerWalkArm:right", recursively: false)?.eulerAngles.x = CGFloat(-step * 0.6 * intensity)
                    }
                    if rejoin >= 1 { puddleStomps.removeValue(forKey: name) }
                    else { puddleStomps[name] = stomp }
                }
            }
            let directionNode = name.hasPrefix("animalID:") ? "animalDirection" :
                (name == "carriage" ? "carriageDirection" : (name == "bus" || name == "bus:1" ? "busDirection" : "villagerDirection"))
            if let direction = sample.direction,
               let model = node.childNode(withName: directionNode, recursively: false) {
                model.eulerAngles.y = CGFloat(atan2(direction.x, direction.y))
            }
        }
        if let snapshot = interactionSnapshot {
            if let site = FairSiteScenery.site(in: snapshot) {
                if let entrance = FairSiteScenery.entrance(site),
                   let gate = root.childNode(withName: FairSiteScenery.gateName, recursively: true) {
                    let residentAtGate = snapshot.workers.contains { worker in
                        guard let position = worker.position,
                              abs(CGFloat(position.x) - entrance.x) <= 2,
                              abs(CGFloat(position.y) - entrance.edgeZ) <= 2,
                              let node = root.childNode(withName: "workerID:\(worker.id)", recursively: false) else {
                            return false
                        }
                        return abs(node.position.x - entrance.x) <= 0.7 &&
                            abs(node.position.z - entrance.edgeZ) <= 1
                    }
                    let centerX = CGFloat(site.origin.x) + CGFloat(site.width - 1) / 2
                    gate.isHidden = fairVisit != nil
                    gate.position.x = entrance.x - centerX - (residentAtGate ? 0.45 : 0)
                    gate.position.z = -CGFloat(site.depth) / 2 + 0.06 + (residentAtGate ? 0.45 : 0)
                    gate.eulerAngles.y = residentAtGate ? .pi / 2 : 0
                }
                for stall in snapshot.fair?.foodStalls ?? [] {
                    guard stall.isStaffed, let id = stall.staffing?.residentID,
                          let worker = root.childNode(withName: "workerID:\(id)", recursively: false) else { continue }
                    let offset = stall.side == .west ? 2 : 4
                    // The counter hides the lower half of the smaller map figure.
                    worker.position = SCNVector3(Float(site.origin.x + offset), 0.39,
                                                 Float(site.origin.y + site.depth - 1) + 0.1)
                }
            }
            updateResidentFairRide(root: root, minute: snapshot.dayProgress * Double(Balance.minutesPerDay) + elapsed)
        }
        updateSnowballPlay(root: root, time: time, delta: puddleDelta)
        updateChickens(chickens, root: root, time: time)
        if walking, case .bus(let action) = interactionSnapshot?.visitorAction,
           action.phase == .riding {
            applyWalkCamera()
        }
        if isFollowingQueen,
           let followed = root.childNode(withName: "carriage", recursively: false)
                ?? root.childNode(withName: "queen", recursively: false) {
            centerCamera(x: followed.position.x, z: followed.position.z)
        } else if let id = followID, let worker = root.childNode(withName: "workerID:\(id)", recursively: false) {
            centerCamera(x: worker.position.x, z: worker.position.z)
        }
    }

    private func updateResidentFairRide(root: SCNNode, minute: Double) {
        guard fairRide == nil,
              let site = root.childNode(withName: FairSiteScenery.nodeName, recursively: false),
              let car = site.childNode(withName: FairRideNodeBuilder.coasterCarName, recursively: true),
              let carousel = site.childNode(withName: FairRideNodeBuilder.carouselRotatingName, recursively: true)
        else {
            restoreFairResidentRiderPoses()
            return
        }
        guard let snapshot = interactionSnapshot, let ride = snapshot.fair?.residentRides?.active else {
            restoreFairResidentRiderPoses()
            car.position = FairRideNodeBuilder.coasterTrackPoint(phase: 0)
            car.eulerAngles.y = 0
            carousel.eulerAngles.y = 0
            return
        }
        guard ride.endMinute > ride.startMinute else {
            restoreFairResidentRiderPoses()
            return
        }
        let progress = min(1, max(0, (minute - Double(ride.startMinute)) /
                                  Double(ride.endMinute - ride.startMinute)))
        let phase = CGFloat((progress * 2).truncatingRemainder(dividingBy: 1))
        let anchors: [SCNNode]
        switch ride.attraction {
        case .rollerCoaster:
            car.position = FairRideNodeBuilder.coasterTrackPoint(phase: Float(phase))
            let angle = phase * 2 * .pi
            car.eulerAngles.y = atan2(-3.2 * sin(angle), 2.05 * cos(angle))
            anchors = car.childNode(withName: FairRideNodeBuilder.seatAnchorName, recursively: false).map { [$0] } ?? []
        case .carousel:
            carousel.eulerAngles.y = phase * 2 * .pi
            anchors = ride.riderIDs.indices.compactMap { index in
                carousel.childNode(withName: "fairCarouselHorse:\(index)", recursively: false)?
                    .childNode(withName: FairRideNodeBuilder.seatAnchorName, recursively: false)
            }
        }
        guard anchors.count == ride.riderIDs.count else {
            restoreFairResidentRiderPoses()
            return
        }
        for (id, anchor) in zip(ride.riderIDs, anchors) {
            guard let worker = root.childNode(withName: "workerID:\(id)", recursively: false) else {
                fairResidentRiderPoses.removeValue(forKey: id)?.restore()
                continue
            }
            if let pose = fairResidentRiderPoses[id], pose.worker !== worker {
                fairResidentRiderPoses.removeValue(forKey: id)?.restore()
            }
            if fairResidentRiderPoses[id] == nil {
                fairResidentRiderPoses[id] = FairRideNodeBuilder.FairResidentRiderPose(worker: worker)
            }
            worker.position = anchor.convertPosition(SCNVector3Zero, to: root)
            fairResidentRiderPoses[id]?.seat(at: anchor, in: root)
        }
    }

    private func restoreFairResidentRiderPoses() {
        for pose in fairResidentRiderPoses.values { pose.restore() }
        fairResidentRiderPoses.removeAll()
    }

    private func updateSnowballPlay(root: SCNNode, time: TimeInterval, delta: TimeInterval) {
        guard interactionSnapshot?.season.hasSnowCover == true else {
            snowballThrows.removeAll()
            snowballClock = 0
            nextSnowballTime = 3
            return
        }
        snowballClock += delta
        let children = childNames.sorted().compactMap { name -> (String, SCNNode)? in
            guard let node = root.childNode(withName: name, recursively: false) else { return nil }
            return (name, node)
        }
        if time > 0, !visualPaused, snowballClock >= nextSnowballTime, children.count > 1 {
            nextSnowballTime = snowballClock + 1
            for offset in 0..<children.count {
                let index = (snowballThrowIndex + offset) % children.count
                let (name, child) = children[index]
                guard puddleStomps[name] == nil,
                      lastTelephoneResidentID.map({ name != "workerID:\($0)" }) ?? true else { continue }
                let target = children.filter { $0.0 != name }.compactMap { other -> (SCNNode, Double)? in
                    let distance = hypot(Double(other.1.position.x - child.position.x),
                                         Double(other.1.position.z - child.position.z))
                    return distance >= 0.6 && distance <= 3 ? (other.1, distance) : nil
                }.min { $0.1 < $1.1 }
                guard let target else { continue }
                let direction = CGFloat(atan2(target.0.position.x - child.position.x,
                                               target.0.position.z - child.position.z))
                snowballThrows[name] = SnowballThrow(direction: direction)
                weatherTraces.throwSnowball(from: child.position, to: target.0.position)
                snowballThrowIndex = index + 1
                nextSnowballTime = snowballClock + 3
                break
            }
        }
        for (name, var throwState) in snowballThrows {
            guard let child = root.childNode(withName: name, recursively: false),
                  let arm = child.childNode(withName: "workerWalkArm:right", recursively: true) else {
                snowballThrows.removeValue(forKey: name)
                continue
            }
            throwState.elapsed += delta
            if throwState.elapsed >= 0.8 {
                arm.eulerAngles.x = 0
                snowballThrows.removeValue(forKey: name)
            } else {
                child.childNode(withName: "villagerDirection", recursively: false)?.eulerAngles.y = throwState.direction
                arm.eulerAngles.x = CGFloat(-1.3 * sin(.pi * throwState.elapsed / 0.8))
                snowballThrows[name] = throwState
            }
        }
    }

    private func updateChickens(
        _ birds: [(String, RouteMotion, WorkerRouteInterpolator.Sample)], root: SCNNode, time: TimeInterval
    ) {
        // A zero time is the immediate scene replacement, not a rendered frame.
        // Keeping the previous presentation positions avoids a one-frame flash
        // at the raw grid position on every snapshot.
        let dt: Double
        if time > 0 {
            dt = chickenFrameTime.map { min(0.1, max(0, time - $0)) } ?? 0
            chickenFrameTime = time
        } else {
            dt = 0
        }
        let ordered = birds.sorted {
            if ($0.1.chickenRank == 0) != ($1.1.chickenRank == 0) { return $0.1.chickenRank == 0 }
            return $0.1.chickenID! < $1.1.chickenID!
        }
        var leaderSamples: [ID: ChickenPoint] = [:]
        for (_, motion, sample) in ordered where motion.chickenID == motion.chickenLeaderID {
            let id = motion.chickenID!
            let point = ChickenPoint(x: sample.position.x, z: sample.position.y)
            leaderSamples[id] = point
            if time > 0 && !motion.isPaused {
                var trail = chickenTrails[id] ?? []
                if let last = trail.last, hypot(point.x - last.x, point.z - last.z) > 2.5 {
                    trail.removeAll()
                }
                if let last = trail.last, hypot(point.x - last.x, point.z - last.z) < 0.005 {
                    trail[trail.count - 1] = point
                } else {
                    trail.append(point)
                }
                if trail.count > 240 { trail.removeFirst(trail.count - 240) }
                chickenTrails[id] = trail
            }
        }
        var placed: [ChickenPoint] = []
        for (name, motion, sample) in ordered {
            guard let id = motion.chickenID,
                  let node = root.childNode(withName: name, recursively: false) else { continue }
            let initial = ChickenPoint(x: sample.position.x + motion.chickenOffsetX,
                                       z: sample.position.y + motion.chickenOffsetZ)
            var display = chickenDisplays[id] ?? ChickenDisplay(
                position: initial,
                heading: Double(id % 8) * .pi / 4
            )
            var target = initial
            if let leader = motion.chickenLeaderID, motion.chickenRank > 0,
               leaderSamples[leader] != nil, let trail = chickenTrails[leader], trail.count > 1 {
                target = chickenTrailPoint(trail, distance: Double(motion.chickenRank) * 0.22)
            }
            let old = display.position
            if dt > 0 && !motion.isPaused {
                let dx = target.x - old.x, dz = target.z - old.z
                let distance = hypot(dx, dz)
                let step = min(distance, dt * max(0, motion.speed) * Double(Balance.minutesPerDay) / Balance.realSecondsPerDay * 2.5)
                if distance > 0.0001 {
                    display.position.x += dx / distance * step
                    display.position.z += dz / distance * step
                }
            }
            // Resolve contacts in a stable order, including different groups.
            // Extra clearance allows for the small pecking movement of the model.
            if !motion.isPaused && (dt > 0 || chickenDisplays[id] == nil) {
                for _ in 0..<4 {
                    for other in placed {
                        let dx = display.position.x - other.x, dz = display.position.z - other.z
                        let distance = hypot(dx, dz)
                        if distance < 0.23 {
                            let angle = Double(id % 37) * 2.399963
                            let nx = distance > 0.0001 ? dx / distance : cos(angle)
                            let nz = distance > 0.0001 ? dz / distance : sin(angle)
                            display.position.x += nx * (0.23 - distance)
                            display.position.z += nz * (0.23 - distance)
                        }
                    }
                }
            }
            placed.append(display.position)
            let dx = display.position.x - old.x, dz = display.position.z - old.z
            let moving = hypot(dx, dz) > 0.0001
            if moving { display.heading = atan2(dx, dz) }
            chickenDisplays[id] = display
            node.position = SCNVector3(Float(display.position.x), 0, Float(display.position.z))
            if let model = node.childNode(withName: "animalDirection", recursively: false) {
                let elapsed = motion.isPaused ? 0 : min(1, (motion.baselineTime.map { max(0, time - $0) } ?? 0) * motion.speed * Double(Balance.minutesPerDay) / Balance.realSecondsPerDay)
                let phase = (motion.simulationMinute + elapsed) * 0.4 + Double(id % 31)
                let travelPhase = VisualMovement.phase(minute: motion.simulationMinute + elapsed,
                                                       rate: 0.4, offset: Double(id % 31))
                model.position = moving ? SCNVector3Zero : SCNVector3(Float(0.015 * sin(travelPhase * 0.63)), 0, Float(0.015 * sin(travelPhase * 0.87)))
                model.eulerAngles.y = CGFloat(display.heading)
                model.eulerAngles.x = moving ? 0 : CGFloat(max(0, sin(phase * 1.7)) * 0.22)
            }
        }
    }

    private func chickenTrailPoint(_ trail: [ChickenPoint], distance: Double) -> ChickenPoint {
        var remaining = distance
        for index in stride(from: trail.count - 1, through: 1, by: -1) {
            let end = trail[index], start = trail[index - 1]
            let length = hypot(end.x - start.x, end.z - start.z)
            if length >= remaining, length > 0 {
                let fraction = remaining / length
                return ChickenPoint(x: end.x + (start.x - end.x) * fraction,
                                    z: end.z + (start.z - end.z) * fraction)
            }
            remaining -= length
        }
        return trail[0]
    }

    func follow(id: ID?, snapshot: WorldSnapshot) {
        guard !walking else { followID = nil; return }
        guard let id, let worker = snapshot.workers.first(where: { $0.id == id && !$0.isDead }) else {
            followID = nil
            return
        }
        followID = id
        let point = worker.position ?? snapshot.houses.first(where: { $0.id == worker.insideBuildingID })?.position ?? snapshot.buildings.first(where: { $0.id == worker.insideBuildingID })?.position
        guard let point else { return }
        let carrier = scene?.rootNode.childNode(withName: "workerID:\(id)", recursively: false)?.position
        centerCamera(x: carrier?.x ?? CGFloat(point.x), z: carrier?.z ?? CGFloat(point.y))
    }

    func setQueenFollow(_ enabled: Bool, snapshot: WorldSnapshot) {
        guard !walking else { isFollowingQueen = false; return }
        isFollowingQueen = enabled
        guard enabled else { return }
        if let followed = scene?.rootNode.childNode(withName: "carriage", recursively: false)
            ?? scene?.rootNode.childNode(withName: "queen", recursively: false) {
            centerCamera(x: followed.position.x, z: followed.position.z)
        } else if let position = snapshot.castle.carriagePosition {
            centerCamera(x: CGFloat(position.x), z: CGFloat(position.y))
        } else if let point = QueenNavigationDestination.mapPosition(in: snapshot) {
            centerCamera(x: CGFloat(point.x), z: CGFloat(point.y))
        }
    }

    private func centerCamera(x: CGFloat, z: CGFloat) {
        guard let camera = pointOfView else { return }
        let offset = cameraOffset
        camera.position = SCNVector3(x + offset.x, offset.y, z + offset.z)
        positionWeather()
    }

    private func positionWeather() {
        guard let camera = pointOfView,
              let emitter = scene?.rootNode.childNode(withName: "weather", recursively: false) else { return }
        let offset = walking ? SCNVector3Zero : cameraOffset
        emitter.position = SCNVector3(camera.position.x - offset.x, 12, camera.position.z - offset.z)
    }

    private var cameraOffset: SCNVector3 {
        let c = cos(rotation), s = sin(rotation)
        return SCNVector3(18 * c + 25 * s, lowAngle ? 8 : 24, 25 * c - 18 * s)
    }

    private func orientCameraUpright() {
        guard let camera = pointOfView else { return }
        let offset = cameraOffset
        camera.eulerAngles = SCNVector3(-atan2(offset.y, hypot(offset.x, offset.z)),
                                        atan2(offset.x, offset.z), 0)
    }

    func applyCamera(zoom: Double, rotation newRotation: Double, lowAngle newLowAngle: Bool, resetVersion newResetVersion: Int) {
        guard !walking else { return }
        guard let camera = pointOfView, let lens = camera.camera else { return }
        let oldOffset = cameraOffset
        var target = SCNVector3(camera.position.x - oldOffset.x, 0, camera.position.z - oldOffset.z)
        if newResetVersion != resetVersion {
            target = initialTarget ?? target
            resetVersion = newResetVersion
        }
        // Rotation changes yaw only; pitch and roll stay fixed in either view.
        lowAngle = newLowAngle
        rotation = newRotation.isFinite
            ? newRotation.truncatingRemainder(dividingBy: 2 * .pi) : 0
        let offset = cameraOffset
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        camera.position = SCNVector3(target.x + offset.x, offset.y, target.z + offset.z)
        orientCameraUpright()
        if zoom.isFinite { lens.orthographicScale = min(maximumZoom, max(minimumZoom, zoom)) }
        SCNTransaction.commit()
        positionWeather()
    }

    func applyPanCommand(_ command: MapPanCommand) {
        guard command.version != panVersion else { return }
        panVersion = command.version
        guard !walking else { return }
        pan(dx: command.dx, dy: command.dy, notify: false)
    }

    func ignorePreviousPanCommand(_ command: MapPanCommand) {
        panVersion = command.version
    }

    private func pan(dx: CGFloat, dy: CGFloat, notify: Bool = true) {
        guard dx != 0 || dy != 0 else { return }
        guard let camera = pointOfView, let lens = camera.camera else { return }
        let factor = lens.orthographicScale * 2 / max(bounds.height, 1)
        let offset = cameraOffset
        let length = hypot(offset.x, offset.z)
        let rightX = offset.z / length, rightZ = -offset.x / length
        camera.position.x -= (dx * rightX + dy * offset.x / length) * factor
        camera.position.z -= (dx * rightZ + dy * offset.z / length) * factor
        positionWeather()
        followID = nil
        isFollowingQueen = false
        if notify { onManualPan?() }
    }

    override func mouseDown(with event: NSEvent) {
        guard !walking || ((walkInputEnabled || (busCameraActive && busLookAllowed)) &&
                           walkInteraction.target == nil &&
                           walkGathering.object == nil && schoolBellRun == nil &&
                           walkState?.meadowHorseMenu == nil) else { return }
        if isMap { window?.makeFirstResponder(self) }
        mouseStart = convert(event.locationInWindow, from: nil)
        lastMouse = mouseStart
        dragged = false
    }
    override func mouseDragged(with event: NSEvent) {
        if walking {
            guard walkInputEnabled || (busCameraActive && busLookAllowed) else { return }
            if let ride = fairRide, let lastMouse {
                let point = convert(event.locationInWindow, from: nil)
                ride.look(deltaX: point.x - lastMouse.x, deltaY: point.y - lastMouse.y)
                self.lastMouse = point
                dragged = true
                applyWalkCamera()
                return
            }
            guard walkInteraction.target == nil, walkGathering.object == nil,
                  schoolBellRun == nil,
                  parkSeat == nil,
                  let lastMouse, let mouseStart else { return }
            let point = convert(event.locationInWindow, from: nil)
            if hypot(point.x - mouseStart.x, point.y - mouseStart.y) > 3 { dragged = true }
            guard dragged else { return }
            if busCameraActive {
                busCameraYawOffset -= (point.x - lastMouse.x) * 0.008
            } else {
                walkYaw -= (point.x - lastMouse.x) * 0.008
            }
            walkPitch = min(1.45, max(-1.45, walkPitch + (point.y - lastMouse.y) * 0.008))
            self.lastMouse = point
            applyWalkCamera()
            return
        }
        guard let lastMouse, let camera = pointOfView, let lens = camera.camera else { return }
        let point = convert(event.locationInWindow, from: nil)
        if let mouseStart, hypot(point.x - mouseStart.x, point.y - mouseStart.y) > 3 { dragged = true }
        if isMap {
            guard dragged else { return }
            if lowAngle && !event.modifierFlags.contains(.shift) {
                rotateStreetView(by: Double(point.x - lastMouse.x) * 0.008)
            } else {
                pan(dx: point.x - lastMouse.x, dy: lastMouse.y - point.y)
            }
            self.lastMouse = point
            return
        }
        let factor = Float(lens.orthographicScale * 2 / max(bounds.height, 1))
        let dx = Float(point.x - lastMouse.x) * factor
        let dy = Float(lastMouse.y - point.y) * factor
        let cameraRight = camera.convertVector(SCNVector3(1, 0, 0), to: nil)
        let horizontalLength = hypot(Float(cameraRight.x), Float(cameraRight.z))
        guard horizontalLength > 0.0001 else { return }
        let rightX = Float(cameraRight.x) / horizontalLength
        let rightZ = -Float(cameraRight.z) / horizontalLength
        let shiftX: Float = dx * rightX + dy * rightZ
        let shiftZ: Float = dx * rightZ - dy * rightX
        camera.position = SCNVector3(camera.position.x - CGFloat(shiftX), camera.position.y, camera.position.z + CGFloat(shiftZ))
        self.lastMouse = point
    }
    override func mouseUp(with event: NSEvent) {
        defer { mouseStart = nil; lastMouse = nil }
        guard !dragged else { return }
        let point = convert(event.locationInWindow, from: nil)
        if walking {
            guard fairRide == nil else { return }
            if case .bus = interactionSnapshot?.visitorAction { return }
            guard walkInputEnabled, mouseStart != nil, walkInteraction.target == nil,
                  walkGathering.object == nil, schoolBellRun == nil,
                  walkState?.meadowHorseMenu == nil else { return }
            if let seat = parkSeat {
                parkSeat = nil
                walkYaw = seat.yaw
                walkPitch = seat.pitch
                applyWalkCamera()
                return
            }
            // Click a resident first when a figure is in front of a building.
            // The visible figure must never intercept clicks aimed at the world behind it.
            walkAvatar?.isHidden = true
            let hits = hitTest(point, options: [
                .searchMode: SCNHitTestSearchMode.all.rawValue
            ]).filter {
                !SeasonalScenery.isDecoration($0.node) && !LANTravellerDisplay.contains($0.node) &&
                    !Self.isFairCollisionGeometry($0.node) &&
                    !Self.isDescendant($0.node, of: mountedHorseNode)
            }
            let firstHit = hits.first
            applyWalkCamera()
            guard let hit = firstHit else { return }
            if let root = scene?.rootNode, let post = Self.hitchingPost(ancestorOf: hit.node, root: root) {
                let point = root.convertPosition(hit.worldCoordinates, from: nil)
                guard hypot(point.x - walkPosition.x, point.z - walkPosition.z) <= 1.2 else {
                    onWalkEntranceFailure?()
                    return
                }
                tieHorse(to: post, root: root)
                return
            }
            guard walkState?.mountedHorse == nil else { return }
            if Self.isFairGate(hit.node), let snapshot = interactionSnapshot,
               let site = FairSiteScenery.site(in: snapshot),
               let entrance = FairSiteScenery.entrance(site),
               hypot(entrance.x - walkPosition.x, entrance.edgeZ - walkPosition.z) <= 1.2 {
                heldKeys.stop()
                cancelWalkJump()
                if let pending = fairPendingAdmission {
                    onFairAdmissionResult?(.pending(pending.id, sent: pending.sent))
                    return
                }
                confirmFairAdmission? { [weak self] in
                    self?.requestFairAdmission(site) ?? .unavailable
                }
                return
            }
            if let attraction = Self.fairAttraction(hit.node) {
                requestFairRide(attraction, hit: hit)
                return
            }
            if let side = Self.fairFoodStall(hit.node) {
                requestFairFood(side, hit: hit)
                return
            }
            if LANRemoteVillageDisplay.contains(hit.node) {
                guard let villageID = LANRemoteVillageDisplay.stationBoardVillageID(hit.node),
                      let root = scene?.rootNode else { return }
                let point = root.convertPosition(hit.worldCoordinates, from: nil)
                guard hypot(point.x - walkPosition.x, point.z - walkPosition.z) <= 1.2 else {
                    onWalkEntranceFailure?()
                    return
                }
                heldKeys.stop()
                cancelWalkJump()
                onWalkTrainBoard?(villageID)
                return
            }
            if let root = scene?.rootNode {
                var target: SCNNode? = hit.node
                while let node = target, node !== root {
                    if let name = node.name, name.hasPrefix("scavengerSearchItem:"),
                       let id = ID(name.dropFirst("scavengerSearchItem:".count)) {
                        guard WalkGathering.inReach(hit, root: root, visitor: walkPosition) else {
                            onGatheringTooFar?()
                            return
                        }
                        onWalkSearchItem?(id)
                        return
                    }
                    target = node.parent
                }
            }
            if let root = scene?.rootNode {
                var target: SCNNode? = hit.node
                while let node = target, node !== root {
                    if let name = node.name, name.hasPrefix("walkParkBench:") {
                        let hitPosition = root.convertPosition(hit.worldCoordinates, from: nil)
                        guard hypot(hitPosition.x - walkPosition.x, hitPosition.z - walkPosition.z) <= 0.65,
                              !outdoorSeatOccupied(named: name, in: root) else { return }
                        heldKeys.stop()
                        cancelWalkJump()
                        parkSeat = (name, walkYaw, walkPitch)
                        let forward = node.convertVector(SCNVector3(0, 0, 1), to: root)
                        walkYaw = atan2(forward.x, forward.z) + .pi
                        walkPitch = 0
                        applyWalkCamera()
                        return
                    }
                    target = node.parent
                }
            }
            if WalkMeadowHorseHitSelection.isInMeadow(hit.node), let root = scene?.rootNode {
                var target: SCNNode? = hit.node
                while let node = target, node !== root {
                    if let name = node.name, name.hasPrefix("walkMeadow:"),
                       let id = ID(name.dropFirst("walkMeadow:".count)) {
                        let point = root.convertPosition(hit.worldCoordinates, from: nil)
                        guard hypot(point.x - walkPosition.x, point.z - walkPosition.z) <= 1.2 else {
                            onWalkEntranceFailure?()
                            return
                        }
                        heldKeys.stop()
                        onWalkBuilding?(id)
                        return
                    }
                    target = node.parent
                }
                return
            }
            if let root = scene?.rootNode,
               let horse = WalkMeadowHorseHitSelection.resolve(
                    firstHit: hit.node, allHits: hits.map(\.node)) {
                guard let name = horse.name,
                      let id = ID(name.replacingOccurrences(
                        of: "walkMeadowHorseWaiting:", with: ""
                      ).replacingOccurrences(of: "walkMeadowHorse:", with: "")),
                      let meadow = interactionSnapshot?.meadows.first(where: { $0.horseIDs.contains(id) }),
                      let horseName = meadow.horseIDs.enumerated().first(where: { $0.element == id })
                        .flatMap({ meadow.horseNames.indices.contains($0.offset) ? meadow.horseNames[$0.offset] : nil }) else {
                    return
                }
                let position = root.convertPosition(horse.worldPosition, from: nil)
                guard hypot(position.x - walkPosition.x, position.z - walkPosition.z) <= 1.2 else {
                    onWalkEntranceFailure?()
                    return
                }
                walkState?.meadowHorseMenu = MeadowHorseMenu(
                    id: id, name: horseName,
                    canSendHome: meadowHorseReturns[id] != nil || isFollowingHorse(id) ||
                        tiedMeadowHorses[id] != nil)
                heldKeys.stop()
                cancelWalkJump()
                return
            }
            if let snapshot = interactionSnapshot, let root = scene?.rootNode,
               let object = WalkGathering.object(for: hit, snapshot: snapshot, root: root) {
                guard WalkGathering.inReach(hit, root: root, visitor: walkPosition) else {
                    onGatheringTooFar?()
                    return
                }
                guard let session = beginWalkGathering?(object) else { return }
                guard let current = session.snapshot(),
                      current.gatherables.contains(object), !current.isGameOver else {
                    session.release()
                    return
                }
                let reachAnchor = root.convertPosition(hit.worldCoordinates, from: nil)
                startWalkGathering(object, session: session, reachAnchor: reachAnchor)
                return
            }
            if let snapshot = interactionSnapshot, let root = scene?.rootNode,
               let schoolID = WalkSchoolBell.target(for: hit, root: root,
                    visitorPosition: walkPosition, snapshot: snapshot, walking: walking,
                    inputEnabled: walkInputEnabled, context: .exterior) {
                startWalkSchoolBell(schoolID: schoolID, context: .exterior, root: root)
                return
            }
            if let snapshot = interactionSnapshot, let root = scene?.rootNode,
               let target = WalkInteraction.target(for: hit, snapshot: snapshot, root: root,
                                                   visitorPosition: walkPosition),
               let (pausedSnapshot, release) = beginWalkInteraction?() {
                if walkInteraction.begin(target, snapshot: pausedSnapshot, root: root,
                                         now: ProcessInfo.processInfo.systemUptime,
                                         allowsRunningClock: walkState?.multiplayerSessionActive == true,
                                         hitWorldPosition: hit.worldCoordinates) {
                    if case .animal(_, let kind) = target { audio?.playAnimalClick(kind) }
                    cancelWalkJump()
                    releaseInteraction = release
                    interactionSnapshot = pausedSnapshot
                    interactionTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
                        Task { @MainActor in self?.updateWalkInteraction() }
                    }
                    applyWalkCamera()
                } else {
                    release()
                }
                return
            }
            var node: SCNNode? = hit.node
            var hotelEntranceHit = false
            var castleEntranceHit = false
            while let current = node {
                if current.name == "hotelEntrance" { hotelEntranceHit = true }
                if current.name == "castleEntranceTarget" ||
                    current.name?.hasPrefix("castleDoor:") == true {
                    castleEntranceHit = true
                }
                if current.name == "select:__hotel__", let root = scene?.rootNode {
                    let point = root.convertPosition(hit.worldCoordinates, from: nil)
                    guard hotelEntranceHit,
                          hypot(point.x - walkPosition.x, point.z - walkPosition.z) <= 1.2 else {
                        onWalkEntranceFailure?()
                        return
                    }
                    heldKeys.stop()
                    onWalkHotel?()
                    return
                }
                if current.name == "trainStationBoard", let root = scene?.rootNode {
                    let point = root.convertPosition(hit.worldCoordinates, from: nil)
                    guard hypot(point.x - walkPosition.x, point.z - walkPosition.z) <= 1.2 else {
                        onWalkEntranceFailure?()
                        return
                    }
                    heldKeys.stop()
                    cancelWalkJump()
                    onWalkTrainBoard?(nil)
                    return
                }
                if let name = current.name,
                   (name.hasPrefix("busStop:") || name == "busStopShelter" || name == "busStopSign" || name == "busStopBoard"),
                   let root = scene?.rootNode {
                    let id = ID(name.dropFirst("busStop:".count)) ?? 0
                    let point = root.convertPosition(hit.worldCoordinates, from: nil)
                    guard hypot(point.x - walkPosition.x, point.z - walkPosition.z) <= 1.2 else {
                        onWalkEntranceFailure?()
                        return
                    }
                    heldKeys.stop()
                    onWalkBusStop?(id, walkPosition)
                    return
                }
                if let name = current.name, name.hasPrefix("telephoneBooth:"),
                   interactionSnapshot != nil,
                   let booth = TelephoneBoothLayout.position(named: name, among: interactionTelephoneBooths),
                   let root = scene?.rootNode {
                    let point = root.convertPosition(hit.worldCoordinates, from: nil)
                    guard hypot(point.x - walkPosition.x, point.z - walkPosition.z) <= 1.2 else {
                        onWalkEntranceFailure?()
                        return
                    }
                    heldKeys.stop()
                    onWalkTelephone?(booth)
                    return
                }
                if current.name == "bridgeLever:bank" || current.name == "bridgeLever:castle" {
                    if let root = scene?.rootNode {
                        let point = root.convertPosition(hit.worldCoordinates, from: nil)
                        guard hypot(point.x - walkPosition.x, point.z - walkPosition.z) <= 1.2 else {
                            onWalkEntranceFailure?()
                            return
                        }
                    }
                    onOpenBridge?()
                    return
                }
                if let name = current.name, name.hasPrefix("mapFigure:worker:"),
                   let id = ID(name.dropFirst("mapFigure:worker:".count)) {
                    if let root = scene?.rootNode {
                        let point = root.convertPosition(hit.worldCoordinates, from: nil)
                        guard hypot(point.x - walkPosition.x, point.z - walkPosition.z) <= 1.2 else {
                            onWalkResidentTooFar?()
                            return
                        }
                    }
                    onWalkResident?(id)
                    return
                }
                if let name = current.name, let id = walkBuildingID(from: name) {
                    if id == castleBuildingID {
                        guard castleEntranceHit else {
                            onWalkEntranceFailure?()
                            return
                        }
                        guard castleBridge == .open else {
                            onWalkCastleEntryFailure?(.bridgeNotOpen)
                            return
                        }
                        guard isAtCastleApproach() else {
                            onWalkCastleEntryFailure?(.notAtApproach)
                            return
                        }
                    }
                    if id != castleBuildingID, let root = scene?.rootNode {
                        let point = root.convertPosition(hit.worldCoordinates, from: nil)
                        guard hypot(point.x - walkPosition.x, point.z - walkPosition.z) <= 1.2 else {
                            onWalkEntranceFailure?()
                            return
                        }
                        let type = interactionSnapshot?.buildings.first(where: { $0.id == id })?.type
                        let needsDoor = interactionSnapshot?.houses.contains(where: { $0.id == id }) == true ||
                            (type != nil && type != .market && type != .farmPlants &&
                             type != .farmAnimals && type != .chickenCoop)
                        if needsDoor && hit.node.name != "walkEntrance" {
                            onWalkEntranceFailure?()
                            return
                        }
                    }
                    onWalkBuilding?(id)
                    return
                }
                node = current.parent
            }
            return
        }

        let hits = hitTest(point, options: [
            .searchMode: SCNHitTestSearchMode.all.rawValue
        ]).filter {
            !SeasonalScenery.isDecoration($0.node) && !LANTravellerDisplay.contains($0.node)
        }.prefix(1)
        if let hit = hits.first, LANRemoteVillageDisplay.contains(hit.node) { return }
        if let hit = hits.first {
            var node: SCNNode? = hit.node
            while let current = node {
                if current.name?.hasPrefix("scavengerSearchItem:") == true { return }
                if current.name?.hasPrefix("bridgeLever:") == true {
                    onOpenBridge?()
                    return
                }
                if let name = current.name, name.hasPrefix("animalID:"),
                   let id = ID(name.dropFirst("animalID:".count)),
                   let animal = interactionSnapshot?.animals.first(where: {
                       $0.id == id && $0.position != nil
                   }) {
                    audio?.playAnimalClick(animal.kind)
                    break
                }
                node = current.parent
            }
        }
        for hit in hits {
            var node: SCNNode? = hit.node
            while let current = node {
                if current.name?.hasPrefix("scavengerSearchItem:") == true { return }
                if let name = current.name, name.hasPrefix("animalID:"),
                   let id = ID(name.dropFirst("animalID:".count)),
                   interactionSnapshot?.animals.contains(where: { $0.id == id }) == true {
                    return
                }
                // A villager in front of a building must not open that building.
                if current.name?.hasPrefix("mapFigure:") == true { return }
                if let name = current.name, name.hasPrefix("select:") {
                    onSelect?(String(name.dropFirst(7))); return
                }
                node = current.parent
            }
        }
        onSelect?(nil)
    }

    private func walkBuildingID(from nodeName: String) -> ID? {
        guard nodeName.hasPrefix("select:") else { return nil }
        let selection = String(nodeName.dropFirst("select:".count))
        if selection == "__castle__" { return castleBuildingID }
        for prefix in ["house:", "building:"] where selection.hasPrefix(prefix) {
            return ID(selection.dropFirst(prefix.count))
        }
        return nil
    }

    private static func isFairCollisionGeometry(_ node: SCNNode) -> Bool {
        var current: SCNNode? = node
        while let item = current {
            if item.name == FairSiteScenery.barrierName || item.name == FairSiteScenery.obstacleName {
                return true
            }
            current = item.parent
        }
        return false
    }

    private static func isFairGate(_ node: SCNNode) -> Bool {
        var current: SCNNode? = node
        while let item = current {
            if item.name == FairSiteScenery.gateName { return true }
            current = item.parent
        }
        return false
    }

    private static func fairAttraction(_ node: SCNNode) -> FairWalkAttraction? {
        var current: SCNNode? = node
        while let item = current {
            if item.name == FairRideNodeBuilder.coasterName { return .rollerCoaster }
            if item.name == FairRideNodeBuilder.carouselName { return .carousel }
            current = item.parent
        }
        return nil
    }

    private static func fairFoodStall(_ node: SCNNode) -> FairFoodStallSide? {
        var current: SCNNode? = node
        while let item = current {
            if let name = item.name, name.hasPrefix("fairFoodStall:") {
                return FairFoodStallSide(rawValue: String(name.dropFirst("fairFoodStall:".count)))
            }
            current = item.parent
        }
        return nil
    }

    private func requestFairFood(_ side: FairFoodStallSide, hit: SCNHitTestResult) {
        if let pending = fairPendingFood {
            onFairFoodResult?(.pending(pending.id, sent: pending.sent))
            return
        }
        guard fairRide == nil, walking, fairVisitAllowed, walkInputEnabled,
              walkState?.isActive == true,
              walkState?.mountedHorse == nil, let visit = fairVisit,
              let snapshot = interactionSnapshot, snapshot.day == visit.day,
              snapshot.fair?.isOpen == true, !snapshot.isPaused,
              snapshot.fair?.foodStalls?.contains(where: { $0.side == side && $0.isStaffed }) == true,
              FairSiteScenery.site(in: snapshot) == visit.site,
              let root = scene?.rootNode,
              FairSiteScenery.contains(walkPosition, site: visit.site, margin: 0) else {
            onFairFoodResult?(.unavailable)
            return
        }
        let stallZ = CGFloat(visit.site.origin.y) + CGFloat(visit.site.depth) - 1
        guard walkPosition.z < stallZ,
              WalkGathering.inReach(hit, root: root, visitor: walkPosition) else {
            onGatheringTooFar?()
            return
        }
        heldKeys.stop()
        cancelWalkJump()
        if !fairLocalAllowed { reportWalkPose() }
        let result = onFairFood?(side, visit.site, snapshot.day) ?? .unavailable
        if case .pending(let id, let sent) = result { fairPendingFood = (id, sent) }
        onFairFoodResult?(result)
    }

    private func requestFairRide(_ attraction: FairWalkAttraction, hit: SCNHitTestResult) {
        guard fairRide == nil, fairPendingRide == nil, walking, fairVisitAllowed, walkInputEnabled,
              let walkState, walkState.isActive,
              walkState.mountedHorse == nil, let visit = fairVisit,
              let snapshot = interactionSnapshot, snapshot.day == visit.day,
              snapshot.fair?.isOpen == true, !snapshot.isPaused,
              let rides = snapshot.fair?.residentRides, rides.active == nil,
              FairSiteScenery.site(in: snapshot) == visit.site,
              let root = scene?.rootNode, let collision = walkCollision,
              collision.allows(x: walkPosition.x, z: walkPosition.z),
              FairSiteScenery.contains(walkPosition, site: visit.site, margin: 0) else {
            onFairRideResult?(.unavailable)
            return
        }
        // Both boarding points are in the clear strip between the models. The
        // visitor must actually walk there; the ride never grants site access.
        let kind: WalkFairRide.Kind
        switch attraction {
        case .rollerCoaster:
            kind = .coaster
        case .carousel:
            kind = .carousel
        }
        let hitPoint = root.convertPosition(hit.worldCoordinates, from: nil)
        guard FairSiteScenery.permitsRideBoarding(attraction, site: visit.site,
                                                 x: Double(walkPosition.x), z: Double(walkPosition.z)),
              hypot(hitPoint.x - walkPosition.x, hitPoint.z - walkPosition.z) <= 1.2 else {
            onFairRideResult?(.unavailable)
            return
        }
        let ride = WalkFairRide(kind: kind, boardingPosition: walkPosition, yaw: walkYaw, pitch: walkPitch)
        // Validate that the exact model and seat exist before committing a start.
        guard ride.present(root: root, camera: SCNNode()) else {
            onFairRideResult?(.unavailable)
            return
        }
        let reservation = UUID()
        guard walkState.reserveFairRide(reservation) else {
            onFairRideResult?(.unavailable)
            return
        }
        fairRideReservation = reservation
        fairRideReservationOwner = walkState
        if !fairLocalAllowed { reportWalkPose() }
        let result = onFairRideStart?(attraction, visit.site, visit.day) ?? .unavailable
        switch result {
        case .started:
            beginFairRide(ride)
        case .pending(let id, _):
            heldKeys.stop()
            cancelWalkJump()
            fairPendingRide = (id, attraction, visit.site, visit.day, ride)
            onFairRideResult?(result)
        case .closed, .unavailable, .saveFailed:
            stopFairRide()
            onFairRideResult?(result)
        }
    }

    private func beginFairRide(_ ride: WalkFairRide) {
        heldKeys.stop()
        cancelWalkJump()
        fairRide = ride
        fairRideLastTime = ProcessInfo.processInfo.systemUptime
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.advanceFairRide() }
        }
        fairRideTimer = timer
        RunLoop.main.add(timer, forMode: .common)
        applyWalkCamera()
        onFairRideResult?(.started)
    }

    private func advanceFairRide() {
        guard let ride = fairRide else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let elapsed = max(0, now - (fairRideLastTime ?? now))
        fairRideLastTime = now
        guard walking, fairVisitAllowed, walkState?.isActive == true,
              let visit = fairVisit, let snapshot = interactionSnapshot,
              !snapshot.isGameOver, snapshot.day == visit.day, snapshot.fair?.isOpen == true,
              FairSiteScenery.site(in: snapshot) == visit.site else {
            stopFairRide()
            DispatchQueue.main.async { [weak self] in self?.walkState?.isActive = false }
            return
        }
        // A rebuild can place new static geometry at the original boarding
        // point. Never animate a dismount into a newly blocked position.
        guard walkCollision?.allows(x: walkPosition.x, z: walkPosition.z) == true else {
            stopFairRide()
            DispatchQueue.main.async { [weak self] in self?.walkState?.isActive = false }
            return
        }
        guard !isHidden, !snapshot.isPaused else { return }
        ride.advance(elapsed)
        if ride.finished {
            let safe = walkCollision?.allows(x: walkPosition.x, z: walkPosition.z) == true
            stopFairRide()
            if !safe {
                DispatchQueue.main.async { [weak self] in self?.walkState?.isActive = false }
            }
        }
        applyWalkCamera()
    }

    private func stopFairRide() {
        fairRideTimer?.invalidate()
        fairRideTimer = nil
        fairRideLastTime = nil
        fairPendingRide = nil
        defer {
            if let reservation = fairRideReservation {
                fairRideReservationOwner?.releaseFairRide(reservation)
                fairRideReservation = nil
                fairRideReservationOwner = nil
                onFairRideEnded?()
            }
        }
        guard let ride = fairRide else { return }
        if let root = scene?.rootNode,
           let site = root.childNode(withName: FairSiteScenery.nodeName, recursively: false) {
            site.childNode(withName: FairRideNodeBuilder.carouselRotatingName, recursively: true)?.eulerAngles.y = 0
            if let car = site.childNode(withName: FairRideNodeBuilder.coasterCarName, recursively: true) {
                car.position = FairRideNodeBuilder.coasterTrackPoint(phase: 0)
                car.eulerAngles.y = 0
            }
        }
        walkYaw = ride.returnYaw
        walkPitch = ride.returnPitch
        fairRide = nil
    }

    private func requestFairAdmission(_ site: FairSiteView) -> EngineController.FairAdmissionOutcome {
        guard walking, fairVisit == nil, fairPendingAdmission == nil, fairVisitAllowed,
              walkState?.isActive == true,
              walkState?.mountedHorse == nil,
              let snapshot = interactionSnapshot, FairSiteScenery.site(in: snapshot) == site,
              let entrance = FairSiteScenery.entrance(site), let root = scene?.rootNode,
              root.childNode(withName: FairSiteScenery.gateName, recursively: true) != nil,
              hypot(entrance.x - walkPosition.x, entrance.edgeZ - walkPosition.z) <= 1.2,
              walkPosition.z < entrance.edgeZ else { return .unavailable }
        guard snapshot.fair?.isOpen == true else { return .closed }

        // Validate both the approach and the clear passage before any charge.
        let openCollision = WalkCollision(root: root, bridgeOpen: castleBridge == .open,
                                          fairSiteOpen: true)
        let outside = entrance.outside, inside = entrance.inside
        guard openCollision.allows(x: outside.x, z: outside.z,
                                   fromX: walkPosition.x, fromZ: walkPosition.z),
              openCollision.allows(x: inside.x, z: inside.z,
                                   fromX: outside.x, fromZ: outside.z) else { return .unavailable }
        if !fairLocalAllowed { reportWalkPose() }
        let result = onFairAdmission?(site, snapshot.day) ?? .unavailable
        switch result {
        case .charged, .alreadyPaid:
            fairVisit = (site, snapshot.day)
            walkState?.recordFairAdmission()
            root.childNode(withName: FairSiteScenery.gateName, recursively: true)?.isHidden = true
            walkCollision = openCollision
        case .pending(let id, let sent):
            fairPendingAdmission = (id, site, snapshot.day, sent)
        case .closed, .unavailable, .saveFailed:
            break
        }
        return result
    }

    func applyRemoteFairReply(_ reply: RemoteFairActionReply?) {
        guard let reply else { return }
        if reply.request.requestID == fairPendingFood?.id {
            fairPendingFood = nil
            let result: EngineController.FairFoodOutcome
            switch reply.outcome {
            case .foodServed: result = .served
            case .rejected(.closed): result = .closed
            default: result = .unavailable
            }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.walking, self.fairVisit != nil else { return }
                self.onFairFoodResult?(result)
            }
            return
        }
        if let pending = fairPendingRide, reply.request.requestID == pending.id {
            fairPendingRide = nil
            guard case .rideStarted = reply.outcome, walking, fairVisitAllowed,
                 walkState?.isActive == true, walkState?.mountedHorse == nil,
                 let visit = fairVisit, visit.site == pending.site, visit.day == pending.day,
                 let snapshot = interactionSnapshot, snapshot.day == pending.day,
                 !snapshot.isGameOver, !snapshot.isPaused, snapshot.fair?.isOpen == true,
                 snapshot.fair?.residentRides?.active == nil,
                 FairSiteScenery.site(in: snapshot) == pending.site,
                 FairSiteScenery.permitsRideBoarding(pending.attraction, site: pending.site,
                                                     x: Double(walkPosition.x), z: Double(walkPosition.z)),
                 hypot(walkPosition.x - pending.ride.boardingPosition.x,
                       walkPosition.z - pending.ride.boardingPosition.z) <= 0.05,
                 let root = scene?.rootNode,
                 walkCollision?.allows(x: walkPosition.x, z: walkPosition.z) == true,
                 pending.ride.present(root: root, camera: SCNNode()) else {
               stopFairRide()
               onFairRideResult?(.unavailable)
               return
            }
            beginFairRide(pending.ride)
            return
        }
        guard let pending = fairPendingAdmission,
              reply.request.requestID == pending.id else { return }
        fairPendingAdmission = nil
        func report(_ result: EngineController.FairAdmissionOutcome) {
            DispatchQueue.main.async { [weak self] in
                guard let self, self.walking else { return }
                self.onFairAdmissionResult?(result)
            }
        }
        guard case .admitted(let admission) = reply.outcome else {
            if case .rejected(.closed) = reply.outcome { report(.closed) }
            else { report(.unavailable) }
            return
        }
        guard walking, fairVisit == nil, fairVisitAllowed,
              walkState?.isActive == true, walkState?.mountedHorse == nil,
              let snapshot = interactionSnapshot, snapshot.day == pending.day,
              snapshot.fair?.isOpen == true, FairSiteScenery.site(in: snapshot) == pending.site,
              let entrance = FairSiteScenery.entrance(pending.site), let root = scene?.rootNode,
              root.childNode(withName: FairSiteScenery.gateName, recursively: true) != nil,
              hypot(entrance.x - walkPosition.x, entrance.edgeZ - walkPosition.z) <= 1.2,
              walkPosition.z < entrance.edgeZ else {
            report(.unavailable)
            return
        }
        let collision = WalkCollision(root: root, bridgeOpen: castleBridge == .open, fairSiteOpen: true)
        guard collision.allows(x: entrance.outside.x, z: entrance.outside.z,
                               fromX: walkPosition.x, fromZ: walkPosition.z),
              collision.allows(x: entrance.inside.x, z: entrance.inside.z,
                               fromX: entrance.outside.x, fromZ: entrance.outside.z) else {
            report(.unavailable)
            return
        }
        fairVisit = (pending.site, pending.day)
        walkState?.recordFairAdmission()
        root.childNode(withName: FairSiteScenery.gateName, recursively: true)?.isHidden = true
        walkCollision = collision
        report(admission == .charged ? .charged : .alreadyPaid)
    }

    private func isAtCastleApproach() -> Bool {
        guard let snapshot = interactionSnapshot else { return false }
        return WalkBridgePassage.canEnterCastle(visitor: walkPosition, castle: snapshot.castle.position)
    }

    override func scrollWheel(with event: NSEvent) {
        guard !walking else { return }
        if isMap && event.hasPreciseScrollingDeltas && !event.modifierFlags.contains(.control) {
            pan(dx: event.scrollingDeltaX, dy: event.scrollingDeltaY)
        } else {
            zoom(by: exp(-Double(event.scrollingDeltaY) * 0.015))
        }
    }
    override func magnify(with event: NSEvent) {
        guard !walking else { return }
        zoom(by: exp(-Double(event.magnification)))
    }
    override func rotate(with event: NSEvent) {
        guard !walking, isMap, lowAngle else { return }
        rotateStreetView(by: Double(event.rotation) * .pi / 180)
    }
    private func rotateStreetView(by delta: Double) {
        guard lowAngle, delta.isFinite, delta != 0 else { return }
        let next = (rotation + delta).truncatingRemainder(dividingBy: 2 * .pi)
        applyCamera(zoom: pointOfView?.camera?.orthographicScale ?? Self.initialZoom,
                    rotation: next, lowAngle: true, resetVersion: resetVersion)
        onRotation?(next)
    }
    override var acceptsFirstResponder: Bool { isMap || super.acceptsFirstResponder }
    override func keyDown(with event: NSEvent) {
        guard isMap, event.modifierFlags.intersection(.deviceIndependentFlagsMask).isDisjoint(with: [.command, .control, .option]) else {
            super.keyDown(with: event)
            return
        }
        if walking {
            guard walkInputEnabled else { return }
            if let ride = fairRide {
                if event.keyCode == 53 && !event.isARepeat { ride.requestStop() }
                return
            }
            if event.keyCode == 53, walkGathering.object != nil {
                cancelWalkGathering()
                return
            }
            if event.keyCode == 49 {
                if !event.isARepeat {
                    if let seat = parkSeat {
                        parkSeat = nil
                        walkYaw = seat.yaw
                        walkPitch = seat.pitch
                        applyWalkCamera()
                    } else if WalkFeatureAvailability.jump {
                        startWalkJump()
                    } else {
                        walkState?.showNotice("Springen geblokkeerd: ondergrond en botsingen nog niet gereed. / Jumping blocked: terrain and collision are not ready.")
                    }
                }
                return
            }
            if event.keyCode == 9 {
                if !event.isARepeat {
                    if WalkFeatureAvailability.thirdPerson {
                        walkState?.togglePerspective()
                    } else {
                        walkState?.showNotice("Derde persoon geblokkeerd: camera en botsingen nog niet gereed. / Third person blocked: camera and collision are not ready.")
                    }
                }
                return
            }
            if WalkModeState.Direction.key(event.keyCode) != nil {
                heldKeys.down(event.keyCode) { [weak self] direction, elapsed in
                    self?.stepWalk(direction, elapsedSeconds: elapsed)
                }
            }
            else { super.keyDown(with: event) }
            return
        }

        switch event.keyCode {
        case 123: pan(dx: 60, dy: 0)
        case 124: pan(dx: -60, dy: 0)
        case 125: pan(dx: 0, dy: 60)
        case 126: pan(dx: 0, dy: -60)
        default: super.keyDown(with: event)
        }
    }

    override func keyUp(with event: NSEvent) {
        if walking && WalkModeState.Direction.key(event.keyCode) != nil {
            heldKeys.up(event.keyCode)
            if !heldKeys.isTranslationHeld, let walkAvatar {
                pausedWalkGait.stop()
                if scene?.isPaused != true { WalkAvatar.stopMovement(on: walkAvatar) }
            }
        } else {
            super.keyUp(with: event)
        }
    }

    override func resignFirstResponder() -> Bool {
        heldKeys.stop()
        pausedWalkGait.stop()
        if scene?.isPaused != true, let walkAvatar { WalkAvatar.stopMovement(on: walkAvatar) }
        return super.resignFirstResponder()
    }

    private func zoom(by factor: Double) {
        guard let camera = pointOfView?.camera else { return }
        camera.orthographicScale = min(maximumZoom, max(minimumZoom, camera.orthographicScale * factor))
        onZoom?(camera.orthographicScale)
    }

    private func triggerMeadowHorseAction(_ action: (id: ID, action: MeadowHorseAction), root: SCNNode, camera: SCNNode) {
        if action.action == .dismount {
            guard let mounted = walkState?.mountedHorse, mounted.horseID == action.id else { return }
            dismountHorse(mounted: mounted, root: root)
            return
        }
        if action.action == .whistle {
            startFollowingHorse(id: action.id, root: root)
            return
        }
        if action.action == .sendHome {
            if isFollowingHorse(action.id) {
                returnFollowingHorseHome()
                return
            }
            if let tied = removeTether(for: action.id) {
                let now = ProcessInfo.processInfo.systemUptime
                meadowHorseReturns[action.id] = MeadowHorseReturn(
                    horse: tied.horse, home: tied.home, nextAttempt: now, lastUpdate: now)
                startMeadowHorseReturnTimer()
                return
            }
            guard var journey = meadowHorseReturns[action.id] else {
                onWalkEntranceFailure?()
                return
            }
            journey.sendHome(now: ProcessInfo.processInfo.systemUptime)
            meadowHorseReturns[action.id] = journey
            startMeadowHorseReturnTimer()
            return
        }
        let nodeName = "walkMeadowHorse:\(action.id)"
        let horse = WalkMeadowHorseHitSelection.actionHorse(id: action.id, in: root)
        guard let horse else { return }
        switch action.action {
        case .pet, .brush:
            heldKeys.stop()
            pausedWalkGait.stop()
            if let walkAvatar { WalkAvatar.stopMovement(on: walkAvatar) }
            let arm = walkAvatar?.isHidden == false
                ? walkAvatar?.childNode(withName: "walkAvatarArm:right", recursively: true) : nil
            meadowPetting.begin(horse: horse, camera: camera, arm: arm, appearance: walkAppearance,
                                brushing: action.action == .brush) { }
        case .ride:
            guard walkState?.mountedHorse == nil,
                  horse.name?.hasPrefix("walkMeadowHorseReturning:") != true else { return }
            if let duplicate = root.childNode(withName: nodeName, recursively: true), duplicate !== horse {
                duplicate.removeFromParentNode()
            }
            if meadowHorseFollower?.id == action.id { meadowHorseFollower = nil }
            _ = removeTether(for: action.id)
            let home = meadowHorseHomes[action.id] ?? root.convertPosition(horse.worldPosition, from: nil)
            meadowHorseHomes[action.id] = home
            horse.removeAction(forKey: "meadowHorseReturn")
            meadowHorseReturns.removeValue(forKey: action.id)
            let worldPosition = root.convertPosition(horse.worldPosition, from: nil)
            if horse.parent !== root {
                horse.removeFromParentNode()
                root.addChildNode(horse)
            }
            horse.position = worldPosition
            horse.name = "walkMeadowHorse:\(action.id)"
            mountedHorseNode = horse
            mountedHorseRideActive = true
            mountedHorseRideID = action.id
            let name = interactionSnapshot?.meadows
                .flatMap { meadow in meadow.horseIDs.enumerated().compactMap { index, horseID in
                    horseID == action.id && meadow.horseNames.indices.contains(index) ? meadow.horseNames[index] : nil
                } }.first ?? "Horse"
            walkState?.mountedHorse = MountedHorseState(horseID: action.id, name: name, homePosition: home)
            updateMeadowGates(root: root)
            walkCollision = makeWalkCollision(root: root, bridgeOpen: castleBridge == .open)
        case .dismount, .sendHome, .whistle:
            break
        }
    }

    func isFollowingHorse(_ id: ID) -> Bool {
        meadowHorseFollower?.id == id
    }

    private func startFollowingHorse(id: ID, root: SCNNode) {
        guard canWhistleFavoriteHorse, walkState?.isActive == true, walkState?.mountedHorse == nil,
              !walkIndoors, interactionSnapshot?.meadows.contains(where: { $0.horseIDs.contains(id) }) == true,
              let horse = WalkMeadowHorseHitSelection.actionHorse(id: id, in: root) ??
                  root.childNode(withName: "walkMeadowHorseReturning:\(id)", recursively: true) else {
            onWalkEntranceFailure?()
            return
        }
        if meadowHorseFollower?.id == id { return }
        if meadowHorseFollower != nil { returnFollowingHorseHome() }
        let tied = removeTether(for: id)
        let home = tied?.home ?? meadowHorseReturns.removeValue(forKey: id)?.home ?? meadowHorseHomes[id] ??
            root.convertPosition(horse.worldPosition, from: nil)
        meadowHorseHomes[id] = home
        let position = root.convertPosition(horse.worldPosition, from: nil)
        if let duplicate = root.childNode(withName: "walkMeadowHorse:\(id)", recursively: true), duplicate !== horse {
            duplicate.removeFromParentNode()
        }
        if horse.parent !== root {
            horse.removeFromParentNode()
            root.addChildNode(horse)
        }
        horse.position = position
        horse.name = "walkMeadowHorseWaiting:\(id)"
        let now = ProcessInfo.processInfo.systemUptime
        meadowHorseFollower = MeadowHorseFollower(id: id, horse: horse, home: home, lastUpdate: now)
        startMeadowHorseReturnTimer()
        updateMeadowGates(root: root)
        reportMeadowHorseAvailability()
    }

    private func returnFollowingHorseHome() {
        guard let follower = meadowHorseFollower else { return }
        meadowHorseFollower = nil
        let now = ProcessInfo.processInfo.systemUptime
        meadowHorseReturns[follower.id] = MeadowHorseReturn(
            horse: follower.horse, home: follower.home, nextAttempt: now, lastUpdate: now)
        startMeadowHorseReturnTimer()
        if let root = scene?.rootNode { updateMeadowGates(root: root) }
    }

    private static func isDescendant(_ node: SCNNode, of ancestor: SCNNode?) -> Bool {
        guard let ancestor else { return false }
        var current: SCNNode? = node
        while let candidate = current {
            if candidate === ancestor { return true }
            current = candidate.parent
        }
        return false
    }

    private static func hitchingPost(ancestorOf node: SCNNode, root: SCNNode) -> SCNNode? {
        var current: SCNNode? = node
        while let candidate = current, candidate !== root {
            if candidate.name?.hasPrefix("hitchPost:") == true { return candidate }
            current = candidate.parent
        }
        return nil
    }

    func tieHorse(to post: SCNNode, root: SCNNode) {
        guard let postName = post.name,
              !tiedMeadowHorses.values.contains(where: { $0.postName == postName }) else {
            onWalkEntranceFailure?()
            return
        }
        let id: ID
        if let mounted = walkState?.mountedHorse {
            guard hypot(walkPosition.x - post.position.x, walkPosition.z - post.position.z) <= 1.2 else {
                onWalkEntranceFailure?()
                return
            }
            guard dismountHorse(mounted: mounted, root: root) else { return }
            id = mounted.horseID
        } else if let follower = meadowHorseFollower,
                  hypot(follower.horse.position.x - post.position.x,
                        follower.horse.position.z - post.position.z) <= 1.2 {
            id = follower.id
        } else if let waitingID = meadowHorseReturns.keys.sorted().first(where: {
            guard let journey = meadowHorseReturns[$0], journey.route.isEmpty else { return false }
            return hypot(journey.horse.position.x - post.position.x,
                         journey.horse.position.z - post.position.z) <= 1.2
        }) {
            id = waitingID
        } else {
            onWalkEntranceFailure?()
            return
        }
        let horse: SCNNode
        let home: SCNVector3
        if let follower = meadowHorseFollower, follower.id == id {
            horse = follower.horse
            home = follower.home
            meadowHorseFollower = nil
        } else if let journey = meadowHorseReturns.removeValue(forKey: id) {
            horse = journey.horse
            home = journey.home
        } else {
            onWalkEntranceFailure?()
            return
        }
        horse.name = "walkMeadowHorseWaiting:\(id)"
        horse.eulerAngles.x = 0
        for leg in horse.childNodes where leg.name?.hasPrefix("walkHorseLeg:") == true {
            leg.eulerAngles.x = 0
        }
        let rope = makeHorseTether(horse: horse, post: post, root: root)
        tiedMeadowHorses[id] = TiedMeadowHorse(horse: horse, home: home, postName: postName, rope: rope)
        updateMeadowGates(root: root)
        reportMeadowHorseAvailability()
    }

    private func makeHorseTether(horse: SCNNode, post: SCNNode, root: SCNNode) -> SCNNode {
        let a = SIMD3<Float>(Float(horse.position.x), 0.48, Float(horse.position.z))
        let ring = post.childNode(withName: "hitchRing", recursively: false)
        let attachment = ring.map { root.convertPosition($0.worldPosition, from: nil) } ??
            SCNVector3(post.position.x, post.position.y + WalkHitchingPostLayout.ringHeight, post.position.z)
        let b = SIMD3<Float>(Float(attachment.x), Float(attachment.y), Float(attachment.z))
        let delta = b - a
        let geometry = SCNCylinder(radius: 0.012, height: CGFloat(simd_length(delta)))
        geometry.firstMaterial?.diffuse.contents = Palette.color("#b7996f")
        let rope = SCNNode(geometry: geometry)
        rope.name = "walkHorseTether"
        let middle = (a + b) / 2
        rope.position = SCNVector3(middle.x, middle.y, middle.z)
        rope.simdOrientation = simd_quatf(from: SIMD3<Float>(0, 1, 0), to: simd_normalize(delta))
        root.addChildNode(rope)
        return rope
    }

    @discardableResult
    private func removeTether(for id: ID) -> TiedMeadowHorse? {
        guard let tied = tiedMeadowHorses.removeValue(forKey: id) else { return nil }
        tied.rope.removeFromParentNode()
        return tied
    }

    @discardableResult
    private func dismountHorse(mounted: MountedHorseState, root: SCNNode) -> Bool {
        let nodeName = "walkMeadowHorse:\(mounted.horseID)"
        guard let horse = mountedHorseNode ?? root.childNode(withName: nodeName, recursively: true) else {
            onWalkEntranceFailure?()
            return false
        }
        let collision = WalkCollision(root: root, bridgeOpen: castleBridge == .open,
                                      bridgeEscapeAllowed: bridgeEscapeAvailable,
                                      fairSiteOpen: fairVisit != nil)
        guard let destination = WalkHorseDismountPosition.resolve(from: walkPosition, yaw: walkYaw,
                canMove: { collision.allows(x: $0, z: $1, fromX: self.walkPosition.x, fromZ: self.walkPosition.z) })
        else {
            onWalkEntranceFailure?()
            return false
        }
        if horse.parent !== root {
            horse.removeFromParentNode()
            root.addChildNode(horse)
        }
        horse.position = SCNVector3(walkPosition.x, 0, walkPosition.z)
        horse.eulerAngles = SCNVector3(0, walkYaw + .pi, 0)
        horse.isHidden = false
        horse.name = "walkMeadowHorseWaiting:\(mounted.horseID)"
        let home = meadowHorseHomes[mounted.horseID] ?? mounted.homePosition
        let now = ProcessInfo.processInfo.systemUptime
        meadowHorseReturns[mounted.horseID] = MeadowHorseReturn(
            horse: horse, home: home, nextAttempt: now + 15, lastUpdate: now)
        startMeadowHorseReturnTimer()
        heldKeys.stop()
        walkPosition = destination
        mountedHorseNode = nil
        mountedHorseRideActive = false
        mountedHorseRideID = nil
        walkState?.mountedHorse = nil
        walkCollision = makeWalkCollision(root: root, bridgeOpen: castleBridge == .open)
        applyWalkCamera()
        return true
    }

    private func startMeadowHorseReturnTimer() {
        guard meadowHorseReturnTimer == nil else { return }
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            self?.advanceMeadowHorseReturns()
        }
        meadowHorseReturnTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func advanceMeadowHorseReturns(now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        guard let root = scene?.rootNode else { return }
        advanceMeadowHorseFollower(root: root, now: now)
        for id in meadowHorseReturns.keys.sorted() {
            guard var journey = meadowHorseReturns[id] else { continue }
            let horse = journey.horse
            guard horse.parent === root else {
                meadowHorseReturns.removeValue(forKey: id)
                continue
            }
            if journey.route.isEmpty {
                guard now >= journey.nextAttempt else { continue }
                guard let meadow = interactionSnapshot?.meadows.first(where: { $0.horseIDs.contains(id) }) else {
                    if !journey.reportedFailure {
                        NSLog("Walk horse %lld: home meadow is unavailable; retrying.", id)
                        journey.reportedFailure = true
                    }
                    journey.nextAttempt = now + 5
                    meadowHorseReturns[id] = journey
                    continue
                }
                let collision = WalkCollision(root: root, bridgeOpen: castleBridge == .open,
                                              visitorRadius: MeadowAccess.horseRadius, ignoredMeadowHorseID: id,
                                              openMeadowGateID: meadow.id)
                let settledCollision = WalkCollision(root: root, bridgeOpen: castleBridge == .open,
                                                     visitorRadius: MeadowAccess.horseRadius,
                                                     ignoredMeadowHorseID: id,
                                                     closedMeadowGateID: meadow.id)
                let route = WalkMeadowHorseReturnRoute.resolve(from: horse.position, home: journey.home,
                                                               meadow: meadow, collision: collision,
                                                               settledCollision: settledCollision)
                guard let route else {
                    if !journey.reportedFailure {
                        NSLog("Walk horse %lld: no safe route home; retrying.", id)
                        journey.reportedFailure = true
                    }
                    journey.nextAttempt = now + 5
                    meadowHorseReturns[id] = journey
                    continue
                }
                journey.route = route
                journey.nextPoint = 1
                journey.lastUpdate = now
                horse.name = "walkMeadowHorseReturning:\(id)"
                meadowHorseReturns[id] = journey
                updateMeadowGates(root: root)
            }
            var remaining = CGFloat(min(0.1, max(0, now - journey.lastUpdate))) *
                CGFloat(Double(Balance.minutesPerDay) /
                        (Balance.walkingMinutesPerHouseWidth * Balance.realSecondsPerDay))
            journey.lastUpdate = now
            SCNTransaction.begin()
            SCNTransaction.disableActions = true
            while remaining > 0 && journey.nextPoint < journey.route.count {
                let target = journey.route[journey.nextPoint]
                let dx = target.x - horse.position.x
                let dz = target.z - horse.position.z
                let distance = hypot(dx, dz)
                if distance < 0.0001 {
                    journey.nextPoint += 1
                    continue
                }
                horse.eulerAngles.y = atan2(dx, dz)
                let step = min(remaining, distance)
                horse.position.x += dx / distance * step
                horse.position.z += dz / distance * step
                remaining -= step
                if step >= distance { journey.nextPoint += 1 }
            }
            if journey.nextPoint >= journey.route.count {
                if let destination = journey.route.last { horse.position = destination }
                horse.name = "walkMeadowHorse:\(id)"
                for leg in horse.childNodes where leg.name == "horseLeg" {
                    leg.eulerAngles.x = 0
                }
                meadowHorseReturns.removeValue(forKey: id)
                updateMeadowGates(root: root)
                reportMeadowHorseAvailability()
            } else {
                for leg in horse.childNodes where leg.name == "horseLeg" {
                    let phase = leg.position.x * leg.position.z < 0 ? Double.pi : 0
                    leg.eulerAngles.x = CGFloat(sin(now * 5 + phase)) * 0.22
                }
                meadowHorseReturns[id] = journey
            }
            SCNTransaction.commit()
        }
        if meadowHorseReturns.isEmpty && meadowHorseFollower == nil {
            meadowHorseReturnTimer?.invalidate()
            meadowHorseReturnTimer = nil
        }
    }

    private func advanceMeadowHorseFollower(root: SCNNode, now: TimeInterval) {
        guard var follower = meadowHorseFollower else { return }
        guard follower.horse.parent === root else {
            meadowHorseFollower = nil
            return
        }
        guard walkState?.isActive == true, !walkIndoors, !isHidden else {
            returnFollowingHorseHome()
            return
        }
        guard let meadow = interactionSnapshot?.meadows.first(where: { $0.horseIDs.contains(follower.id) }) else {
            NSLog("Walk horse %lld: home meadow is unavailable.", follower.id)
            follower.horse.removeFromParentNode()
            meadowHorseFollower = nil
            reportMeadowHorseAvailability()
            return
        }
        let distance = hypot(follower.horse.position.x - walkPosition.x, follower.horse.position.z - walkPosition.z)
        let closeAndReachable = distance < 1.05 && WalkCollision(
            root: root, bridgeOpen: castleBridge == .open, visitorRadius: MeadowAccess.horseRadius,
            ignoredMeadowHorseID: follower.id, closedMeadowGateID: meadow.id
        ).allows(x: walkPosition.x, z: walkPosition.z,
                 fromX: follower.horse.position.x, fromZ: follower.horse.position.z)
        if closeAndReachable {
            follower.route = []
            follower.collision = nil
            follower.lastUpdate = now
            for leg in follower.horse.childNodes where leg.name == "horseLeg" { leg.eulerAngles.x = 0 }
            meadowHorseFollower = follower
            updateMeadowGates(root: root)
            return
        }
        let targetMoved = follower.target.map {
            hypot($0.x - walkPosition.x, $0.z - walkPosition.z) > 0.6
        } ?? true
        if now >= follower.nextPlan && (follower.route.isEmpty || targetMoved) {
            let collision = WalkCollision(root: root, bridgeOpen: castleBridge == .open,
                                          visitorRadius: MeadowAccess.horseRadius,
                                          ignoredMeadowHorseID: follower.id, openMeadowGateID: meadow.id)
            let settled = WalkCollision(root: root, bridgeOpen: castleBridge == .open,
                                        visitorRadius: MeadowAccess.horseRadius,
                                        ignoredMeadowHorseID: follower.id, closedMeadowGateID: meadow.id)
            let visitorSide = WalkCollision(root: root, bridgeOpen: castleBridge == .open,
                                            visitorRadius: 0, ignoredMeadowHorseID: follower.id,
                                            closedMeadowGateID: meadow.id)
            let visitorPointClear = visitorSide.allows(x: walkPosition.x, z: walkPosition.z)
            let directions: [(CGFloat, CGFloat)] = [(1, 0), (-1, 0), (0, 1), (0, -1),
                                                     (0.7, 0.7), (-0.7, 0.7), (0.7, -0.7), (-0.7, -0.7)]
            let candidates = [CGFloat(0.6), 0.8, 1.0].flatMap { distance in
                directions.map { SCNVector3(walkPosition.x + $0.0 * distance, 0,
                                             walkPosition.z + $0.1 * distance) }
            }
                .filter {
                    collision.allows(x: $0.x, z: $0.z) &&
                        (!visitorPointClear ||
                         visitorSide.allows(x: walkPosition.x, z: walkPosition.z, fromX: $0.x, fromZ: $0.z))
                }
                .sorted {
                    let left = hypot($0.x - follower.horse.position.x, $0.z - follower.horse.position.z)
                    let right = hypot($1.x - follower.horse.position.x, $1.z - follower.horse.position.z)
                    if left != right { return left < right }
                    return $0.z == $1.z ? $0.x < $1.x : $0.z < $1.z
                }
            var route: [SCNVector3]?
            if let target = candidates.first(where: {
                collision.allows(x: $0.x, z: $0.z, fromX: follower.horse.position.x,
                                 fromZ: follower.horse.position.z)
            }) {
                route = [follower.horse.position, target]
            } else {
                for attempt in 0..<min(2, candidates.count) {
                    let target = candidates[(follower.candidateOffset + attempt) % candidates.count]
                    route = WalkMeadowHorseFollowRoute.resolve(from: follower.horse.position, to: target,
                                                               meadow: meadow, collision: collision,
                                                               settledCollision: settled)
                    if route != nil { break }
                }
            }
            if !candidates.isEmpty { follower.candidateOffset = (follower.candidateOffset + 2) % candidates.count }
            follower.nextPlan = now + 1
            if let route {
                follower.route = route
                follower.nextPoint = 1
                follower.target = walkPosition
                follower.collision = collision
                follower.reportedFailure = false
            } else {
                follower.route = []
                follower.collision = nil
                if !follower.reportedFailure {
                    NSLog("Walk horse %lld: no safe route to the visitor; retrying.", follower.id)
                    follower.reportedFailure = true
                }
            }
        }
        var remaining = CGFloat(min(0.1, max(0, now - follower.lastUpdate))) *
            CGFloat(2 * Double(Balance.minutesPerDay) /
                    (Balance.walkingMinutesPerHouseWidth * Balance.realSecondsPerDay))
        follower.lastUpdate = now
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        while remaining > 0 && follower.nextPoint < follower.route.count {
            let target = follower.route[follower.nextPoint]
            let dx = target.x - follower.horse.position.x, dz = target.z - follower.horse.position.z
            let length = hypot(dx, dz)
            if length < 0.0001 {
                follower.nextPoint += 1
                continue
            }
            let step = min(remaining, length)
            let x = follower.horse.position.x + dx / length * step
            let z = follower.horse.position.z + dz / length * step
            guard follower.collision?.allows(x: x, z: z, fromX: follower.horse.position.x,
                                              fromZ: follower.horse.position.z) == true else {
                follower.route = []
                follower.nextPlan = now
                break
            }
            follower.horse.eulerAngles.y = atan2(dx, dz)
            follower.horse.position.x = x
            follower.horse.position.z = z
            remaining -= step
            if step >= length { follower.nextPoint += 1 }
        }
        if follower.nextPoint >= follower.route.count { follower.route = [] }
        for leg in follower.horse.childNodes where leg.name == "horseLeg" {
            let phase = leg.position.x * leg.position.z < 0 ? Double.pi : 0
            leg.eulerAngles.x = follower.route.isEmpty ? 0 : CGFloat(sin(now * 8 + phase)) * 0.3
        }
        SCNTransaction.commit()
        meadowHorseFollower = follower
        updateMeadowGates(root: root)
    }

    private func updateMeadowGates(root: SCNNode) {
        guard let snapshot = interactionSnapshot else { return }
        var changed = false
        for meadow in snapshot.meadows {
            let returning = meadow.horseIDs.contains { id in
                guard let journey = meadowHorseReturns[id] else { return false }
                return !journey.route.isEmpty
            }
            let following = meadowHorseFollower.map { follower in
                meadow.horseIDs.contains(follower.id) && !follower.route.isEmpty &&
                    abs(follower.horse.position.x - CGFloat(meadow.position.x)) < 1.1 &&
                    abs(follower.horse.position.z - CGFloat(meadow.position.y)) < 1.3
            } ?? false
            let open = returning || following
            guard let node = root.childNode(withName: "walkMeadow:\(meadow.id)", recursively: true) else { continue }
            node.enumerateChildNodes { child, _ in
                guard child.name == "meadowFenceGate", child.isHidden != open else { return }
                child.isHidden = open
                changed = true
            }
        }
        if changed {
            walkCollision = makeWalkCollision(root: root, bridgeOpen: castleBridge == .open)
        }
    }

    private func makeWalkCollision(root: SCNNode, bridgeOpen: Bool) -> WalkCollision {
        guard let horseID = walkState?.mountedHorse?.horseID else {
            return WalkCollision(root: root, bridgeOpen: bridgeOpen,
                                 bridgeEscapeAllowed: bridgeEscapeAvailable,
                                 fairSiteOpen: fairVisit != nil)
        }
        return WalkCollision(root: root, bridgeOpen: bridgeOpen,
                             visitorRadius: MeadowAccess.horseRadius, ignoredMeadowHorseID: horseID,
                             bridgeEscapeAllowed: bridgeEscapeAvailable)
    }

    private func moveVisitorOutOfFairSite(_ snapshot: WorldSnapshot, collision: WalkCollision) -> Bool {
        guard let site = FairSiteScenery.site(in: snapshot),
              FairSiteScenery.contains(walkPosition, site: site, margin: 0.7),
              !collision.allows(x: walkPosition.x, z: walkPosition.z) else { return true }
        guard let safe = FairSiteScenery.nearestOutside(walkPosition, site: site,
                                                       allows: {
                                                           collision.allows(x: $0, z: $1) &&
                                                               self.fairEvacuationAvoidsTracks(snapshot: snapshot,
                                                                                               x: $0, z: $1)
                                                       }) else {
            return false
        }
        cancelWalkJump()
        parkSeat = nil
        walkPosition = safe
        return true
    }

    private func fairEvacuationAvoidsTracks(snapshot: WorldSnapshot, x: CGFloat, z: CGFloat) -> Bool {
        guard let walkState else { return false }
        let connection: LANRailConnection
        if let current = walkRailConnection {
            connection = current
        } else if walkState.multiplayerSessionActive {
            return false
        } else if hasSeenWalkRailContext {
            // After a disconnect, use the last layout only to exclude a
            // crossing of its corridor, not to assert train clearance. The
            // geometry also requires it to match this snapshot's station.
            guard let last = lastWalkRailConnection else { return false }
            connection = last
        } else {
            return true
        }
        // Use the larger mounted collision radius for either kind of visitor.
        let radius = MeadowAccess.horseRadius
        return RailCrossingGeometry.fairEvacuationAvoidsTracks(
            snapshot: snapshot, connection: connection,
            from: .init(x: Double(walkPosition.x), y: Double(walkPosition.z)),
            to: .init(x: Double(x), y: Double(z)),
            collisionRadius: Double(radius)
        )
    }

    func preserveTransientMeadowHorses(from oldRoot: SCNNode, to newRoot: SCNNode) {
        if var follower = meadowHorseFollower {
            follower.route = []
            follower.collision = nil
            follower.nextPlan = 0
            meadowHorseFollower = follower
        }
        for id in Array(meadowHorseReturns.keys) {
            guard var journey = meadowHorseReturns[id], !journey.route.isEmpty else { continue }
            journey.route = []
            journey.nextAttempt = ProcessInfo.processInfo.systemUptime
            journey.reportedFailure = false
            meadowHorseReturns[id] = journey
        }
        let prefixes = ["walkMeadowHorse:", "walkMeadowHorseWaiting:", "walkMeadowHorseReturning:"]
        for horse in oldRoot.childNodes {
            guard let name = horse.name,
                  let prefix = prefixes.first(where: { name.hasPrefix($0) }),
                  let id = ID(name.dropFirst(prefix.count)) else { continue }
            newRoot.childNode(withName: "walkMeadowHorse:\(id)", recursively: true)?.removeFromParentNode()
            horse.removeFromParentNode()
            newRoot.addChildNode(horse)
        }
        for id in tiedMeadowHorses.keys.sorted() {
            guard let tied = tiedMeadowHorses[id] else { continue }
            tied.rope.removeFromParentNode()
            guard let post = newRoot.childNode(withName: tied.postName, recursively: false) else {
                NSLog("Walk horse %lld: hitching post no longer exists; returning home.", id)
                tiedMeadowHorses.removeValue(forKey: id)
                let now = ProcessInfo.processInfo.systemUptime
                meadowHorseReturns[id] = MeadowHorseReturn(
                    horse: tied.horse, home: tied.home, nextAttempt: now, lastUpdate: now)
                startMeadowHorseReturnTimer()
                continue
            }
            let rope = makeHorseTether(horse: tied.horse, post: post, root: newRoot)
            tiedMeadowHorses[id] = TiedMeadowHorse(
                horse: tied.horse, home: tied.home, postName: tied.postName, rope: rope)
        }
    }

    func reportMeadowHorseAvailability() {
        guard let root = scene?.rootNode else { return }
        var unavailable = Set<ID>()
        if let id = walkState?.mountedHorse?.horseID { unavailable.insert(id) }
        root.enumerateChildNodes { node, _ in
            guard let name = node.name else { return }
            let prefix: String
            if name.hasPrefix("walkMeadowHorseReturning:") { prefix = "walkMeadowHorseReturning:" }
            else if name.hasPrefix("walkMeadowHorseWaiting:") { prefix = "walkMeadowHorseWaiting:" }
            else { return }
            guard let id = ID(name.dropFirst(prefix.count)) else { return }
            unavailable.insert(id)
        }
        guard unavailable != lastReportedUnavailableMeadowHorseIDs else { return }
        lastReportedUnavailableMeadowHorseIDs = unavailable
        DispatchQueue.main.async { [weak self] in
            guard let self, self.lastReportedUnavailableMeadowHorseIDs == unavailable else { return }
            self.onMeadowHorseAvailability?(unavailable)
        }
    }

    private func resetMountedHorseRide() {
        guard mountedHorseRideActive, let id = mountedHorseRideID,
              let horse = mountedHorseNode, let home = meadowHorseHomes[id] else { return }
        horse.removeAllActions()
        if let root = scene?.rootNode, horse.parent !== root {
            horse.removeFromParentNode()
            root.addChildNode(horse)
        }
        horse.position = home
        horse.eulerAngles = SCNVector3Zero
        horse.isHidden = false
        horse.name = "walkMeadowHorse:\(id)"
        mountedHorseNode = nil
        mountedHorseRideActive = false
        mountedHorseRideID = nil
    }

    func applyWalk(_ state: WalkModeState, snapshot: WorldSnapshot, fieldOfView: Double) {
        if state.multiplayerSessionActive {
            if !lastWalkMultiplayerActive && walkRailConnection == nil {
                lastWalkRailConnection = nil
            }
            hasSeenWalkRailContext = true
        }
        lastWalkMultiplayerActive = state.multiplayerSessionActive
        guard let camera = pointOfView, let lens = camera.camera, let root = scene?.rootNode else { return }
        walkState = state
        let inMeadow = state.buildingID.map { id in snapshot.meadows.contains { $0.id == id } } ?? false
        if let action = state.meadowHorseAction, !inMeadow {
            state.meadowHorseAction = nil
            if action.action == .ride, state.meadowRideFromInterior {
                state.meadowRideFromInterior = false
                let collision = makeWalkCollision(root: root, bridgeOpen: snapshot.castle.bridge == .open)
                guard let meadow = snapshot.meadows.first(where: { $0.horseIDs.contains(action.id) }),
                      case .success(let projection) = collision.placementProjection(snapshot: snapshot),
                      let start = WalkMeadowRideStartPosition.resolve(
                        meadow: meadow.position, candidates: projection.diagnostics.possibleStarts,
                        canOccupy: { collision.allows(x: $0, z: $1) }) else {
                    onWalkEntranceFailure?()
                    return
                }
                walkPosition = SCNVector3(CGFloat(start.x), 0.32, CGFloat(start.y))
            }
            triggerMeadowHorseAction(action, root: root, camera: camera)
        }
        let restoreRequested = lastWalkInputFocusVersion.map { $0 != state.inputFocusVersion } ?? false
        lastWalkInputFocusVersion = state.inputFocusVersion
        if state.isActive && !walking {
            busCameraActive = false
            busCameraYawOffset = 0
            savedMapTransform = camera.transform
            savedOrthographic = lens.usesOrthographicProjection
            savedFieldOfView = lens.fieldOfView
            savedNear = lens.zNear
            walking = true
            followID = nil
            isFollowingQueen = false
            let collision = makeWalkCollision(root: root, bridgeOpen: snapshot.castle.bridge == .open)
            walkCollision = collision
            let projection = collision.placementProjection(snapshot: snapshot)
            reportOutdoorPlacement?(projection)
            let outdoorStarts: [GridPoint]
            let meadowRideStart: GridPoint?
            switch projection {
            case .success(let value):
                outdoorStarts = value.diagnostics.possibleStarts
                if let horseID = state.mountedHorse?.horseID,
                   let meadow = snapshot.meadows.first(where: { $0.horseIDs.contains(horseID) }) {
                    meadowRideStart = WalkMeadowRideStartPosition.resolve(
                        meadow: meadow.position, candidates: outdoorStarts,
                        canOccupy: { collision.allows(x: $0, z: $1) })
                } else {
                    meadowRideStart = nil
                }
            case .failure(let error):
                NSLog("Walk start projection failed: %@", String(describing: error))
                outdoorStarts = []
                meadowRideStart = nil
            }
            // Spawn against the camera's current ground target, so entering
            // Walk mode follows the visible (possibly panned) map viewport.
            let target = initialWalkPosition.map { SCNVector3(CGFloat($0.x), 0, CGFloat($0.y)) } ??
                SCNVector3(camera.position.x - cameraOffset.x, 0, camera.position.z - cameraOffset.z)
            let nearest = outdoorStarts.filter {
                collision.allows(x: CGFloat($0.x), z: CGFloat($0.y))
            }.min {
                let a = hypot(CGFloat($0.x) - target.x, CGFloat($0.y) - target.z)
                let b = hypot(CGFloat($1.x) - target.x, CGFloat($1.y) - target.z)
                if a != b { return a < b }
                return $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y
            }
            if case .bus(let action) = snapshot.visitorAction {
                walkPosition = SCNVector3(action.originX, 0.32, action.originZ)
            } else if let meadowRideStart {
                walkPosition = SCNVector3(CGFloat(meadowRideStart.x), 0.32, CGFloat(meadowRideStart.y))
            } else if let point = nearest {
                walkPosition = SCNVector3(CGFloat(point.x), 0.32, CGFloat(point.y))
            } else {
                // No safe placement: remain on the map rather than spawning in an obstacle.
                NSLog("Walk start failed: no safe position reachable from the village square.")
                walking = false
                stopWalkPoseUpdates()
                DispatchQueue.main.async { state.isActive = false }
                return
            }
            guard moveVisitorOutOfFairSite(snapshot, collision: collision) else {
                NSLog("Walk start failed: no safe position outside the fair display.")
                walking = false
                stopWalkPoseUpdates()
                DispatchQueue.main.async { state.isActive = false }
                return
            }
            walkYaw = 0
            walkPitch = 0
            walkCommandVersion = state.commandVersion
            walkJumpVersion = state.jumpVersion
            lens.usesOrthographicProjection = false
            lens.zNear = 0.01
            if walkInputEnabled { window?.makeFirstResponder(self) }
            startWalkPoseUpdates()
            onWalkModeChange?(true)
        } else if !state.isActive && walking {
            stopFairRide()
            fairVisit = nil
            fairPendingAdmission = nil
            fairPendingFood = nil
            busCameraActive = false
            busCameraYawOffset = 0
            resetMountedHorseRide()
            finishWalkInteraction()
            finishWalkGathering()
            heldKeys.stop()
            pausedWalkGait.stop()
            cancelWalkJump()
            walkAvatar?.removeFromParentNode()
            walkAvatar = nil
            walkAvatarKey = ""
            parkSeat = nil
            walking = false
            camera.transform = savedMapTransform
            lens.usesOrthographicProjection = savedOrthographic
            lens.fieldOfView = savedFieldOfView
            lens.zNear = savedNear
            walkCollision = nil
            positionWeather()
            onWalkModeChange?(false)
        }
        guard walking else { return }
        if case .bus(let action) = snapshot.visitorAction {
            if action.phase == .arrived || action.phase == .destinationRemoved || action.phase == .originRemoved {
                if !busEndPending {
                    if action.phase == .arrived {
                        guard let road = action.arrivalRoad, let dx = action.arrivalOffsetX,
                              let dy = action.arrivalOffsetY,
                              let position = busExitPosition(road: road, dx: dx, dy: dy) else {
                            if !busExitReported {
                                busExitReported = true
                                DispatchQueue.main.async { [weak self] in self?.onWalkBusExitFailure?() }
                            }
                            return
                        }
                        walkPosition = position
                    }
                    busEndPending = true
                    DispatchQueue.main.async { [weak self] in
                        guard let self else { return }
                        if self.onWalkBusEnd?(action.phase) != true { self.busEndPending = false }
                    }
                }
            }
        } else {
            busEndPending = false
            busExitReported = false
        }
        if state.carriageExitVersion != appliedCarriageExitVersion {
            appliedCarriageExitVersion = state.carriageExitVersion
            if let position = state.carriageExitPosition {
                disembarkCarriage(at: position)
            }
        }
        if restoreRequested && walkInputEnabled,
           state.castleRoom == nil, state.marketID == nil, state.buildingID == nil {
            window?.makeFirstResponder(self)
        }
        // The separate walk interior scene consumes movement commands while
        // indoors; keep the outdoor visitor camera parked for a seamless return.
        if state.castleRoom != nil || state.marketID != nil || state.buildingID != nil {
            walkCommandVersion = state.commandVersion
            walkJumpVersion = state.jumpVersion
            cancelWalkJump()
            walkAvatar?.isHidden = true
            return
        }
        if walkJumpVersion != state.jumpVersion {
            walkJumpVersion = state.jumpVersion
            startWalkJump()
            if walkInputEnabled { window?.makeFirstResponder(self) }
        }
        lens.fieldOfView = CGFloat(min(85, max(35, fieldOfView)))
        if walkCommandVersion != state.commandVersion {
            walkCommandVersion = state.commandVersion
            stepWalk(state.command, elapsedSeconds: WalkMovement.commandDuration)
            if walkInputEnabled { window?.makeFirstResponder(self) }
        }
        applyWalkCamera()
        validateSavedWalkGathering(snapshot: snapshot)
    }

    private func disembarkCarriage(at position: SCNVector3) {
        walkPosition = position
        walkYaw = 0
        walkPitch = 0
        parkSeat = nil
        cancelWalkJump()
        applyWalkCamera()
    }

    private func busExitPosition(road: GridPoint, dx: Int, dy: Int) -> SCNVector3? {
        let x = CGFloat(road.x) + CGFloat(dx) * CGFloat(PedestrianRouteProjection.sidewalkOffset)
        let z = CGFloat(road.y) + CGFloat(dy) * CGFloat(PedestrianRouteProjection.sidewalkOffset)
        for radius: CGFloat in [0.35, 0.55, 0.8, 1.05, 1.3, 1.55] {
            for index in 0..<24 {
                let angle = CGFloat(index) * .pi / 12
                let candidateX = x + radius * cos(angle), candidateZ = z + radius * sin(angle)
                if walkCollision?.allows(x: candidateX, z: candidateZ) == true {
                    return SCNVector3(candidateX, WalkAvatar.eyeHeight, candidateZ)
                }
            }
        }
        return nil
    }

    func startWalkGathering(_ object: GatherableView, session: WalkGatheringSession,
                            reachAnchor: SCNVector3? = nil) {
        heldKeys.stop()
        pausedWalkGait.stop()
        cancelWalkJump()
        gatheringSession = session
        lastPersistedGatheringSecond = nil
        walkGathering.begin(object, remainingMilliseconds: session.initialRemainingMilliseconds,
                            reachAnchor: reachAnchor, now: ProcessInfo.processInfo.systemUptime)
        let gathering = walkGathering
        guard session.registerClock({
            gathering.remainingMilliseconds(now: ProcessInfo.processInfo.systemUptime)
        }) else {
            finishWalkGathering(persist: false)
            return
        }
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.updateWalkGathering() }
        }
        gatheringTimer = timer
        RunLoop.main.add(timer, forMode: .common)
        if let walkAvatar { WalkAvatar.animateGathering(on: walkAvatar) }
        updateWalkGathering()
        applyWalkCamera()
    }

    private func validateSavedWalkGathering(snapshot: WorldSnapshot) {
        guard walkGathering.object == nil, gatheringSession == nil,
              walkInputEnabled, !isHidden,
              case .gathering(let action) = snapshot.visitorAction else { return }
        guard snapshot.gatherables.contains(where: {
            $0.id == action.objectID && $0.kind == action.kind
        }) else {
            cancelStaleGathering?()
            onGatheringUnavailable?()
            return
        }
    }

    private func stepWalk(_ direction: WalkModeState.Direction, elapsedSeconds: TimeInterval) {
        guard walking, walkInputEnabled, fairRide == nil, parkSeat == nil, walkInteraction.target == nil,
              schoolBellRun == nil else { return }
        if busCameraActive {
            switch direction {
            case .left: busCameraYawOffset += .pi / 24
            case .right: busCameraYawOffset -= .pi / 24
            case .forward, .backward: break
            }
            applyWalkCamera()
            return
        }
        let startingPosition = walkPosition
        switch direction {
        case .left: walkYaw += .pi / 24
        case .right: walkYaw -= .pi / 24
        case .forward, .backward:
            let speedMultiplier: CGFloat = walkState?.mountedHorse == nil ? 1 : 2
            let before = walkPosition
            for point in WalkMovement.positions(fromX: walkPosition.x, fromZ: walkPosition.z,
                                                yaw: walkYaw, direction: direction,
                                                elapsedSeconds: elapsedSeconds,
                                                speedMultiplier: speedMultiplier) {
                let clear = walkJumpStart == nil
                    ? walkCollision?.allows(x: point.x, z: point.z,
                                            fromX: walkPosition.x, fromZ: walkPosition.z)
                    : walkCollision?.allowsJump(x: point.x, z: point.z,
                                                fromX: walkPosition.x, fromZ: walkPosition.z)
                guard clear == true else {
                    if walkJumpStart == nil, walkState?.mountedHorse == nil,
                       !automaticEntrancePending, let root = scene?.rootNode,
                       let id = WalkAutomaticEntrance.buildingID(root: root, from: walkPosition, to: point) {
                        automaticEntrancePending = true
                        heldKeys.stop()
                        DispatchQueue.main.async { [weak self] in
                            guard let self else { return }
                            self.automaticEntrancePending = false
                            guard self.scene?.rootNode === root, self.walking, self.walkInputEnabled,
                                  !self.walkIndoors, self.walkState?.mountedHorse == nil else { return }
                            self.onWalkBuilding?(id)
                        }
                    }
                    break
                }
                walkPosition.x = point.x
                walkPosition.z = point.z
            }
            if walkState?.mountedHorse != nil, walkPosition.x == before.x, walkPosition.z == before.z {
                for delta: CGFloat in [0.18, -0.18, 0.36, -0.36] {
                    let testYaw = walkYaw + delta
                    var moved = false
                    var testPos = walkPosition
                    for point in WalkMovement.positions(fromX: testPos.x, fromZ: testPos.z,
                                                        yaw: testYaw, direction: direction,
                                                        elapsedSeconds: elapsedSeconds,
                                                        speedMultiplier: speedMultiplier) {
                        let clear = walkJumpStart == nil
                            ? walkCollision?.allows(x: point.x, z: point.z,
                                                    fromX: testPos.x, fromZ: testPos.z)
                            : walkCollision?.allowsJump(x: point.x, z: point.z,
                                                        fromX: testPos.x, fromZ: testPos.z)
                        guard clear == true else { break }
                        testPos.x = point.x
                        testPos.z = point.z
                        moved = true
                    }
                    if moved {
                        walkYaw = testYaw
                        walkPosition = testPos
                        break
                    }
                }
            }
        }
        let moved = walkPosition.x != startingPosition.x || walkPosition.z != startingPosition.z
        if moved, onWalkBusStep?() == false {
            walkPosition = startingPosition
            heldKeys.stop()
            applyWalkCamera()
            return
        }
        applyWalkCamera()
        if moved,
           walkState?.effectivePerspective == .thirdPerson,
           !walkBlocksBody, !walkIndoors,
           let walkAvatar {
            if scene?.isPaused == true {
                pausedWalkGait.animate(on: walkAvatar)
            } else {
                pausedWalkGait.stop()
                WalkAvatar.animateMovement(on: walkAvatar)
            }
        } else if !moved, walkGathering.object == nil, let walkAvatar {
            pausedWalkGait.stop()
            if scene?.isPaused != true { WalkAvatar.stopMovement(on: walkAvatar) }
        }
        cancelWalkGatheringIfOutsideReach()
        positionWeather()
    }

    func setWalkInputEnabled(_ enabled: Bool) {
        let restoreFocus = enabled && !walkInputEnabled && walking
        walkInputEnabled = enabled
        if !enabled {
            heldKeys.stop()
            cancelWalkJump()
            finishWalkSchoolBell()
            if !busCameraActive || !busLookAllowed {
                mouseStart = nil
                lastMouse = nil
            }
        } else if restoreFocus {
            window?.makeFirstResponder(self)
        }
    }

    private func updateWalkInteraction() {
        guard let snapshot = interactionSnapshot, let root = scene?.rootNode, let camera = pointOfView else {
            finishWalkInteraction()
            return
        }
        let target = walkInteraction.target
        switch walkInteraction.update(snapshot: snapshot, root: root, camera: camera, appearance: walkAppearance,
                                      now: ProcessInfo.processInfo.systemUptime,
                                      allowsRunningClock: walkState?.multiplayerSessionActive == true,
                                      visitorPosition: walkPosition) {
        case .running: break
        case .finished:
            if walking, walkInputEnabled, !isHidden, case let .animal(id, kind) = target,
               kind != .cat, kind != .mouse,
               let position = snapshot.animals.first(where: { $0.id == id && $0.kind == kind })?.position {
                onWalkAnimalInteraction?(id, position)
            }
            finishWalkInteraction()
        case .cancelled: finishWalkInteraction()
        }
    }

    func finishWalkInteraction() {
        guard interactionTimer != nil || walkInteraction.target != nil else { return }
        interactionTimer?.invalidate()
        interactionTimer = nil
        walkInteraction.cancel()
        let release = releaseInteraction
        releaseInteraction = nil
        release?()
        if walking { applyWalkCamera() }
    }

    /// Validate against the live controller, not the last rendered snapshot.
    func validateWalkGathering() {
        guard let object = walkGathering.object, let session = gatheringSession else { return }
        guard walking, walkInputEnabled, !isHidden, let snapshot = session.snapshot(),
              !snapshot.isGameOver else {
            finishWalkGathering()
            return
        }
        guard case .gathering(let action) = snapshot.visitorAction,
              action.objectID == object.id, action.kind == object.kind else {
            finishWalkGathering(persist: false)
            return
        }
        guard snapshot.gatherables.contains(object) else {
            session.cancel()
            finishWalkGathering()
            onGatheringUnavailable?()
            return
        }
    }

    private func updateWalkGathering() {
        validateWalkGathering()
        guard let object = walkGathering.object, let session = gatheringSession,
              let camera = pointOfView else {
            finishWalkGathering()
            return
        }
        guard walkGathering.remainsInReach(visitor: walkPosition) else {
            cancelWalkGatheringIfOutsideReach()
            return
        }
        let now = ProcessInfo.processInfo.systemUptime
        let remaining = walkGathering.remainingMilliseconds(now: now)
        let remainingSecond = (remaining + 999) / 1_000
        if remaining > 0, lastPersistedGatheringSecond != remainingSecond {
            guard session.updateRemaining(remaining) else {
                finishWalkGathering(persist: false)
                return
            }
            lastPersistedGatheringSecond = remainingSecond
        }
        if walkGathering.animate(camera: camera, appearance: walkAppearance,
                                 now: now) {
            // Revalidate immediately before invoking the engine-facing callback.
            guard let snapshot = session.snapshot(), !snapshot.isGameOver else {
                finishWalkGathering()
                return
            }
            guard snapshot.gatherables.contains(object) else {
                session.cancel()
                finishWalkGathering()
                onGatheringUnavailable?()
                return
            }
            let result = session.complete(object)
            finishWalkGathering(persist: false)
            if case .unavailable = result { onGatheringUnavailable?() }
        }
    }

    func finishWalkGathering(persist: Bool = true) {
        guard gatheringTimer != nil || walkGathering.object != nil || gatheringSession != nil else { return }
        let remaining = walkGathering.remainingMilliseconds(now: ProcessInfo.processInfo.systemUptime)
        gatheringTimer?.invalidate()
        gatheringTimer = nil
        let session = gatheringSession
        gatheringSession = nil
        session?.unregisterClock()
        if persist, let session, session.snapshot() != nil {
            _ = session.updateRemaining(remaining)
        }
        walkGathering.cancel()
        lastPersistedGatheringSecond = nil
        if let walkAvatar { WalkAvatar.stopGathering(on: walkAvatar) }
        session?.release()
        if walking { applyWalkCamera() }
    }

    private func cancelWalkGatheringIfOutsideReach() {
        guard walkGathering.object != nil, let session = gatheringSession,
              !walkGathering.remainsInReach(visitor: walkPosition) else { return }
        onGatheringWalkedAway?()
        session.cancel()
        finishWalkGathering(persist: false)
    }

    func cancelWalkGathering() {
        gatheringSession?.cancel()
        finishWalkGathering()
    }

    private var walkBlocksBody: Bool {
        parkSeat != nil || walkInteraction.target != nil || walkGathering.object != nil ||
            schoolBellRun != nil
    }

    /// Presentation-only ground height on the castle hill path and lowered
    /// drawbridge; collision and jumping keep using the flat `walkPosition`.
    private var walkGroundLift: CGFloat {
        guard !walkIndoors, let castle = castleMapPosition else { return 0 }
        return DrawbridgeGeometry.walkLift(dx: walkPosition.x - CGFloat(castle.x),
                                           d: walkPosition.z - CGFloat(castle.y),
                                           open: castleBridge == .open)
    }

    private var walkIndoors: Bool {
        guard let state = walkState else { return false }
        return state.castleRoom != nil || state.marketID != nil || state.buildingID != nil
    }

    private func startWalkJump() {
        guard WalkFeatureAvailability.jump, walking, walkInputEnabled,
              walkJumpStart == nil, !walkIndoors else { return }
        if walkBlocksBody {
            showJumpNotice("Springen kan niet tijdens zitten of interactie. / Jumping is unavailable while seated or interacting.")
            return
        }
        guard walkCollision?.allowsJump(x: walkPosition.x, z: walkPosition.z) == true else {
            showJumpNotice("Springen geblokkeerd: onvoldoende ruimte boven de bezoeker. / Jump blocked: not enough clearance above the visitor.")
            return
        }
        walkJumpStart = ProcessInfo.processInfo.systemUptime
        walkJumpStartPosition = walkPosition
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tickWalkJump() }
        }
        walkJumpTimer = timer
        RunLoop.main.add(timer, forMode: .common)
        applyWalkCamera()
    }

    private func showJumpNotice(_ message: String) {
        // A button command can reach here during updateNSView; publish afterward.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.walking, self.walkInputEnabled, !self.walkIndoors else { return }
            self.walkState?.showNotice(message)
        }
    }

    private func tickWalkJump() {
        guard let start = walkJumpStart else { cancelWalkJump(); return }
        let elapsed = ProcessInfo.processInfo.systemUptime - start
        guard walking, walkInputEnabled, !walkBlocksBody, !walkIndoors, elapsed < WalkJump.duration else {
            cancelWalkJump()
            if walking { applyWalkCamera() }
            return
        }
        if walkState?.mountedHorse != nil, let snapshot = interactionSnapshot {
            let nearVillager = snapshot.workers.contains(where: { worker in
                guard let pos = worker.position else { return false }
                let dx = walkPosition.x - CGFloat(pos.x)
                let dz = walkPosition.z - CGFloat(pos.y)
                return hypot(dx, dz) < 0.28
            }) || (snapshot.castle.queenPosition.map { q in
                hypot(walkPosition.x - CGFloat(q.x), walkPosition.z - CGFloat(q.y)) < 0.28
            } ?? false)
            if nearVillager {
                if let startPos = walkJumpStartPosition {
                    walkPosition = startPos
                    applyMountedWinterSlide(from: startPos)
                }
                cancelWalkJump()
                if walking { applyWalkCamera() }
                return
            }
        }
        applyWalkCamera()
    }

    private func applyMountedWinterSlide(from start: SCNVector3) {
        guard walkState?.mountedHorse != nil,
              let chance = interactionSnapshot?.season.slipChance,
              chance > 0, Double.random(in: 0...1) < chance else { return }
        for lateral: CGFloat in [0.18, -0.18, 0.36, -0.36] {
            let x = start.x + cos(walkYaw) * lateral
            let z = start.z - sin(walkYaw) * lateral
            guard walkCollision?.allows(x: x, z: z, fromX: start.x, fromZ: start.z) == true else { continue }
            walkPosition = SCNVector3(x, start.y, z)
            return
        }
    }

    private func cancelWalkJump() {
        walkJumpTimer?.invalidate()
        walkJumpTimer = nil
        walkJumpStart = nil
        walkJumpStartPosition = nil
    }

    func stopWalkPresentation() {
        fairPendingAdmission = nil
        fairPendingFood = nil
        stopFairRide()
        stopWalkPoseUpdates()
        resetMountedHorseRide()
        meadowHorseReturnTimer?.invalidate()
        meadowHorseReturnTimer = nil
        meadowHorseReturns.removeAll()
        meadowHorseFollower = nil
        for tied in tiedMeadowHorses.values { tied.rope.removeFromParentNode() }
        tiedMeadowHorses.removeAll()
        heldKeys.stop()
        pausedWalkGait.stop()
        cancelWalkJump()
        finishWalkSchoolBell()
        walkAvatar?.removeFromParentNode()
        walkAvatar = nil
    }

    private func startWalkPoseUpdates() {
        guard walkPoseTimer == nil else { return }
        let timer = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.reportWalkPose() }
        }
        walkPoseTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func stopWalkPoseUpdates() {
        walkPoseTimer?.invalidate()
        walkPoseTimer = nil
        onWalkPose?(nil)
    }

    private func reportWalkPose() {
        guard walking, window != nil, !isHiddenOrHasHiddenAncestor, !walkIndoors,
              walkState?.isRidingCarriage != true else {
            onWalkPose?(nil)
            return
        }
        if busCameraActive, case .bus(let action) = interactionSnapshot?.visitorAction,
           action.phase == .riding, let root = scene?.rootNode {
            let index = action.busIndex ?? 0
            let name = index == 1 ? "bus:1" : "bus"
            guard let bus = root.childNode(withName: name, recursively: false),
                  let model = bus.childNode(withName: "busModel", recursively: true) else {
                onWalkPose?(nil)
                return
            }
            let point = model.convertPosition(SCNVector3(-0.28, 0.32, -0.12), to: root)
            let forward = model.convertVector(SCNVector3(0, 0, -1), to: root)
            onWalkPose?((point, atan2(-forward.x, -forward.z), .bus(index: index)))
            return
        }
        if let seat = parkSeat, let root = scene?.rootNode,
           let bench = root.childNode(withName: seat.name, recursively: true) {
            let surface = bench.childNode(withName: "walkSeatSurface", recursively: false)
            let top = surface.map { $0.position.y + ($0.geometry?.boundingBox.max.y ?? 0) } ?? 0.15
            let point = bench.convertPosition(SCNVector3(0, top, 0), to: root)
            onWalkPose?((SCNVector3(point.x, point.y - 0.14, point.z), walkYaw, .seated))
            return
        }
        let jump = walkBlocksBody ? 0 : walkJumpOffset
        let position = SCNVector3(walkPosition.x,
                                  walkPosition.y - WalkAvatar.eyeHeight + jump + walkGroundLift,
                                  walkPosition.z)
        let posture = walkState?.mountedHorse.map { LANTravellerPresentation.Posture.mounted(horseID: $0.horseID) }
        onWalkPose?((position, walkYaw, posture))
    }

    private func startWalkSchoolBell(schoolID: ID, context: WalkSchoolBell.Context, root: SCNNode) {
        guard schoolBellRun == nil, schoolBellTimer == nil,
              let makeSession = beginWalkSchoolBell else { return }
        guard let session = makeSession(schoolID, context) else { return }
        guard let school = root.childNode(withName: "select:building:\(schoolID)", recursively: false),
              let bell = school.childNode(withName: "schoolExteriorBell", recursively: true),
              let run = WalkSchoolBellRun.start(schoolID: schoolID, context: context,
                                                root: root, bell: bell, session: session,
                                                now: ProcessInfo.processInfo.systemUptime) else {
            session.release()
            return
        }
        schoolBellRun = run
        schoolBellPlaybackID = audio?.play(.schoolBell)
        heldKeys.stop()
        cancelWalkJump()
        applyWalkCamera()
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let run = self.schoolBellRun else { return }
                if run.update(now: ProcessInfo.processInfo.systemUptime) {
                    self.finishWalkSchoolBell(cancel: false)
                }
            }
        }
        schoolBellTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func finishWalkSchoolBell(cancel: Bool = true) {
        schoolBellTimer?.invalidate()
        schoolBellTimer = nil
        // A finished update can also mean the session was invalidated.
        audio?.stop(schoolBellPlaybackID)
        schoolBellPlaybackID = nil
        let run = schoolBellRun
        schoolBellRun = nil
        if cancel { run?.cancel() }
        if walking { applyWalkCamera() }
    }

    private var walkJumpOffset: CGFloat {
        guard let start = walkJumpStart else { return 0 }
        let heightMultiplier: CGFloat = walkState?.mountedHorse == nil ? 1 : 0.8
        return WalkJump.offset(elapsed: ProcessInfo.processInfo.systemUptime - start, heightMultiplier: heightMultiplier)
    }

    private func updateWalkAvatar(feetY: CGFloat, visible: Bool) {
        guard let root = scene?.rootNode, let state = walkState else { walkAvatar?.isHidden = true; return }
        let look = state.avatarLook
        let key = "\(walkAppearance.skin.hashValue)\(walkAppearance.clothes.hashValue)\(look.hair.hashValue)\(look.longHair)"
        if walkAvatar == nil || walkAvatarKey != key {
            walkAvatar?.removeFromParentNode()
            walkAvatar = WalkAvatar.build(appearance: walkAppearance, look: look)
            walkAvatarKey = key
        }
        guard let avatar = walkAvatar else { return }
        // A scene rebuild removes every child, so the figure is re-attached here.
        if avatar.parent !== root { root.addChildNode(avatar) }
        avatar.position = SCNVector3(walkPosition.x, feetY, walkPosition.z)
        avatar.eulerAngles = SCNVector3(0, walkYaw, 0)
        avatar.isHidden = !visible
        if let mountedHorseNode, walkState?.mountedHorse != nil {
            mountedHorseNode.isHidden = false
            if mountedHorseNode.parent !== root { root.addChildNode(mountedHorseNode) }
            let moving = heldKeys.isTranslationHeld || walkJumpStart != nil
            let phase = ProcessInfo.processInfo.systemUptime * 7
            let bob = moving ? CGFloat(abs(sin(phase))) * 0.045 : 0
            mountedHorseNode.position = SCNVector3(walkPosition.x, bob, walkPosition.z)
            mountedHorseNode.eulerAngles = SCNVector3(0, walkYaw + .pi, 0)
            for (index, leg) in mountedHorseNode.childNodes.enumerated()
                where leg.name == "horseLeg" {
                leg.eulerAngles.x = moving
                    ? CGFloat(sin(phase + (index.isMultiple(of: 2) ? 0 : .pi))) * 0.28 : 0
            }
            avatar.position = SCNVector3(walkPosition.x, feetY + 0.22 + bob, walkPosition.z)
            avatar.isHidden = !visible
        }
    }

    private func applyWalkCamera() {
        guard let camera = pointOfView else { return }
        if let ride = fairRide {
            guard let root = scene?.rootNode else { return }
            SCNTransaction.begin()
            SCNTransaction.disableActions = true
            let valid = ride.present(root: root, camera: camera)
            SCNTransaction.commit()
            walkAvatar?.isHidden = true
            if !valid {
                stopFairRide()
                DispatchQueue.main.async { [weak self] in self?.walkState?.isActive = false }
            }
            return
        }
        if bridgeEscapeAvailable, let root = scene?.rootNode, let castleMapPosition,
           !WalkBridgePassage.isOnDeck(visitor: walkPosition, castle: castleMapPosition) {
            bridgeEscapeAvailable = false
            walkCollision = makeWalkCollision(root: root, bridgeOpen: castleBridge == .open)
        }
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        defer { SCNTransaction.commit() }
        let busName: String = {
            if case .bus(let action) = interactionSnapshot?.visitorAction,
               action.phase == .riding, action.busIndex == 1 { return "bus:1" }
            return "bus"
        }()
        if let bus = scene?.rootNode.childNode(withName: busName, recursively: false),
           let model = bus.childNode(withName: "busModel", recursively: true) {
            let riding: Bool
            if case .bus(let action) = interactionSnapshot?.visitorAction { riding = action.phase == .riding }
            else { riding = false }
            model.isHidden = false
            if riding && walking {
                let direction = bus.childNode(withName: "busDirection", recursively: false)
                if !busCameraActive { busCameraYawOffset = 0 }
                busCameraActive = true
                busCameraWorldYaw = (direction?.eulerAngles.y ?? 0) + .pi + busCameraYawOffset
                camera.position = model.convertPosition(SCNVector3(-0.28, 0.48, -0.12),
                                                        to: scene?.rootNode)
                camera.eulerAngles = SCNVector3(walkPitch, busCameraWorldYaw, 0)
                model.childNode(withName: "busVisitor", recursively: false)?.isHidden = true
                walkAvatar?.isHidden = true
                return
            }
            model.childNode(withName: "busVisitor", recursively: false)?.isHidden = false
        }
        if busCameraActive {
            walkYaw = busCameraWorldYaw
            busCameraActive = false
            busCameraYawOffset = 0
        }
        if let run = schoolBellRun, let root = scene?.rootNode,
           let school = root.childNode(withName: "select:building:\(run.schoolID)", recursively: false) {
            let target = school.convertPosition(SCNVector3(0.3, 0.57, 1.2), to: root)
            let eye = SCNVector3(walkPosition.x, walkPosition.y + walkGroundLift, walkPosition.z)
            camera.position = WalkSchoolBellCamera.position(target: target, schoolYaw: school.eulerAngles.y,
                                                             visitorEye: eye, collision: walkCollision)
            camera.look(at: target)
            walkAvatar?.isHidden = true
            return
        }
        if let seat = parkSeat,
           let bench = scene?.rootNode.childNode(withName: seat.name, recursively: true),
           let root = scene?.rootNode {
            let surface = bench.childNode(withName: "walkSeatSurface", recursively: false)
            let top = surface.map { $0.position.y + ($0.geometry?.boundingBox.max.y ?? 0) } ?? 0.15
            let point = bench.convertPosition(SCNVector3(0, top, 0), to: root)
            camera.position = SCNVector3(point.x, point.y + 0.22, point.z)
            camera.eulerAngles = SCNVector3(walkPitch, walkYaw, 0)
            walkAvatar?.isHidden = true
            return
        }

        let jump = walkBlocksBody || walkIndoors ? 0 : walkJumpOffset
        let eye = SCNVector3(walkPosition.x, walkPosition.y + jump + walkGroundLift, walkPosition.z)
        // Hands, tools and conversation animations are first-person, as are bench seats,
        // so those states force the first-person camera and hide the figure.
        if walkState?.effectivePerspective == .thirdPerson, !walkBlocksBody, !walkIndoors {
            let placed = WalkChaseCamera.place(eye: eye, yaw: walkYaw, pitch: walkPitch, collision: walkCollision)
            let tooClose = placed.distance < WalkChaseCamera.minimumVisibleDistance
            camera.position = tooClose ? eye : placed.position
            updateWalkAvatar(feetY: eye.y - WalkAvatar.eyeHeight, visible: !tooClose)
        } else {
            camera.position = eye
            walkAvatar?.isHidden = true
            pausedWalkGait.stop()
            if scene?.isPaused != true, walkGathering.object == nil, let walkAvatar {
                WalkAvatar.stopMovement(on: walkAvatar)
            }
        }
        camera.eulerAngles = SCNVector3(walkPitch, walkYaw, 0)
    }

    private func outdoorSeatOccupied(named name: String, in root: SCNNode) -> Bool {
        guard let bench = root.childNode(withName: name, recursively: true) else { return true }
        let point = bench.convertPosition(SCNVector3Zero, to: root)
        return root.childNodes.contains { node in
            guard node.name?.hasPrefix("workerID:") == true || node.name == "queen" else { return false }
            return hypot(node.position.x - point.x, node.position.z - point.z) < 0.15
        }
    }
}


struct WorkerRouteInterpolator {
    struct Position: Equatable {
        let x: Double
        let y: Double
    }

    struct Sample {
        let position: Position
        let direction: Position?
    }

    static func position(
        route: [GridPoint],
        progress: Double,
        stepMinutes: [Double],
        elapsedRealSeconds: Double,
        speed: Double,
        isPaused: Bool,
        isDelayed: Bool
    ) -> Position? {
        sample(route: route, progress: progress, stepMinutes: stepMinutes,
               elapsedRealSeconds: elapsedRealSeconds, speed: speed, isPaused: isPaused,
               isDelayed: isDelayed)?.position
    }

    static func sample(
        route: [GridPoint],
        progress: Double,
        stepMinutes: [Double],
        elapsedRealSeconds: Double,
        speed: Double,
        isPaused: Bool,
        isDelayed: Bool,
        maximumElapsedMinutes: Double? = nil
    ) -> Sample? {
        sample(positions: route.map { Position(x: Double($0.x), y: Double($0.y)) },
               progress: progress, stepMinutes: stepMinutes,
               elapsedRealSeconds: elapsedRealSeconds, speed: speed, isPaused: isPaused,
               isDelayed: isDelayed, maximumElapsedMinutes: maximumElapsedMinutes)
    }

    static func sample(
        positions: [Position],
        progress: Double,
        stepMinutes: [Double],
        elapsedRealSeconds: Double,
        speed: Double,
        isPaused: Bool,
        isDelayed: Bool,
        maximumElapsedMinutes: Double? = nil
    ) -> Sample? {
        guard let first = positions.first else { return nil }
        guard positions.count > 1 else {
            return Sample(position: first, direction: nil)
        }

        var segmentProgress = progress.isFinite ? min(1, max(0, progress)) : 0
        var current = 0
        var remaining = 0.0
        if !isPaused, !isDelayed, elapsedRealSeconds.isFinite, elapsedRealSeconds > 0,
           speed.isFinite, speed > 0 {
            remaining = elapsedRealSeconds * speed * Double(Balance.minutesPerDay) / Balance.realSecondsPerDay
        }
        if let maximumElapsedMinutes {
            remaining = min(remaining, max(0, maximumElapsedMinutes))
        }

        while current < positions.count - 1 {
            let start = positions[current]
            let end = positions[current + 1]
            guard current < stepMinutes.count,
                  stepMinutes[current].isFinite, stepMinutes[current] > 0 else {
                return sample(start, end, fraction: segmentProgress)
            }
            let needed = (1 - segmentProgress) * stepMinutes[current]
            if remaining >= needed {
                remaining -= needed
                current += 1
                segmentProgress = 0
                if current == positions.count - 1 {
                    return sample(start, end, fraction: 1)
                }
            } else {
                segmentProgress += remaining / stepMinutes[current]
                return sample(start, end, fraction: segmentProgress)
            }
        }
        return Sample(position: positions[positions.count - 1], direction: nil)
    }

    private static func sample(_ start: Position, _ end: Position, fraction: Double) -> Sample {
        let dx = end.x - start.x
        let dy = end.y - start.y
        return Sample(position: Position(x: start.x + fraction * dx,
                                         y: start.y + fraction * dy),
                      direction: dx == 0 && dy == 0 ? nil : Position(x: dx, y: dy))
    }
}
