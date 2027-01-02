import AppKit
import SceneKit
import SwiftUI
import GameCore

enum WalkPerspective: String, CaseIterable {
    case firstPerson, thirdPerson
    var toggled: WalkPerspective { self == .firstPerson ? .thirdPerson : .firstPerson }
}

enum WalkFeatureAvailability {
    static let thirdPerson = true
    static let jump = true
}

enum WalkInputFocus {
    static func afterAttachment<View: NSView>(_ view: View, enabled: @escaping (View) -> Bool) {
        guard let window = view.window else { return }
        DispatchQueue.main.async { [weak view, weak window] in
            guard let view, let window, view.window === window,
                  view.acceptsFirstResponder, !view.isHiddenOrHasHiddenAncestor,
                  enabled(view) else { return }
            if !window.makeFirstResponder(view) {
                NSLog("Walk input: could not focus the attached scene view")
            }
        }
    }
}

extension Notification.Name {
    /// Posted with the `UserDefaults` instance as object when the walk perspective changes.
    static let walkPerspectiveChanged = Notification.Name("walkPerspectiveChanged")
}

enum WalkPerspectiveStore {
    static let key = "walkPerspective"
    static func load(_ defaults: UserDefaults) -> WalkPerspective {
        WalkPerspective(rawValue: defaults.string(forKey: key) ?? "") ?? .firstPerson
    }
}

/// Transient visitor controls. This is not a resident or a saved simulation entity.
@MainActor
struct MeadowHorseMenu: Identifiable, Equatable {
    let id: ID
    let name: String
    var canSendHome = false
}

enum MeadowHorseAction: String, Equatable {
    case pet
    case brush
    case ride
    case dismount
    case sendHome
    case whistle
}

struct MountedHorseState {
    let horseID: ID
    let name: String
    let homePosition: SCNVector3
}

final class WalkModeState: ObservableObject {
    enum Direction: Equatable {
        case forward, backward, left, right

        static func key(_ code: UInt16) -> Self? {
            switch code {
            case 123, 0: .left
            case 124, 2: .right
            case 125, 1: .backward
            case 126, 13: .forward
            default: nil
            }
        }
    }

    /// Two-row layout for the on-screen pad: turns flank forward, with backward
    /// aligned beneath it. The buttons dispatch the same directions as keys.
    static let movementPadRows: [[Direction?]] = [
        [.left, .forward, .right],
        [nil, .backward, nil]
    ]
    @Published var isActive = false {
        didSet {
            if !isActive {
                hasFairAdmission = false
                castleRoom = nil
                castlePlace = nil
                marketID = nil
                buildingID = nil
                isRidingCarriage = false
                carriageCourtyardApproach = nil
                carriageCourtyardReturn = nil
                workbenchSelected = false
                meadowHorseMenu = nil
                meadowHorseAction = nil
                mountedHorse = nil
                notice = nil
            }
        }
    }
    @Published var multiplayerSessionActive = false
    private(set) var hasFairAdmission = false
    private var fairRideReservation: UUID?

    var hasActiveFairRide: Bool { fairRideReservation != nil }

    func recordFairAdmission() {
        hasFairAdmission = true
    }

    func reserveFairRide(_ id: UUID) -> Bool {
        guard isActive, fairRideReservation == nil else { return false }
        fairRideReservation = id
        return true
    }

    func releaseFairRide(_ id: UUID) {
        if fairRideReservation == id { fairRideReservation = nil }
    }

    @Published var workbenchSelected = false
    @Published var commandVersion = 0
    @Published var jumpVersion = 0
    @Published private(set) var inputFocusVersion = 0
    @Published private(set) var perspective: WalkPerspective
    @Published private(set) var isRidingCarriage = false
    @Published private(set) var carriageExitVersion = 0
    private(set) var carriageExitPosition: SCNVector3?
    private var carriageCourtyardApproach: SCNVector3?
    private var carriageCourtyardReturn: SCNVector3?
    private let defaults: UserDefaults
    private var perspectiveObserver: NSObjectProtocol?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        perspective = WalkPerspectiveStore.load(defaults)
        perspectiveObserver = NotificationCenter.default.addObserver(
            forName: .walkPerspectiveChanged, object: defaults, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let stored = WalkPerspectiveStore.load(self.defaults)
                if stored != self.perspective { self.perspective = stored }
            }
        }
    }

    deinit {
        if let perspectiveObserver { NotificationCenter.default.removeObserver(perspectiveObserver) }
    }

    func setPerspective(_ value: WalkPerspective) {
        guard value != perspective else { return }
        perspective = value
        defaults.set(value.rawValue, forKey: WalkPerspectiveStore.key)
        NotificationCenter.default.post(name: .walkPerspectiveChanged, object: defaults)
    }

    var effectivePerspective: WalkPerspective {
        WalkFeatureAvailability.thirdPerson ? perspective : .firstPerson
    }

    func togglePerspective() {
        guard WalkFeatureAvailability.thirdPerson else { return }
        setPerspective(perspective.toggled)
    }

    /// Hair and sex only affect the visible figure; they are read from the same preferences store.
    var avatarLook: WalkAvatar.Look {
        let hair = Preferences.VisitorHair(rawValue: defaults.string(forKey: "visitorHair") ?? "") ?? .brown
        let sex = Preferences.VisitorSex(rawValue: defaults.string(forKey: "visitorSex") ?? "") ?? .female
        return WalkAvatar.Look(hair: Palette.color(hair.hex), longHair: sex.portraitHasLongHair)
    }

    func jump() {
        guard WalkFeatureAvailability.jump, isActive,
              !isRidingCarriage, meadowHorseMenu == nil,
              castlePlace == nil, marketID == nil, buildingID == nil else { return }
        jumpVersion += 1
    }
    @Published private(set) var castleRoom: CastleRoom?
    @Published private(set) var castlePlace: CastlePlace?
    @Published private(set) var marketID: ID?
    @Published private(set) var buildingID: ID?
    @Published var notice: String?
    @Published var meadowHorseMenu: MeadowHorseMenu? = nil
    @Published var meadowHorseAction: (id: ID, action: MeadowHorseAction)? = nil
    @Published var mountedHorse: MountedHorseState? = nil
    var meadowRideFromInterior = false
    var command: Direction = .forward

    func move(_ direction: Direction) {
        guard isActive, !isRidingCarriage, meadowHorseMenu == nil else { return }
        notice = nil
        command = direction
        commandVersion += 1
    }

    func enterCarriage(from position: SCNVector3) {
        guard isActive, castlePlace == .courtyard else { return }
        notice = nil
        carriageCourtyardApproach = position
        isRidingCarriage = true
    }

    func leaveCarriage(at position: SCNVector3?) {
        guard isActive, isRidingCarriage else { return }
        isRidingCarriage = false
        guard let position else {
            carriageCourtyardReturn = carriageCourtyardApproach
            carriageCourtyardApproach = nil
            return
        }
        carriageCourtyardApproach = nil
        carriageExitPosition = position
        carriageExitVersion += 1
        leaveCastle()
    }

    func takeCarriageCourtyardReturn() -> SCNVector3? {
        defer { carriageCourtyardReturn = nil }
        return carriageCourtyardReturn
    }

    /// Ask the active SceneKit view to reclaim keyboard input after an
    /// on-screen control has taken focus.
    func requestInputFocus() {
        guard isActive else { return }
        inputFocusVersion += 1
    }

    func callFavoriteHorse(_ id: ID?) {
        guard let id, isActive, mountedHorse == nil,
              castleRoom == nil, marketID == nil, buildingID == nil else { return }
        meadowHorseAction = (id: id, action: .whistle)
    }

    func enterCastle() {
        guard isActive else { return }
        notice = nil
        castleRoom = .throneRoom
        castlePlace = .courtyard
    }

    func navigateCastle(to place: CastlePlace) {
        guard isActive, let current = castlePlace,
              CastleRooms.links(current).contains(where: { $0.target == place }) else { return }
        notice = nil
        castlePlace = place
        if case .room(let room) = place {
            castleRoom = room
        }
    }

    func leaveCastle() {
        castleRoom = nil
        castlePlace = nil
    }

    func clearVillageTransport() {
        isRidingCarriage = false
        carriageCourtyardApproach = nil
        carriageCourtyardReturn = nil
        carriageExitPosition = nil
        meadowHorseMenu = nil
        meadowHorseAction = nil
        mountedHorse = nil
        meadowRideFromInterior = false
    }

    func enterMarket(_ id: ID) {
        guard isActive else { return }
        notice = nil
        marketID = id
    }

    func leaveMarket() {
        marketID = nil
    }

    func enterBuilding(_ id: ID) {
        guard isActive else { return }
        notice = nil
        workbenchSelected = false
        buildingID = id
    }

    func leaveBuilding() {
        workbenchSelected = false
        buildingID = nil
    }

    func showNotice(_ text: String) {
        notice = text
    }

}

