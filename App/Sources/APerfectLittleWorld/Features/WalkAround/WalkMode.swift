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
                castleRoom = nil
                castlePlace = nil
                marketID = nil
                buildingID = nil
                isRidingCarriage = false
                carriageCourtyardApproach = nil
                carriageCourtyardReturn = nil
                notice = nil
            }
        }
    }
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
        return WalkAvatar.Look(hair: Palette.color(hair.hex), longHair: sex == .female)
    }

    func jump() {
        guard WalkFeatureAvailability.jump, isActive,
              !isRidingCarriage, castlePlace == nil, marketID == nil, buildingID == nil else { return }
        jumpVersion += 1
    }
    @Published private(set) var castleRoom: CastleRoom?
    @Published private(set) var castlePlace: CastlePlace?
    @Published private(set) var marketID: ID?
    @Published private(set) var buildingID: ID?
    @Published var notice: String?
    var command: Direction = .forward

    func move(_ direction: Direction) {
        guard isActive, !isRidingCarriage else { return }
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
        buildingID = id
    }

    func leaveBuilding() {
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
    private static let collisionSampleDistance: CGFloat = 0.08

    static func positions(fromX: CGFloat, fromZ: CGFloat, yaw: CGFloat,
                          direction: WalkModeState.Direction,
                          elapsedSeconds: TimeInterval, indoors: Bool = false) -> [SCNVector3] {
        guard direction == .forward || direction == .backward,
              elapsedSeconds.isFinite, elapsedSeconds > 0 else { return [] }

        let realSecondsPerGameMinute = Balance.realSecondsPerDay / Double(Balance.minutesPerDay)
        let distance = CGFloat(elapsedSeconds / realSecondsPerGameMinute / Balance.walkingMinutesPerHouseWidth)
            * (indoors ? indoorSpeedMultiplier : 1)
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

/// Conservative presentation-only collision bounds from the actual rendered meshes.
/// The moat is traversable only along the drawbridge passage (hill path plus
/// deck). Crossing onto the deck requires the bridge to be fully open.
struct WalkCollision {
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
    private var overhead: [Rect] = []
    private struct WaterBounds {
        let rect: Rect
        let elliptical: Bool

        func contains(x: CGFloat, z: CGFloat, margin: CGFloat) -> Bool {
            guard elliptical else { return rect.contains(x: x, z: z, margin: margin) }
            let radiusX = (rect.maxX - rect.minX) / 2 + margin
            let radiusZ = (rect.maxZ - rect.minZ) / 2 + margin
            guard radiusX > 0, radiusZ > 0 else { return false }
            let dx = (x - (rect.minX + rect.maxX) / 2) / radiusX
            let dz = (z - (rect.minZ + rect.maxZ) / 2) / radiusZ
            return dx * dx + dz * dz <= 1
        }
    }
    private var water: [WaterBounds] = []
    private var bridgePassage: Rect?
    /// World z of the hinge; the deck zone is `z >= bridgeHingeZ`.
    private var bridgeHingeZ: CGFloat?
    private var castleObstacles: [Rect] = []
    private var castleDoorPassage: Rect?
    private let bridgeOpen: Bool
    private let radius: CGFloat = 0.09

    init(root: SCNNode, bridgeOpen: Bool = false) {
        self.bridgeOpen = bridgeOpen
        var collectedObstacles: [Rect] = []
        var collectedOverhead: [Rect] = []
        var collectedWater: [WaterBounds] = []
        var collectedBridgePassage: Rect?
        var collectedBridgeHingeZ: CGFloat?
        var collectedCastleObstacles: [Rect] = []
        var collectedCastleDoorPassage: Rect?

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

        func addBounds(_ node: SCNNode, water isWater: Bool = false, castleModel: Bool = false) {
            guard !WalkFoliage.isPassThrough(node) else { return }
            guard !SeasonalScenery.isDecoration(node) else { return }
            guard let bounds = node.geometry?.boundingBox,
                  let rect = horizontalBounds(node) else { return }
            let corners = [bounds.min.x, bounds.max.x].flatMap { x in
                [bounds.min.y, bounds.max.y].flatMap { y in
                    [bounds.min.z, bounds.max.z].map { z in
                        node.convertPosition(SCNVector3(x, y, z), to: root)
                    }
                }
            }
            guard let minY = corners.map(\.y).min(), let maxY = corners.map(\.y).max() else { return }
            if !isWater && maxY > WalkAvatar.height &&
                minY < WalkAvatar.height + WalkAvatar.jumpHeight {
                collectedOverhead.append(rect)
            }
            if isWater {
                let roundedWater = node.geometry is SCNCylinder ||
                    node.geometry is SCNSphere || node.geometry is SCNCapsule
                collectedWater.append(WaterBounds(rect: rect, elliptical: roundedWater))
            } else if maxY > 0.13 && minY < 0.45 {
                if castleModel { collectedCastleObstacles.append(rect) }
                else { collectedObstacles.append(rect) }
            }
        }

        func visit(_ node: SCNNode, castleModel: Bool = false) {
            // Text, movable figures and effects are not static barriers.
            if node.geometry is SCNText { return }
            addBounds(node, castleModel: castleModel)
            for child in node.childNodes { visit(child, castleModel: castleModel) }
        }

        for node in root.childNodes {
            let name = node.name ?? ""
            if name == "pondGroup" {
                if let pond = node.childNode(withName: "pond", recursively: false) {
                    addBounds(pond, water: true)
                }
            } else if name == "castleMoatWater" {
                addBounds(node, water: true)
            } else if name == "drawbridge" {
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
                                                  minZ: centerZ + 0.08, maxZ: centerZ + 0.40)
                visit(node, castleModel: true)
            } else if name.hasPrefix("select:") || name.hasPrefix("gatherableID:") ||
                        name.hasPrefix("houseGarden:") || name == "schoolPlayground" ||
                        name == "streetLamp" || name == "villageGarden" ||
                        name.hasPrefix("walkPark:") || name.hasPrefix("telephoneBooth:") {
                visit(node)
            }
        }
        self.obstacles = collectedObstacles
        self.overhead = collectedOverhead
        self.water = collectedWater
        self.bridgePassage = collectedBridgePassage
        self.bridgeHingeZ = collectedBridgeHingeZ
        self.castleObstacles = collectedCastleObstacles
        self.castleDoorPassage = collectedCastleDoorPassage
    }

    func allows(x: CGFloat, z: CGFloat, fromX: CGFloat? = nil, fromZ: CGFloat? = nil) -> Bool {
        guard !obstacles.contains(where: { $0.contains(x: x, z: z, margin: radius) }) else { return false }
        let isCastleDoor = castleDoorPassage?.contains(x: x, z: z, margin: 0) == true
        if !isCastleDoor && castleObstacles.contains(where: { $0.contains(x: x, z: z, margin: radius) }) {
            return false
        }
        let isOnBridgePath = bridgePassage?.contains(x: x, z: z, margin: 0) == true
        // Small tolerance: the hinge z comes from a Float scene position.
        if isOnBridgePath, !bridgeOpen, let hingeZ = bridgeHingeZ.map({ $0 - 0.001 }), z >= hingeZ {
            // Not fully open: nobody may step onto the deck zone, from the bank
            // or from the hilltop. A visitor already on the deck when it began
            // closing may move anywhere on the passage, so they are never trapped.
            let wasOnDeck = bridgePassage?.contains(x: fromX ?? .nan, z: fromZ ?? .nan, margin: 0) == true &&
                (fromZ ?? -.infinity) >= hingeZ
            if !wasOnDeck { return false }
        }
        if water.contains(where: { $0.contains(x: x, z: z, margin: radius) }) {
            // Off the passage the moat is never walkable; the hilltop part of
            // the passage is walkable in every bridge state.
            return isOnBridgePath
        }
        return true
    }

    /// Conservative swept head clearance for the entire jump, including the
    /// horizontal footprint of the visitor. Movement remains ground-blocked.
    func allowsJump(x: CGFloat, z: CGFloat) -> Bool {
        allows(x: x, z: z) &&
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
            visitor.z <= CGFloat(castle.y) + 0.42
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
        root.addChildNode(part(SCNSphere(radius: 0.054), look.hair, 0, height - 0.054, 0.01))
        if look.longHair {
            for side: CGFloat in [-1, 1] {
                root.addChildNode(part(SCNBox(width: 0.022, height: 0.105, length: 0.03, chamferRadius: 0.008),
                                       look.hair, side * 0.042, 0.292, 0.022))
            }
            root.addChildNode(part(SCNBox(width: 0.075, height: 0.075, length: 0.025, chamferRadius: 0.008),
                                   look.hair, 0, 0.287, 0.047))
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
                let forward = SCNAction.rotateTo(x: swing, y: 0, z: 0, duration: 0.12 * VisualMovement.slowdown)
                let backward = SCNAction.rotateTo(x: -swing, y: 0, z: 0, duration: 0.12 * VisualMovement.slowdown)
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
        let swing = CGFloat(sin(ProcessInfo.processInfo.systemUptime * .pi / (0.12 * VisualMovement.slowdown))) * 0.42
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

    static func offset(elapsed: TimeInterval) -> CGFloat {
        guard elapsed >= 0, elapsed < duration else { return 0 }
        let u = CGFloat(elapsed / duration)
        return WalkAvatar.jumpHeight * 4 * u * (1 - u)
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

struct WalkControls: View {
    @ObservedObject var walk: WalkModeState
    let language: Preferences.Language
    @Binding var zoom: Double
    let exit: () -> Void
    let leaveBuilding: () -> Void

    @State private var waveAngle = 0.0

    private func label(_ nl: String, _ en: String) -> String {
        AppLocalization.pair(nl, englishFallback: en, language: language)
    }
    private var indoors: Bool {
        walk.castleRoom != nil || walk.marketID != nil || walk.buildingID != nil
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

    private func waveHand() {
        withAnimation(.easeInOut(duration: 0.12).repeatCount(6, autoreverses: true)) {
            waveAngle = 22
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            waveAngle = 0
        }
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
                                    button("arrow.turn.up.left", label("Draai links", "Turn left"),
                                           tooltip("walk.control.turnLeft.tooltip"), direction)
                                case .forward:
                                    button("arrow.up", label("Vooruit", "Forward"),
                                           tooltip("walk.control.forward.tooltip"), direction)
                                case .backward:
                                    button("arrow.down", label("Achteruit", "Backward"),
                                           tooltip("walk.control.backward.tooltip"), direction)
                                case .right:
                                    button("arrow.turn.up.right", label("Draai rechts", "Turn right"),
                                           tooltip("walk.control.turnRight.tooltip"), direction)
                                }
                            } else if row == 1 && column == 0 {
                                iconButton("figure.jumprope", label("Spring", "Jump"),
                                           tooltip("walk.control.jump.tooltip")) { walk.jump() }
                                    .disabled(!WalkFeatureAvailability.jump)
                            } else if row == 1 && column == 2 {
                                iconButton("hand.wave.fill", label("Zwaai", "Wave"),
                                           tooltip("walk.control.wave.tooltip")) { waveHand() }
                                    .rotationEffect(.degrees(waveAngle))
                            } else {
                                Color.clear.frame(width: buttonWidth, height: buttonHeight).accessibilityHidden(true)
                            }
                        }
                    }
                }
            }
            .frame(width: movementPadWidth, alignment: .leading)
            HStack(spacing: spacing) {
                iconButton("map.fill", label("Terug naar kaart", "Back to map"),
                           tooltip("walk.control.backToMap.tooltip"), action: exit)
                iconButton("leaf.fill", label("Naar buiten", "Go outside"),
                           tooltip("walk.control.goOutside.tooltip"), action: leaveBuilding)
                    .disabled(!indoors || walk.castleRoom != nil)
                iconButton(walk.effectivePerspective == .thirdPerson ? "video.fill" : "video",
                           walk.effectivePerspective == .thirdPerson
                               ? label("Eerste persoon", "First person")
                               : label("Derde persoon", "Third person"),
                           tooltip("walk.control.perspective.tooltip")) {
                    walk.togglePerspective()
                }
                .disabled(!WalkFeatureAvailability.thirdPerson)
            }
            .frame(width: movementPadWidth, alignment: .leading)
            .frame(width: controlContentWidth, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(label("Zoom", "Zoom")).font(.caption)
                Slider(value: $zoom, in: 35...85)
                    .frame(width: controlContentWidth)
                    .accessibilityLabel(label("Gezichtsveld", "Field of view"))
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