@MainActor
final class WalkHeldKeys {
    // Sample translation more often than button presses, while preserving the
    // existing 60 ms repeat cadence for fixed-angle turns in every scene.
    private(set) var repeatInterval: TimeInterval = 1.0 / 60.0
    private var keys: Set<UInt16> = []
    private var timer: Timer?
    private var lastTickTime: TimeInterval?
    private var turnElapsed: TimeInterval = 0
    var isTranslationHeld: Bool {
        keys.contains {
            guard let direction = WalkModeState.Direction.key($0) else { return false }
            return direction == .forward || direction == .backward
        }
    }

    func down(_ code: UInt16, step: @escaping (WalkModeState.Direction, TimeInterval) -> Void) {
        guard let direction = WalkModeState.Direction.key(code), keys.insert(code).inserted else { return }
        step(direction, WalkMovement.commandDuration)
        guard timer == nil else { return }
        lastTickTime = ProcessInfo.processInfo.systemUptime
        let timer = Timer(timeInterval: repeatInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                guard NSApp.isActive else { self.stop(); return }
                let now = ProcessInfo.processInfo.systemUptime
                let elapsed = max(0, now - (self.lastTickTime ?? now))
                self.lastTickTime = now
                self.turnElapsed += elapsed
                let repeatTurn = self.turnElapsed >= WalkMovement.commandDuration
                if repeatTurn {
                    // Do not queue extra turns after a blocked main thread.
                    self.turnElapsed.formTruncatingRemainder(dividingBy: WalkMovement.commandDuration)
                }
                for code in self.keys.sorted() {
                    guard let direction = WalkModeState.Direction.key(code) else { continue }
                    if direction == .forward || direction == .backward || repeatTurn {
                        step(direction, elapsed)
                    }
                }
            }
        }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func up(_ code: UInt16) {
        keys.remove(code)
        if keys.isEmpty { stop() }
    }

    func stop() {
        keys.removeAll()
        timer?.invalidate()
        timer = nil
        lastTickTime = nil
        turnElapsed = 0
    }
}

/// Visitor translation uses the independently controlled visual pace, converted
/// using the existing game clock scale. A button or
/// initial key press uses a fixed quantum; held translation uses actual elapsed time.
enum WalkMovement {
    static let commandDuration: TimeInterval = 0.06
    static let indoorSpeedMultiplier: CGFloat = 1.25
    static let outdoorSpeedMultiplier: CGFloat = 0.5
    private static let collisionSampleDistance: CGFloat = 0.08

    static func positions(fromX: CGFloat, fromZ: CGFloat, yaw: CGFloat,
                          direction: WalkModeState.Direction,
                          elapsedSeconds: TimeInterval, indoors: Bool = false,
                          speedMultiplier: CGFloat = 1) -> [SCNVector3] {
        guard direction == .forward || direction == .backward,
              elapsedSeconds.isFinite, elapsedSeconds > 0 else { return [] }

        let realSecondsPerGameMinute = Balance.realSecondsPerDay / Double(Balance.minutesPerDay)
        let distance = CGFloat(elapsedSeconds / realSecondsPerGameMinute / Balance.walkingMinutesPerHouseWidth)
            * (indoors ? indoorSpeedMultiplier : outdoorSpeedMultiplier) * speedMultiplier
        guard distance.isFinite, distance > 0 else { return [] }
        let signedDistance = direction == .forward ? distance : -distance
        let sampleCount = max(1, Int(ceil(distance / collisionSampleDistance)))
        return (1...sampleCount).map { sample in
            let fraction = signedDistance * CGFloat(sample) / CGFloat(sampleCount)
            return SCNVector3(fromX - sin(yaw) * fraction,
                              0,
                              fromZ - cos(yaw) * fraction)
        }
    }
}

/// Conservative collision bounds from the actual rendered meshes.
/// The moat is traversable only along the drawbridge passage (hill path plus
/// deck). Crossing onto the deck requires the bridge to be fully open.
struct WalkCollision {
    /// Diagnostics are not an attestation that the scene is safe for placement.
    struct PlacementDiagnostics {
        let possibleStarts: [GridPoint]
        let bounds: OutdoorWalkRectangle
        let candidateCellCount: Int
        let blockers: [String]
    }

    struct Rect {
        var minX: CGFloat
        var maxX: CGFloat
        var minZ: CGFloat
        var maxZ: CGFloat

        func contains(x: CGFloat, z: CGFloat, margin: CGFloat) -> Bool {
            x >= minX - margin && x <= maxX + margin &&
            z >= minZ - margin && z <= maxZ + margin
        }
    }

    private var obstacles: [Rect] = []
    private var busStopObstacles: [Rect] = []
    private var overhead: [Rect] = []
    private struct WaterBounds {
        let rect: Rect
        let isMoat: Bool
    }
    private var water: [WaterBounds] = []
    private var bridgePassage: Rect?
    /// World z of the hinge; the deck zone is `z >= bridgeHingeZ`.
    private var bridgeHingeZ: CGFloat?
    private var castleObstacles: [Rect] = []
    private var castleDoorPassage: Rect?
    private let bridgeOpen: Bool
    private let bridgeEscapeAllowed: Bool
    private let radius: CGFloat
    private var movingBuses: [SCNNode] = []
    private var movementMap: OutdoorWalkMap?
    private var bridgeEscapeMap: OutdoorWalkMap?
    private var busStopEscapeMap: OutdoorWalkMap?
    private var bridgeAndBusStopEscapeMap: OutdoorWalkMap?
    private var placementOnlyObstacles: [Rect] = []
    private var sceneBlockers: Set<String> = []
    private var invalidGeometry = false
    // Operational limit, not a game placement radius or quest rule.
    private static let maximumProjectionCells = 100_000

    init(root: SCNNode, bridgeOpen: Bool = false, visitorRadius: CGFloat = 0.09,
         ignoredMeadowHorseID: ID? = nil, bridgeEscapeAllowed: Bool = false,
         fairSiteOpen: Bool = false, openMeadowGateID: ID? = nil,
         closedMeadowGateID: ID? = nil) {
        self.bridgeOpen = bridgeOpen
        self.bridgeEscapeAllowed = bridgeEscapeAllowed
        self.radius = visitorRadius
        var collectedObstacles: [Rect] = []
        var collectedBusStops: [Rect] = []
        var collectedOverhead: [Rect] = []
        var collectedWater: [WaterBounds] = []
        var collectedBridgePassage: Rect?
        var collectedBridgeHingeZ: CGFloat?
        var collectedCastleObstacles: [Rect] = []
        var collectedCastleDoorPassage: Rect?
        var collectedPlacementOnly: [Rect] = []
        var collectedMovingBuses: [SCNNode] = []
        var blockers: Set<String> = [
            "Outdoor movement and projection have not been compared against validated Walk behavior",
            "Terrain edges and pond ground opening are not represented in Walk movement",
            "Bridge closing escape is stateful and is not represented by a single placement map",
            "Search-item visibility and occlusion against rendered outdoor geometry are not represented"
        ]
        var badGeometry = false
        var foundGround = false
        var foundPondGroup = false
        var foundMoat = false
        var foundDrawbridge = false

        func horizontalBounds(_ node: SCNNode) -> Rect? {
            guard node.geometry != nil, let bounds = node.geometry?.boundingBox else { return nil }
            let corners = [bounds.min.x, bounds.max.x].flatMap { x in
                [bounds.min.y, bounds.max.y].flatMap { y in
                    [bounds.min.z, bounds.max.z].map { z in
                        node.convertPosition(SCNVector3(x, y, z), to: root)
                    }
                }
            }
            guard let minX = corners.map(\.x).min(), let maxX = corners.map(\.x).max(),
                  let minZ = corners.map(\.z).min(), let maxZ = corners.map(\.z).max() else { return nil }
            return Rect(minX: minX, maxX: maxX, minZ: minZ, maxZ: maxZ)
        }

        func addBounds(_ node: SCNNode, water isWater: Bool = false,
                       isMoat: Bool = false, castleModel: Bool = false) {
            guard let geometry = node.geometry else { return }
            let bounds = geometry.boundingBox
            guard let rect = horizontalBounds(node),
                  [rect.minX, rect.maxX, rect.minZ, rect.maxZ].allSatisfy(\.isFinite) else {
                badGeometry = true
                return
            }
            let corners = [bounds.min.x, bounds.max.x].flatMap { x in
                [bounds.min.y, bounds.max.y].flatMap { y in
                    [bounds.min.z, bounds.max.z].map { z in
                        node.convertPosition(SCNVector3(x, y, z), to: root)
                    }
                }
            }
            guard let minY = corners.map(\.y).min(), let maxY = corners.map(\.y).max(),
                  minY.isFinite, maxY.isFinite else { badGeometry = true; return }
            if WalkFoliage.isPassThrough(node) || SeasonalScenery.isDecoration(node) {
                // Preserve Walk pass-through behavior, but never silently treat
                // visible foliage/effects as clear for object placement.
                if maxY > 0.13 && minY < 0.45 { collectedPlacementOnly.append(rect) }
                return
            }
            if !isWater && maxY > WalkAvatar.height &&
                minY < WalkAvatar.height + WalkAvatar.jumpHeight {
                collectedOverhead.append(rect)
            }
            if isWater {
                collectedWater.append(WaterBounds(rect: rect, isMoat: isMoat))
            } else if maxY > 0.13 && minY < 0.45 {
                if castleModel { collectedCastleObstacles.append(rect) }
                else { collectedObstacles.append(rect) }
            }
        }

        func visit(_ node: SCNNode, castleModel: Bool = false) {
            if node.name == "meadowFenceGate" {
                var ancestor = node.parent
                while let current = ancestor {
                    if let openMeadowGateID, current.name == "walkMeadow:\(openMeadowGateID)" { return }
                    if let closedMeadowGateID, current.name == "walkMeadow:\(closedMeadowGateID)" {
                        break
                    }
                    ancestor = current.parent
                }
                if node.isHidden && ancestor == nil { return }
            }
            if node.name == "meadowGround" { return }
            if node.name == "meadowGrass" {
                if let rect = horizontalBounds(node),
                   [rect.minX, rect.maxX, rect.minZ, rect.maxZ].allSatisfy(\.isFinite) {
                    collectedPlacementOnly.append(rect)
                } else {
                    badGeometry = true
                }
                return
            }
            if let ignoredMeadowHorseID,
               ["walkMeadowHorse:\(ignoredMeadowHorseID)",
                "walkMeadowHorseWaiting:\(ignoredMeadowHorseID)",
                "walkMeadowHorseReturning:\(ignoredMeadowHorseID)"].contains(node.name ?? "") {
                return
            }
            if node.name?.hasPrefix("walkMeadowHorse:") == true ||
                node.name?.hasPrefix("walkMeadowHorseWaiting:") == true ||
                node.name?.hasPrefix("walkMeadowHorseReturning:") == true { return }
            // Text, movable figures and effects are not static barriers.
            if node.geometry is SCNText { return }
            if node.hasActions || !node.animationKeys.isEmpty {
                blockers.insert("Animated outdoor geometry is not represented over time: \(node.name ?? "<unnamed>")")
            }
            addBounds(node, castleModel: castleModel && node.name != "castleDoorPanel")
            for child in node.childNodes { visit(child, castleModel: castleModel) }
        }

        for node in root.childNodes {
            let name = node.name ?? ""
            if name == "pondGroup" {
                foundPondGroup = true
                if let pond = node.childNode(withName: "pond", recursively: false) {
                    addBounds(pond, water: true)
                } else {
                    blockers.insert("Pond water mesh missing")
                }
            } else if name == "castleMoatWater" {
                foundMoat = true
                addBounds(node, water: true, isMoat: true)
            } else if name == "drawbridge" {
                foundDrawbridge = true
                // The passage is fixed by DrawbridgeGeometry, independent of the
                // deck's current rotation. The bridge node is a direct child of
                // the map root at the hinge, `hingeOffset` in front of the castle.
                let castleX = node.position.x
                let castleZ = node.position.z - DrawbridgeGeometry.hingeOffset
                let halfWidth = DrawbridgeGeometry.crossingHalfWidth
                collectedBridgePassage = Rect(
                    minX: castleX - halfWidth,
                    maxX: castleX + halfWidth,
                    minZ: castleZ + DrawbridgeGeometry.passageStart,
                    maxZ: castleZ + DrawbridgeGeometry.passageEnd
                )
                collectedBridgeHingeZ = node.position.z
            } else if name == "select:__castle__" {
                let centerX = node.position.x
                let centerZ = node.position.z
                collectedCastleDoorPassage = Rect(minX: centerX - 0.09, maxX: centerX + 0.09,
                                                  minZ: centerZ + 0.08,
                                                  maxZ: centerZ + DrawbridgeGeometry.passageEnd)
                visit(node, castleModel: true)
            } else if name.hasPrefix("bridgeLever:") {
                // Controls are interactive but must not occupy the bridge passage.
                continue
            } else if name == "multiplayerRemoteLayout" || name == "multiplayerRailLink" ||
                        name.hasPrefix("multiplayerRemoteVisual:") {
                continue
            } else if name.hasPrefix("busStop:") {
                let first = collectedObstacles.count
                visit(node)
                collectedBusStops.append(contentsOf: collectedObstacles[first...])
                collectedObstacles.removeSubrange(first...)
            } else if name.hasPrefix("select:") || name.hasPrefix("trainStation:") ||
                        name.hasPrefix("gatherableID:") ||
                        name.hasPrefix("houseGarden:") || name == "schoolPlayground" ||
                        name == "streetLamp" || name == "villageGarden" ||
                        name.hasPrefix("walkPark:") || name.hasPrefix("walkMeadow:") ||
                        name.hasPrefix("walkMeadowHorse:") || name.hasPrefix("walkMeadowStable:") ||
                        name.hasPrefix("hitchPost:") ||
                        name.hasPrefix("telephoneBooth:") ||
                        name == "busStation" ||
                        name.hasPrefix("cosmeticSnow") ||
                        name == "cosmeticSleddingHill" || name == "cosmeticSled" {
                visit(node)
                if name == "cosmeticSled" {
                    blockers.insert("Animated sled movement is not represented over time")
                }
            } else if name == FairSiteScenery.nodeName {
                if fairSiteOpen,
                   node.childNode(withName: FairSiteScenery.gateName, recursively: false) != nil,
                   node.childNodes.filter({ $0.name == FairSiteScenery.obstacleName }).count >= 2 {
                    for child in node.childNodes
                        where child.name == "fairSiteFence" || child.name == FairSiteScenery.obstacleName {
                        addBounds(child)
                    }
                } else if let barrier = node.childNode(withName: FairSiteScenery.barrierName, recursively: false) {
                    addBounds(barrier)
                } else {
                    blockers.insert("Fair site safety barrier missing")
                }
            } else if name == "pondReeds" {
                // Reeds were omitted by the legacy collision collector.
                visit(node)
            } else if name == "bus" {
                collectedMovingBuses.append(node)
            } else if name == "bus:1" {
                collectedMovingBuses.append(node)
            } else if name.hasPrefix("workerID:") || name.hasPrefix("animalID:") ||
                        name == "queen" || name == "carriage" {
                blockers.insert("Moving residents, animals, queen and carriage are not represented over time")
            } else if name == "ground" || name == "moatGround" || name == "road" ||
                        name == "square" || name == "castleHill" || name == "castleHillPath" ||
                        name.hasPrefix("sidewalk") || name.hasPrefix("houseGardenPath:") ||
                        name == "mapCamera" || name == "weather" || name == "weatherTraces" ||
                        name == "pondFish" || name == "decorativeMoatCrocodile" ||
                        name == "cosmeticSkatingTrack" || name == "walkAvatar" ||
                        name.hasPrefix("scavengerSearchItem:") {
                // Surfaces, camera, effects and moving decorative figures are
                // not static ground barriers in the existing Walk behavior.
                if name == "ground" || name == "moatGround" { foundGround = true }
                continue
            } else {
                // New or unnamed root geometry is not silently certified.
                blockers.insert("Unclassified outdoor root: \(name.isEmpty ? "<unnamed>" : name)")
            }
        }
        if !foundGround {
            blockers.insert("Rendered outdoor ground surfaces are missing from the scene projection")
        }
        if !foundPondGroup {
            blockers.insert("Pond and its ground opening are missing from the scene projection")
        }
        if !foundMoat {
            blockers.insert("Castle moat water is missing from the scene projection")
        }
        if !foundDrawbridge {
            blockers.insert("Drawbridge geometry and its passage are missing from the scene projection")
        }
        self.obstacles = collectedObstacles
        self.busStopObstacles = collectedBusStops
        self.overhead = collectedOverhead
        self.water = collectedWater
        self.bridgePassage = collectedBridgePassage
        self.bridgeHingeZ = collectedBridgeHingeZ
        self.castleObstacles = collectedCastleObstacles
        self.castleDoorPassage = collectedCastleDoorPassage
        self.placementOnlyObstacles = collectedPlacementOnly
        self.movingBuses = collectedMovingBuses
        self.sceneBlockers = blockers
        self.invalidGeometry = badGeometry
        self.movementMap = makeMovementMap(bridgePassable: bridgeOpen)
        if !bridgeOpen { self.bridgeEscapeMap = makeMovementMap(bridgePassable: true) }
        if !busStopObstacles.isEmpty {
            self.busStopEscapeMap = makeMovementMap(bridgePassable: bridgeOpen, excludingBusStops: true)
            if !bridgeOpen {
                self.bridgeAndBusStopEscapeMap = makeMovementMap(bridgePassable: true, excludingBusStops: true)
            }
        }
    }

    func allows(x: CGFloat, z: CGFloat, fromX: CGFloat? = nil, fromZ: CGFloat? = nil) -> Bool {
        let startX = fromX ?? x, startZ = fromZ ?? z
        // Only a visitor present on the deck when it closed gets this escape map.
        // Spawn and placement checks never use this exceptional map.
        let escaping = bridgeEscapeAllowed && !bridgeOpen &&
            bridgePassage?.contains(x: startX, z: startZ, margin: 0) == true
        let map = escaping ? bridgeEscapeMap : movementMap
        if map?.allowsSegment(fromX: Double(startX), fromY: Double(startZ),
                              toX: Double(x), toY: Double(z)) != true {
            guard fromX != nil, fromZ != nil,
                  let escapeMap = escaping ? bridgeAndBusStopEscapeMap : busStopEscapeMap,
                  escapeMap.allowsSegment(fromX: Double(startX), fromY: Double(startZ),
                                          toX: Double(x), toY: Double(z)),
                  canEscapeBusStops(fromX: startX, fromZ: startZ, toX: x, toZ: z,
                                    bounds: escapeMap.bounds) else { return false }
        }
        return clearsMovingBuses(fromX: startX, fromZ: startZ, toX: x, toZ: z)
    }

    private func canEscapeBusStops(fromX: CGFloat, fromZ: CGFloat, toX: CGFloat, toZ: CGFloat,
                                   bounds: OutdoorWalkRectangle) -> Bool {
        var overlapping = false
        var otherStops: [OutdoorWalkRectangle] = []
        let dx = toX - fromX, dz = toZ - fromZ
        for rect in busStopObstacles {
            if rect.contains(x: fromX, z: fromZ, margin: radius) {
                overlapping = true
                let centerX = (rect.minX + rect.maxX) / 2
                let centerZ = (rect.minZ + rect.maxZ) / 2
                let offsetX = fromX - centerX, offsetZ = fromZ - centerZ
                guard (offsetX == 0 && offsetZ == 0 && (dx != 0 || dz != 0)) ||
                        dx * offsetX + dz * offsetZ > 0 else { return false }
            } else {
                guard let expanded = OutdoorWalkRectangle(
                    minX: Double(rect.minX - radius), maxX: Double(rect.maxX + radius),
                    minY: Double(rect.minZ - radius), maxY: Double(rect.maxZ + radius)
                ) else { return false }
                otherStops.append(expanded)
            }
        }
        guard overlapping, let map = OutdoorWalkMap(bounds: bounds, obstacles: otherStops,
                                                     visitorRadius: 0) else { return false }
        return map.allowsSegment(fromX: Double(fromX), fromY: Double(fromZ),
                                 toX: Double(toX), toY: Double(toZ))
    }

    private func clearsMovingBuses(fromX: CGFloat, fromZ: CGFloat,
                                   toX: CGFloat, toZ: CGFloat) -> Bool {
        let dx = toX - fromX, dz = toZ - fromZ
        let segmentLengthSquared = dx * dx + dz * dz
        let clearance = CGFloat(0.68) + radius
        let clearanceSquared = clearance * clearance

        for bus in movingBuses {
            let position = bus.presentation.worldPosition
            let centerX = CGFloat(position.x), centerZ = CGFloat(position.z)
            let startDX = fromX - centerX, startDZ = fromZ - centerZ
            let endDX = toX - centerX, endDZ = toZ - centerZ
            let startDistanceSquared = startDX * startDX + startDZ * startDZ
            let endDistanceSquared = endDX * endDX + endDZ * endDZ
            if startDistanceSquared < clearanceSquared {
                if endDistanceSquared <= startDistanceSquared { return false }
                continue
            }

            let projection = segmentLengthSquared == 0 ? 0 :
                min(1, max(0, ((centerX - fromX) * dx + (centerZ - fromZ) * dz) /
                           segmentLengthSquared))
            let nearestX = fromX + projection * dx - centerX
            let nearestZ = fromZ + projection * dz - centerZ
            if nearestX * nearestX + nearestZ * nearestZ < clearanceSquared { return false }
        }
        return true
    }

    func route(from start: SCNVector3, to destination: SCNVector3) -> [SCNVector3]? {
        guard let movementMap,
              [start.x, start.z, destination.x, destination.z].allSatisfy(\.isFinite) else { return nil }

        func nearbyCells(_ point: SCNVector3) -> [GridPoint] {
            guard let centerX = Int(exactly: Double(point.x.rounded())),
                  let centerY = Int(exactly: Double(point.z.rounded())),
                  centerX >= Int.min + 4, centerX <= Int.max - 4,
                  centerY >= Int.min + 4, centerY <= Int.max - 4 else { return [] }
            var candidates: [GridPoint] = []
            for y in (centerY - 4)...(centerY + 4) {
                for x in (centerX - 4)...(centerX + 4) {
                    let cell = GridPoint(x: x, y: y)
                    guard movementMap.allowsSegment(fromX: Double(point.x), fromY: Double(point.z),
                                                    toX: Double(x), toY: Double(y)) else { continue }
                    candidates.append(cell)
                }
            }
            return candidates.sorted {
                let a = hypot(Double($0.x) - Double(point.x), Double($0.y) - Double(point.z))
                let b = hypot(Double($1.x) - Double(point.x), Double($1.y) - Double(point.z))
                if a != b { return a < b }
                return $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y
            }.prefix(8).map { $0 }
        }

        for startCell in nearbyCells(start) {
            for endCell in nearbyCells(destination) {
                guard let cells = movementMap.route(from: startCell, to: endCell,
                                                    maximumVisitedCells: Self.maximumProjectionCells) else { continue }
                var points = [start]
                points.append(contentsOf: cells.map {
                    SCNVector3(CGFloat($0.x), 0, CGFloat($0.y))
                })
                points.append(destination)
                return points
            }
        }
        return nil
    }

    /// Returns only a validated map; callers cannot accidentally install the
    /// partial collision projection as a proof of hunt placement.
    func placementMap(snapshot: WorldSnapshot) -> Result<OutdoorWalkMap, OutdoorWalkPlacementError> {
        switch placementProjection(snapshot: snapshot) {
        case .failure(let error): return .failure(error)
        case .success(let projection):
            // Explicitly incomplete until behavioral verification is possible.
            return projection.map.validatingPlacementInputs(
                validSpawnPositions: projection.diagnostics.possibleStarts,
                geometryCompleteness: .incomplete, spawnCompleteness: .complete)
        }
    }

    func placementDiagnostics(snapshot: WorldSnapshot) -> Result<PlacementDiagnostics, OutdoorWalkPlacementError> {
        placementProjection(snapshot: snapshot).map(\.diagnostics)
    }

    func placementProjection(snapshot: WorldSnapshot)
        -> Result<(map: OutdoorWalkMap, diagnostics: PlacementDiagnostics), OutdoorWalkPlacementError> {
        // Spawn reachability must not depend on the bridge's current state.
        guard let movementMap = makeMovementMap(bridgePassable: false) else {
            return .failure(.geometryIncomplete)
        }
        let roads = snapshot.squareCells + snapshot.squareFootpaths + snapshot.roads
        let anchors = roads + snapshot.houses.map(\.position) + snapshot.buildings.map(\.position) +
            snapshot.gatherables.map(\.position) +
            (snapshot.trainStation.map { [$0.position] } ?? []) + [snapshot.castle.position]
        guard anchors.allSatisfy({ Int(exactly: Double($0.x)) == $0.x &&
                                   Int(exactly: Double($0.y)) == $0.y }),
              let minX = anchors.map(\.x).min(), let maxX = anchors.map(\.x).max(),
              let minY = anchors.map(\.y).min(), let maxY = anchors.map(\.y).max() else {
            return .failure(.searchAreaTooLarge)
        }
        var projectedPlacementObstacles: [OutdoorWalkRectangle] = []
        for rect in placementOnlyObstacles {
            guard let projected = OutdoorWalkRectangle(minX: Double(rect.minX - radius),
                                                        maxX: Double(rect.maxX + radius),
                                                        minY: Double(rect.minZ - radius),
                                                        maxY: Double(rect.maxZ + radius)) else {
                return .failure(.geometryIncomplete)
            }
            projectedPlacementObstacles.append(projected)
        }
        // Use the physical bounds of the collision geometry as well as the
        // village grid and all starts. The half cell is the actual road tile
        // edge, not a hunt placement radius.
        // Include a walkable border around the projected village so routes can
        // go around obstacles at its edge. This finite grid defines the spawn
        // algorithm, not a claim that the unbounded terrain ends here.
        let allObstacles = movementMap.obstacles + projectedPlacementObstacles
        var lowerX = min(Double(minX), allObstacles.map(\.minX).min() ?? .infinity) - 2
        var upperX = max(Double(maxX), allObstacles.map(\.maxX).max() ?? -.infinity) + 2
        var lowerY = min(Double(minY), allObstacles.map(\.minY).min() ?? .infinity) - 2
        var upperY = max(Double(maxY), allObstacles.map(\.maxY).max() ?? -.infinity) + 2
        func cellCount() -> Int? {
            guard let gridMinX = Int(exactly: lowerX.rounded(.up)),
                  let gridMaxX = Int(exactly: upperX.rounded(.down)),
                  let gridMinY = Int(exactly: lowerY.rounded(.up)),
                  let gridMaxY = Int(exactly: upperY.rounded(.down)) else { return nil }
            let (widthDelta, wo) = gridMaxX.subtractingReportingOverflow(gridMinX)
            let (heightDelta, ho) = gridMaxY.subtractingReportingOverflow(gridMinY)
            let (width, wa) = widthDelta.addingReportingOverflow(1)
            let (height, ha) = heightDelta.addingReportingOverflow(1)
            let (count, co) = width.multipliedReportingOverflow(by: height)
            guard !wo, !ho, !wa, !ha, !co, width > 0, height > 0,
                  count <= Self.maximumProjectionCells else { return nil }
            return count
        }
        var clipped = false
        if cellCount() == nil {
            guard let square = snapshot.squareCells.first else { return .failure(.spawnSetIncomplete) }
            let halfSpan = (sqrt(Double(Self.maximumProjectionCells)).rounded(.down) - 2) / 2
            lowerX = max(lowerX, Double(square.x) - halfSpan)
            upperX = min(upperX, Double(square.x) + halfSpan)
            lowerY = max(lowerY, Double(square.y) - halfSpan)
            upperY = min(upperY, Double(square.y) + halfSpan)
            clipped = true
        }
        guard let count = cellCount(),
              let bounds = OutdoorWalkRectangle(minX: lowerX, maxX: upperX, minY: lowerY, maxY: upperY)
        else { return .failure(.searchAreaTooLarge) }
        guard let spawnMap = OutdoorWalkMap(bounds: bounds, obstacles: movementMap.obstacles, visitorRadius: 0),
              let map = OutdoorWalkMap(bounds: bounds, obstacles: movementMap.obstacles, visitorRadius: 0,
                                       placementObstacles: projectedPlacementObstacles) else {
            return .failure(.geometryIncomplete)
        }
        let squareAnchors = snapshot.squareCells.flatMap { cell in
            [-0.25, 0.0, 0.25].flatMap { dx in
                [-0.25, 0.0, 0.25].map { dy in
                    (x: Double(cell.x) + dx, y: Double(cell.y) + dy)
                }
            }
        }.filter { point in
            spawnMap.allowsSegment(fromX: point.x, fromY: point.y,
                                   toX: point.x, toY: point.y)
        }
        guard !squareAnchors.isEmpty else { return .failure(.spawnSetIncomplete) }
        let orderedRoads = Set(roads).map { point in
            (point: point, distance: squareAnchors.reduce(Double.infinity) { nearest, anchor in
                min(nearest, hypot(Double(point.x) - anchor.x, Double(point.y) - anchor.y))
            })
        }.sorted { lhs, rhs in
            if lhs.distance != rhs.distance { return lhs.distance < rhs.distance }
            return lhs.point.y == rhs.point.y
                ? lhs.point.x < rhs.point.x : lhs.point.y < rhs.point.y
        }
        // A lamp can obstruct every integer square centre without blocking the
        // square itself. Require a clear segment from the square to the seed.
        guard let seed = orderedRoads.first(where: { candidate in
            squareAnchors.contains {
                spawnMap.allowsSegment(fromX: $0.x, fromY: $0.y,
                                       toX: Double(candidate.point.x), toY: Double(candidate.point.y))
            }
        })?.point else { return .failure(.spawnSetIncomplete) }
        // Spawn selection and placement proof use the same grid traversal.
        let starts: [GridPoint]
        switch spawnMap.gridComponent(from: seed, maximumVisitedCells: Self.maximumProjectionCells) {
        case .success(let component): starts = component
        case .failure(let error): return .failure(error)
        }
        var blockers = sceneBlockers
        if clipped { blockers.insert("Outdoor projection limited to a bounded area around the village square") }
        let diagnostics = PlacementDiagnostics(possibleStarts: starts, bounds: bounds,
                                               candidateCellCount: count, blockers: blockers.sorted())
        return .success((map, diagnostics))
    }

    private func makeMovementMap(bridgePassable: Bool, excludingBusStops: Bool = false) -> OutdoorWalkMap? {
        guard !invalidGeometry else { return nil }
        // Rectangles are already expanded into visitor-centre space. This
        // permits the existing narrow castle/bridge passage to be carved after
        // expansion; a second radius expansion would close it.
        let limit = 1.0e12
        guard let bounds = OutdoorWalkRectangle(minX: -limit, maxX: limit,
                                                minY: -limit, maxY: limit) else { return nil }
        var result: [OutdoorWalkRectangle] = []
        func expanded(_ rect: Rect) -> Rect {
            Rect(minX: rect.minX - radius, maxX: rect.maxX + radius,
                 minZ: rect.minZ - radius, maxZ: rect.maxZ + radius)
        }
        func append(_ rect: Rect) -> Bool {
            guard let value = OutdoorWalkRectangle(minX: Double(rect.minX), maxX: Double(rect.maxX),
                                                   minY: Double(rect.minZ), maxY: Double(rect.maxZ)) else {
                return false
            }
            result.append(value)
            return true
        }
        // Closed rectangles touch at the edge; retaining that edge as blocked
        // is conservative and avoids a crack in the obstruction.
        func append(_ rect: Rect, except passage: Rect?) -> Bool {
            guard let passage,
                  passage.maxX > rect.minX, passage.minX < rect.maxX,
                  passage.maxZ > rect.minZ, passage.minZ < rect.maxZ else { return append(rect) }
            let left = max(rect.minX, passage.minX), right = min(rect.maxX, passage.maxX)
            let bottom = max(rect.minZ, passage.minZ), top = min(rect.maxZ, passage.maxZ)
            var pieces: [Rect] = []
            if rect.minX < left { pieces.append(Rect(minX: rect.minX, maxX: left, minZ: rect.minZ, maxZ: rect.maxZ)) }
            if right < rect.maxX { pieces.append(Rect(minX: right, maxX: rect.maxX, minZ: rect.minZ, maxZ: rect.maxZ)) }
            if rect.minZ < bottom { pieces.append(Rect(minX: left, maxX: right, minZ: rect.minZ, maxZ: bottom)) }
            if top < rect.maxZ { pieces.append(Rect(minX: left, maxX: right, minZ: top, maxZ: rect.maxZ)) }
            return pieces.allSatisfy { append($0) }
        }
        guard obstacles.allSatisfy({ append(expanded($0)) }),
              (excludingBusStops || busStopObstacles.allSatisfy({ append(expanded($0)) })),
              castleObstacles.allSatisfy({ append(expanded($0), except: castleDoorPassage) }) else { return nil }
        // Pond bounding rectangles conservatively enclose the elliptical water.
        // Only the moat, not the pond, has a bridge passage.
        for item in water {
            let passage = item.isMoat ? bridgePassage : nil
            guard append(expanded(item.rect), except: passage) else { return nil }
        }
        if !bridgePassable, let passage = bridgePassage, let hinge = bridgeHingeZ {
            let deck = Rect(minX: passage.minX, maxX: passage.maxX,
                            minZ: hinge - 0.001, maxZ: passage.maxZ)
            guard append(deck) else { return nil }
        }
        return OutdoorWalkMap(bounds: bounds, obstacles: result, visitorRadius: 0)
    }

    /// Conservative swept head clearance for the entire jump, including the
    /// horizontal footprint of the visitor. Movement remains ground-blocked.
    func allowsJump(x: CGFloat, z: CGFloat, fromX: CGFloat? = nil, fromZ: CGFloat? = nil) -> Bool {
        allows(x: x, z: z, fromX: fromX, fromZ: fromZ) &&
            !overhead.contains { $0.contains(x: x, z: z, margin: 0.12) }
    }

    /// Distance along a horizontal-plus-vertical ray that stays outside every obstacle,
    /// used to keep the third-person camera from sitting inside houses, trees or water.
    func clearDistance(from origin: SCNVector3, direction: SCNVector3, maximum: CGFloat) -> CGFloat {
        let step: CGFloat = 0.03
        var distance: CGFloat = 0
        while distance + step <= maximum {
            let next = distance + step
            if !allows(x: origin.x + direction.x * next, z: origin.z + direction.z * next) { return distance }
            distance = next
        }
        return maximum
    }
}

enum WalkFoliage {
    private static let passThroughNames: Set<String> = [
        "parkShrub", "villageGardenShrub", "courtyardShrub"
    ]

    static func isPassThrough(_ node: SCNNode) -> Bool {
        guard let name = node.name else { return false }
        return passThroughNames.contains(name)
    }
}

/// Pure presentation gates for the narrow, rendered castle crossing and its
/// walk-up entrance. The engine remains authoritative for bridge state.
enum WalkBridgePassage {
    static func canEnterCastle(visitor: SCNVector3, castle: GridPoint) -> Bool {
        abs(visitor.x - CGFloat(castle.x)) <= 0.30 &&
            visitor.z >= CGFloat(castle.y) - 0.20 &&
            visitor.z <= CGFloat(castle.y) + 0.80
    }

    static func isOnDeck(visitor: SCNVector3, castle: GridPoint) -> Bool {
        abs(visitor.x - CGFloat(castle.x)) <= DrawbridgeGeometry.crossingHalfWidth &&
            visitor.z >= CGFloat(castle.y) + DrawbridgeGeometry.hingeOffset &&
            visitor.z <= CGFloat(castle.y) + DrawbridgeGeometry.bankOffset
    }
}

enum WalkCastlePortalAccess {
    static let reach: CGFloat = 1.6

    static func permits(visitor: SCNVector3, hit: SCNVector3) -> Bool {
        hypot(hit.x - visitor.x, hit.z - visitor.z) <= reach
    }
}

/// Portals in first-person interiors must be physically close and foremost
/// in the hit-test result before they can change rooms.
enum WalkInteriorPortalAccess {
    static let reach: CGFloat = 1.6

    static func permits(visitor: SCNVector3, hit: SCNVector3) -> Bool {
        hypot(hit.x - visitor.x, hit.z - visitor.z) <= reach
    }

    static func addClickTarget(to parent: SCNNode, name: String, position: SCNVector3,
                               width: CGFloat, height: CGFloat) {
        let plane = SCNPlane(width: width, height: height)
        let material = SCNMaterial()
        material.diffuse.contents = NSColor.white
        material.transparency = 0.001
        material.isDoubleSided = true
        material.writesToDepthBuffer = false
        plane.materials = [material]
        let target = SCNNode(geometry: plane)
        target.name = name
        target.position = position
        parent.addChildNode(target)
    }
}

/// The visitor's visible body. Height is the unit for jumping: a jump rises 25% of it.
enum WalkAvatar {
    static let height: CGFloat = 0.36
    static let eyeHeight: CGFloat = 0.32
    static let jumpHeight: CGFloat = height * 0.25
    static let nodeName = "walkVisitorAvatar"
    static let gaitHalfCycle = 0.24 * VisualMovement.slowdown

    struct Look {
        var hair: NSColor
        var longHair: Bool
    }

    static func build(appearance: WalkInteractionAppearance, look: Look) -> SCNNode {
        func material(_ color: NSColor) -> SCNMaterial {
            let m = SCNMaterial()
            m.diffuse.contents = color
            m.lightingModel = .lambert
            return m
        }
        func part(_ geometry: SCNGeometry, _ color: NSColor, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat) -> SCNNode {
            geometry.firstMaterial = material(color)
            let node = SCNNode(geometry: geometry)
            node.position = SCNVector3(x, y, z)
            return node
        }
        let root = SCNNode()
        root.name = nodeName
        let trousers = NSColor(calibratedRed: 0.28, green: 0.27, blue: 0.33, alpha: 1)
        // The figure faces -z, like the walk camera at yaw 0.
        for x in [-0.03, 0.03] as [CGFloat] {
            let leg = SCNNode()
            leg.name = x < 0 ? "walkAvatarLeg:left" : "walkAvatarLeg:right"
            leg.position = SCNVector3(x, 0.14, 0)
            leg.addChildNode(part(SCNBox(width: 0.035, height: 0.12, length: 0.04, chamferRadius: 0.008),
                                  trousers, 0, -0.055, 0))
            leg.addChildNode(part(SCNBox(width: 0.039, height: 0.025, length: 0.055, chamferRadius: 0.008),
                                  trousers, 0, -0.117, -0.008))
            root.addChildNode(leg)
        }
        let torso = SCNNode()
        torso.name = "walkAvatarTorso"
        torso.position = SCNVector3(0, 0.21, 0)
        torso.addChildNode(part(SCNBox(width: 0.13, height: 0.14, length: 0.07, chamferRadius: 0.015),
                                appearance.clothes, 0, 0, 0))
        for side: CGFloat in [-1, 1] {
            let arm = SCNNode()
            arm.name = side < 0 ? "walkAvatarArm:left" : "walkAvatarArm:right"
            arm.position = SCNVector3(side * 0.082, 0.045, 0)
            arm.addChildNode(part(SCNBox(width: 0.035, height: 0.11, length: 0.04, chamferRadius: 0.01),
                                  appearance.clothes, 0, -0.045, 0))
            arm.addChildNode(part(SCNSphere(radius: 0.019), appearance.skin, 0, -0.105, 0))
            torso.addChildNode(arm)
        }
        root.addChildNode(torso)
        root.addChildNode(part(SCNSphere(radius: 0.05), appearance.skin, 0, height - 0.05, 0))
        // The camera follows from behind (+z). Keep the face visible at the
        // front and make the portrait's long hair reach down over the back.
        let cap = part(SCNBox(width: 0.101, height: 0.032, length: 0.096, chamferRadius: 0.015),
                       look.hair, 0, 0.344, 0.003)
        cap.name = "walkAvatarHairCap"
        root.addChildNode(cap)
        if look.longHair {
            for side: CGFloat in [-1, 1] {
                let lock = part(SCNBox(width: 0.025, height: 0.13, length: 0.047, chamferRadius: 0.01),
                                look.hair, side * 0.044, 0.278, 0.018)
                lock.name = "walkAvatarHairSide"
                root.addChildNode(lock)
            }
            let back = part(SCNBox(width: 0.105, height: 0.17, length: 0.028, chamferRadius: 0.012),
                            look.hair, 0, 0.258, 0.047)
            back.name = "walkAvatarHairBack"
            root.addChildNode(back)
        }
        for x in [-0.02, 0.02] as [CGFloat] {
            root.addChildNode(part(SCNSphere(radius: 0.007), NSColor.black, x, height - 0.045, -0.047))
        }
        for node in root.childNodes { node.categoryBitMask = 1 << 20 }
        root.categoryBitMask = 1 << 20
        return root
    }

    /// Begin a small limb cycle and let it settle shortly after the final
    /// movement command. Position and appearance continue to come from the
    /// visitor camera and saved visitor preferences.
    static func animateMovement(on root: SCNNode) {
        let leftLeg = root.childNode(withName: "walkAvatarLeg:left", recursively: false)
        let rightLeg = root.childNode(withName: "walkAvatarLeg:right", recursively: false)
        let leftArm = root.childNode(withName: "walkAvatarArm:left", recursively: true)
        let rightArm = root.childNode(withName: "walkAvatarArm:right", recursively: true)
        guard let leftLeg, let rightLeg, let leftArm, let rightArm else { return }

        if leftLeg.action(forKey: "walkAvatarGait") == nil {
            for (limb, swing): (SCNNode, CGFloat) in [
                (leftLeg, 0.42), (rightLeg, -0.42),
                (leftArm, -0.30), (rightArm, 0.30)
            ] {
                let forward = SCNAction.rotateTo(x: swing, y: 0, z: 0, duration: gaitHalfCycle)
                let backward = SCNAction.rotateTo(x: -swing, y: 0, z: 0, duration: gaitHalfCycle)
                limb.runAction(.repeatForever(.sequence([forward, backward])), forKey: "walkAvatarGait")
            }
        }
        root.removeAction(forKey: "walkAvatarGaitStop")
        root.runAction(.sequence([
            .wait(duration: 0.2),
            .run { [weak root] _ in
                guard let root else { return }
                for name in ["walkAvatarLeg:left", "walkAvatarLeg:right",
                             "walkAvatarArm:left", "walkAvatarArm:right"] {
                    guard let limb = root.childNode(withName: name, recursively: true) else { continue }
                    limb.removeAction(forKey: "walkAvatarGait")
                    limb.runAction(.rotateTo(x: 0, y: 0, z: 0, duration: 0.1))
                }
            }
        ]), forKey: "walkAvatarGaitStop")
    }

    static func stopMovement(on root: SCNNode) {
        guard root.childNode(withName: "walkAvatarArm:left", recursively: true)?
            .action(forKey: "walkAvatarGathering") == nil else { return }
        root.removeAction(forKey: "walkAvatarGaitStop")
        for name in ["walkAvatarLeg:left", "walkAvatarLeg:right",
                     "walkAvatarArm:left", "walkAvatarArm:right"] {
            guard let limb = root.childNode(withName: name, recursively: true) else { continue }
            limb.removeAction(forKey: "walkAvatarGait")
            limb.runAction(.rotateTo(x: 0, y: 0, z: 0, duration: 0.1))
        }
    }

    static func animateGathering(on root: SCNNode) {
        root.removeAction(forKey: "walkAvatarGaitStop")
        for name in ["walkAvatarLeg:left", "walkAvatarLeg:right",
                     "walkAvatarArm:left", "walkAvatarArm:right"] {
            root.childNode(withName: name, recursively: true)?.removeAction(forKey: "walkAvatarGait")
            root.childNode(withName: name, recursively: true)?
                .runAction(.rotateTo(x: 0, y: 0, z: 0, duration: 0.1))
        }
        guard let leftArm = root.childNode(withName: "walkAvatarArm:left", recursively: true),
              let rightArm = root.childNode(withName: "walkAvatarArm:right", recursively: true),
              let torso = root.childNode(withName: "walkAvatarTorso", recursively: false) else { return }
        for arm in [leftArm, rightArm] {
            let swing = SCNAction.sequence([
                .rotateTo(x: -0.85, y: 0, z: 0, duration: 0.22),
                .rotateTo(x: 0.38, y: 0, z: 0, duration: 0.14),
                .rotateTo(x: 0, y: 0, z: 0, duration: 0.18)
            ])
            arm.runAction(.repeatForever(swing), forKey: "walkAvatarGathering")
        }
        let lean = SCNAction.sequence([
            .rotateTo(x: 0.12, y: 0, z: 0, duration: 0.25),
            .rotateTo(x: -0.04, y: 0, z: 0, duration: 0.30)
        ])
        torso.runAction(.repeatForever(lean), forKey: "walkAvatarGathering")
    }

    static func stopGathering(on root: SCNNode) {
        for name in ["walkAvatarArm:left", "walkAvatarArm:right", "walkAvatarTorso",
                     "walkAvatarLeg:left", "walkAvatarLeg:right"] {
            guard let node = root.childNode(withName: name, recursively: true) else { continue }
            node.removeAction(forKey: "walkAvatarGathering")
            node.runAction(.rotateTo(x: 0, y: 0, z: 0, duration: 0.12))
        }
    }
}

@MainActor
final class WalkPausedGait {
    private weak var avatar: SCNNode?
    private var timer: Timer?

    deinit { timer?.invalidate() }

    func animate(on avatar: SCNNode) {
        if self.avatar !== avatar {
            stop()
            self.avatar = avatar
            avatar.removeAction(forKey: "walkAvatarGaitStop")
            for name in ["walkAvatarLeg:left", "walkAvatarLeg:right", "walkAvatarArm:left", "walkAvatarArm:right"] {
                avatar.childNode(withName: name, recursively: true)?.removeAction(forKey: "walkAvatarGait")
            }
        }
        let swing = CGFloat(sin(ProcessInfo.processInfo.systemUptime * .pi / WalkAvatar.gaitHalfCycle)) * 0.42
        pose(avatar, swing: swing)
        timer?.invalidate()
        let timer = Timer(timeInterval: 0.2, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.stop() }
        }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        if let avatar { pose(avatar, swing: 0) }
        avatar = nil
    }

    private func pose(_ avatar: SCNNode, swing: CGFloat) {
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        defer { SCNTransaction.commit() }
        for (name, angle) in [
            ("walkAvatarLeg:left", swing), ("walkAvatarLeg:right", -swing),
            ("walkAvatarArm:left", -swing * 0.3 / 0.42), ("walkAvatarArm:right", swing * 0.3 / 0.42)
        ] {
            avatar.childNode(withName: name, recursively: true)?.eulerAngles.x = angle
        }
    }
}

/// Parabolic jump: apex is `WalkAvatar.jumpHeight`, independent of horizontal movement.
enum WalkJump {
    static let duration: TimeInterval = 0.5

    static func offset(elapsed: TimeInterval, heightMultiplier: CGFloat = 1) -> CGFloat {
        guard elapsed >= 0, elapsed < duration else { return 0 }
        let u = CGFloat(elapsed / duration)
        return WalkAvatar.jumpHeight * heightMultiplier * 4 * u * (1 - u)
    }
}

@MainActor
final class WalkJumpAnimator {
    private var lastVersion: Int?
    private var startedAt: TimeInterval?
    private var timer: Timer?

    var offset: CGFloat {
        guard let startedAt else { return 0 }
        return WalkJump.offset(elapsed: ProcessInfo.processInfo.systemUptime - startedAt)
    }

    func update(version: Int, inputEnabled: Bool, canJump: Bool, onFrame: @escaping () -> Void) {
        let requested = lastVersion != nil && lastVersion != version
        lastVersion = version
        guard inputEnabled, canJump else {
            stop()
            onFrame()
            return
        }
        if requested { start(onFrame: onFrame) }
        onFrame()
    }

    private func start(onFrame: @escaping () -> Void) {
        stop()
        startedAt = ProcessInfo.processInfo.systemUptime
        timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let start = self.startedAt else { return }
                if ProcessInfo.processInfo.systemUptime - start >= WalkJump.duration {
                    self.stop()
                }
                onFrame()
            }
        }
        if let timer { RunLoop.main.add(timer, forMode: .common) }
    }

    private func stop() {
        timer?.invalidate()
        timer = nil
        startedAt = nil
    }
}

/// Third-person chase camera behind the visitor, shortened when something blocks the view.
enum WalkChaseCamera {
    static let distance: CGFloat = 0.7
    /// Below this distance the camera would sit inside the body, so the figure is hidden.
    static let minimumVisibleDistance: CGFloat = 0.25

    static func place(eye: SCNVector3, yaw: CGFloat, pitch: CGFloat,
                      collision: WalkCollision?) -> (position: SCNVector3, distance: CGFloat) {
        let forward = SCNVector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
        let back = SCNVector3(-forward.x, -forward.y, -forward.z)
        var d = distance
        if let collision {
            d = collision.clearDistance(from: eye, direction: back, maximum: distance)
        }
        var y = eye.y + back.y * d + 0.04
        y = max(0.05, y)
        return (SCNVector3(eye.x + back.x * d, y, eye.z + back.z * d), d)
    }
}

struct WalkWhistleShape: Shape {
    func path(in rect: CGRect) -> Path {
        // Adapted from Kelan's public-domain whistle icon:
        // https://commons.wikimedia.org/wiki/File:Whistle_icon.svg
        var path = Path()
        path.move(to: CGPoint(x: 170, y: 3))
        path.addCurve(to: CGPoint(x: 138, y: 10), control1: CGPoint(x: 159, y: 3),
                      control2: CGPoint(x: 149, y: 5))
        path.addLine(to: CGPoint(x: 2.5, y: 81))
        path.addLine(to: CGPoint(x: 2.5, y: 121))
        path.addLine(to: CGPoint(x: 46, y: 167))
        path.addLine(to: CGPoint(x: 125, y: 123))
        path.addLine(to: CGPoint(x: 153, y: 153))
        path.addCurve(to: CGPoint(x: 235, y: 159), control1: CGPoint(x: 172, y: 172),
                      control2: CGPoint(x: 206, y: 175))
        path.addCurve(to: CGPoint(x: 265, y: 73), control1: CGPoint(x: 268, y: 140),
                      control2: CGPoint(x: 282, y: 101))
        path.addCurve(to: CGPoint(x: 257, y: 62), control1: CGPoint(x: 263, y: 69),
                      control2: CGPoint(x: 260, y: 66))
        path.addLine(to: CGPoint(x: 211, y: 18))
        path.addCurve(to: CGPoint(x: 170, y: 3), control1: CGPoint(x: 200, y: 8),
                      control2: CGPoint(x: 186, y: 2.5))
        path.closeSubpath()
        return path.applying(CGAffineTransform(a: rect.width / 275, b: 0, c: 0,
                                               d: rect.height / 173, tx: rect.minX, ty: rect.minY))
    }
}

struct WalkWhistleDetails: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 3, y: 81))
        path.addLine(to: CGPoint(x: 46, y: 128))
        path.addLine(to: CGPoint(x: 46, y: 167))
        path.move(to: CGPoint(x: 46, y: 128))
        path.addLine(to: CGPoint(x: 183, y: 53))
        path.addCurve(to: CGPoint(x: 258, y: 63), control1: CGPoint(x: 210, y: 40),
                      control2: CGPoint(x: 240, y: 44))
        path.move(to: CGPoint(x: 140, y: 114))
        path.addLine(to: CGPoint(x: 46, y: 167))
        path.move(to: CGPoint(x: 129, y: 25))
        path.addLine(to: CGPoint(x: 145, y: 17))
        path.addLine(to: CGPoint(x: 172, y: 45))
        path.addLine(to: CGPoint(x: 156, y: 53))
        path.closeSubpath()
        return path.applying(CGAffineTransform(a: rect.width / 275, b: 0, c: 0,
                                               d: rect.height / 173, tx: rect.minX, ty: rect.minY))
    }
}

struct WalkControls: View {
    @ObservedObject var walk: WalkModeState
    @EnvironmentObject private var preferences: Preferences
    let language: Preferences.Language
    @Binding var zoom: Double
    let exit: () -> Void
    let leaveBuilding: () -> Void
    var hotelInterior = false

    private func label(_ key: String) -> String {
        AppLocalization.string(key, language: language)
    }
    private var indoors: Bool {
        walk.castleRoom != nil || walk.marketID != nil || walk.buildingID != nil || hotelInterior
    }

    private let controlContentWidth: CGFloat = 156
    private let buttonHeight: CGFloat = 26
    private let spacing: CGFloat = 4
    private var buttonWidth: CGFloat { (controlContentWidth - spacing * 2) / 3 }
    private var movementPadWidth: CGFloat { controlContentWidth }

    private func tooltip(_ key: String) -> String {
        AppLocalization.string(key, language: language)
    }

    private func button(_ icon: String, _ text: String, _ help: String,
                        _ direction: WalkModeState.Direction) -> some View {
        Button {
            walk.move(direction)
            walk.requestInputFocus()
        } label: {
            Image(systemName: icon)
        }
        .frame(width: buttonWidth, height: buttonHeight)
        .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
        .buttonStyle(.plain)
        .accessibilityLabel(text)
        .accessibilityHint(help)
        .help(Text(help))
    }

    private func iconButton(_ icon: String, _ text: String, _ help: String,
                            action: @escaping () -> Void) -> some View {
        Button {
            action()
            walk.requestInputFocus()
        } label: {
            Image(systemName: icon)
        }
        .frame(width: buttonWidth, height: buttonHeight)
        .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
        .buttonStyle(.plain)
        .accessibilityLabel(text)
        .accessibilityHint(help)
        .help(Text(help))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            VStack(spacing: spacing) {
                ForEach(WalkModeState.movementPadRows.indices, id: \.self) { row in
                    HStack(spacing: spacing) {
                        ForEach(WalkModeState.movementPadRows[row].indices, id: \.self) { column in
                            if let direction = WalkModeState.movementPadRows[row][column] {
                                switch direction {
                                case .left:
                                    button("arrow.turn.up.left", label("walk.control.turnLeft"),
                                           tooltip("walk.control.turnLeft.tooltip"), direction)
                                case .forward:
                                    button("arrow.up", label("walk.control.forward"),
                                           tooltip("walk.control.forward.tooltip"), direction)
                                case .backward:
                                    button("arrow.down", label("walk.control.backward"),
                                           tooltip("walk.control.backward.tooltip"), direction)
                                case .right:
                                    button("arrow.turn.up.right", label("walk.control.turnRight"),
                                           tooltip("walk.control.turnRight.tooltip"), direction)
                                }
                            } else if row == 1 && column == 0 {
                                iconButton("figure.jumprope", label("walk.control.jump"),
                                           tooltip("walk.control.jump.tooltip")) { walk.jump() }
                                    .disabled(!WalkFeatureAvailability.jump)
                            } else if row == 1 && column == 2 {
                                Button {
                                    walk.callFavoriteHorse(preferences.favoriteHorseID)
                                    walk.requestInputFocus()
                                } label: {
                                    ZStack {
                                        WalkWhistleShape()
                                            .fill(preferences.favoriteHorseID == nil ? Color.clear : Color.primary.opacity(0.35))
                                        WalkWhistleShape().stroke(Color.primary, lineWidth: 1)
                                        WalkWhistleDetails().stroke(Color.primary, lineWidth: 1)
                                    }
                                    .frame(width: 23, height: 15)
                                    .frame(width: buttonWidth, height: buttonHeight)
                                    .contentShape(Rectangle())
                                }
                                .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
                                .buttonStyle(.plain)
                                .accessibilityLabel(label("horse.whistle"))
                                .accessibilityHint(tooltip("horse.whistle"))
                                .help(Text(tooltip("horse.whistle")))
                                .disabled(preferences.favoriteHorseID == nil || indoors || walk.mountedHorse != nil)
                            } else {
                                Color.clear.frame(width: buttonWidth, height: buttonHeight).accessibilityHidden(true)
                            }
                        }
                    }
                }
            }
            .frame(width: movementPadWidth, alignment: .leading)
            HStack(spacing: spacing) {
                iconButton("map.fill", label("walk.control.backToMap"),
                           tooltip("walk.control.backToMap.tooltip"), action: exit)
                    .disabled(walk.multiplayerSessionActive && !hotelInterior)
                iconButton("leaf.fill", label("walk.control.goOutside"),
                           tooltip("walk.control.goOutside.tooltip"), action: leaveBuilding)
                    .disabled(!indoors || walk.isRidingCarriage)
                iconButton(walk.effectivePerspective == .thirdPerson ? "video.fill" : "video",
                           walk.effectivePerspective == .thirdPerson
                               ? label("walk.control.firstPerson")
                               : label("walk.control.thirdPerson"),
                           tooltip("walk.control.perspective.tooltip")) {
                    walk.togglePerspective()
                }
                .disabled(!WalkFeatureAvailability.thirdPerson)
            }
            .frame(width: movementPadWidth, alignment: .leading)
            .frame(width: controlContentWidth, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(label("walk.control.zoom")).font(.caption)
                Slider(value: $zoom, in: 35...85)
                    .frame(width: controlContentWidth)
                    .accessibilityLabel(label("walk.control.fieldOfView"))
            }
            .frame(width: controlContentWidth, alignment: .leading)
            if let notice = walk.notice {
                Text(notice).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(8)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
    }
}
