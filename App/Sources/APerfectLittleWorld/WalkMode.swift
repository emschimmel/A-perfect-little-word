import AppKit
import SceneKit
import SwiftUI
import GameCore

enum WalkPerspective: String, CaseIterable {
    case firstPerson, thirdPerson
    var toggled: WalkPerspective { self == .firstPerson ? .thirdPerson : .firstPerson }
}

enum WalkFeatureAvailability {
    // The chase camera can currently lose the avatar or intersect geometry.
    // Do not expose it until collision, framing and visual checks are complete.
    static let thirdPerson = false
    // The existing walk collision does not cover every surface or moving prop
    // (for example the winter sledding hill and sled).
    static let jump = false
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
    enum Direction {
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
    @Published var isActive = false {
        didSet {
            if !isActive {
                castleRoom = nil
                marketID = nil
                buildingID = nil
                notice = nil
            }
        }
    }
    @Published var commandVersion = 0
    @Published var jumpVersion = 0
    @Published private(set) var perspective: WalkPerspective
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
              castleRoom == nil, marketID == nil, buildingID == nil else { return }
        jumpVersion += 1
    }
    @Published private(set) var castleRoom: CastleRoom?
    @Published private(set) var marketID: ID?
    @Published private(set) var buildingID: ID?
    @Published var notice: String?
    var command: Direction = .forward

    func move(_ direction: Direction) {
        guard isActive else { return }
        notice = nil
        command = direction
        commandVersion += 1
    }

    func enterCastle() {
        guard isActive else { return }
        notice = nil
        castleRoom = .throneRoom
    }

    func navigateCastle(to room: CastleRoom) {
        guard isActive, let current = castleRoom,
              CastleRooms.links(current).contains(where: { $0.target == room }) else { return }
        notice = nil
        castleRoom = room
    }

    func leaveCastle() {
        castleRoom = nil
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
    private var keys: Set<UInt16> = []
    private var timer: Timer?

    func down(_ code: UInt16, step: @escaping (WalkModeState.Direction) -> Void) {
        guard let direction = WalkModeState.Direction.key(code), keys.insert(code).inserted else { return }
        step(direction)
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 0.06, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                guard NSApp.isActive else { self.stop(); return }
                for code in self.keys.sorted() {
                    if let direction = WalkModeState.Direction.key(code) { step(direction) }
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
    }
}

/// Conservative presentation-only collision bounds from the actual rendered meshes.
/// Water uses its rendered bounds; the moat bridge remains blocked until its
/// visitor crossing and occupancy semantics are specified.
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
    private let radius: CGFloat = 0.09

    init(root: SCNNode) {
        func addBounds(_ node: SCNNode, water: Bool = false) {
            guard node.geometry != nil, let bounds = node.geometry?.boundingBox else { return }
            let corners = [bounds.min.x, bounds.max.x].flatMap { x in
                [bounds.min.y, bounds.max.y].flatMap { y in
                    [bounds.min.z, bounds.max.z].map { z in
                        node.convertPosition(SCNVector3(x, y, z), to: root)
                    }
                }
            }
            guard let minX = corners.map(\.x).min(), let maxX = corners.map(\.x).max(),
                  let minY = corners.map(\.y).min(), let maxY = corners.map(\.y).max(),
                  let minZ = corners.map(\.z).min(), let maxZ = corners.map(\.z).max() else { return }
            let rect = Rect(minX: minX, maxX: maxX, minZ: minZ, maxZ: maxZ)
            if !water && maxY > WalkAvatar.height &&
                minY < WalkAvatar.height + WalkAvatar.jumpHeight {
                overhead.append(rect)
            }
            if water || (maxY > 0.13 && minY < 0.45) {
                obstacles.append(rect)
            }
        }

        func visit(_ node: SCNNode) {
            // Text, movable figures and effects are not static barriers.
            if node.geometry is SCNText { return }
            addBounds(node)
            for child in node.childNodes { visit(child) }
        }

        for node in root.childNodes {
            let name = node.name ?? ""
            if name == "pondGroup" {
                if let pond = node.childNode(withName: "pond", recursively: false) {
                    addBounds(pond, water: true)
                }
            } else if name == "castleMoatWater" {
                addBounds(node, water: true)
            } else if name.hasPrefix("select:") || name.hasPrefix("gatherableID:") ||
                        name.hasPrefix("houseGarden:") || name == "schoolPlayground" ||
                        name == "streetLamp" || name == "villageGarden" ||
                        name.hasPrefix("walkPark:") || name.hasPrefix("telephoneBooth:") {
                visit(node)
            }
        }
    }

    func allows(x: CGFloat, z: CGFloat) -> Bool {
        !obstacles.contains { $0.contains(x: x, z: z, margin: radius) }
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
            root.addChildNode(part(SCNBox(width: 0.045, height: 0.14, length: 0.05, chamferRadius: 0.01), trousers, x, 0.07, 0))
            root.addChildNode(part(SCNBox(width: 0.035, height: 0.12, length: 0.04, chamferRadius: 0.01), appearance.clothes, x * 3, 0.20, 0))
            root.addChildNode(part(SCNSphere(radius: 0.02), appearance.skin, x * 3, 0.135, 0))
        }
        root.addChildNode(part(SCNBox(width: 0.13, height: 0.14, length: 0.07, chamferRadius: 0.015), appearance.clothes, 0, 0.21, 0))
        root.addChildNode(part(SCNSphere(radius: 0.05), appearance.skin, 0, height - 0.05, 0))
        root.addChildNode(part(SCNSphere(radius: 0.054), look.hair, 0, height - 0.054, 0.01))
        if look.longHair {
            root.addChildNode(part(SCNBox(width: 0.09, height: 0.1, length: 0.03, chamferRadius: 0.01), look.hair, 0, 0.29, 0.045))
        }
        for x in [-0.02, 0.02] as [CGFloat] {
            root.addChildNode(part(SCNSphere(radius: 0.007), NSColor.black, x, height - 0.045, -0.047))
        }
        for node in root.childNodes { node.categoryBitMask = 1 << 20 }
        root.categoryBitMask = 1 << 20
        return root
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
    let dutch: Bool
    @Binding var zoom: Double
    let exit: () -> Void
    let leaveBuilding: () -> Void

    private func label(_ nl: String, _ en: String) -> String { dutch ? nl : en }
    private var indoors: Bool {
        walk.castleRoom != nil || walk.marketID != nil || walk.buildingID != nil
    }

    private func button(_ icon: String, _ text: String, _ direction: WalkModeState.Direction) -> some View {
        Button { walk.move(direction) } label: {
            Image(systemName: icon).frame(width: 26, height: 22)
        }
        .accessibilityLabel(text)
        .help(text)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                button("arrow.turn.up.left", label("Draai links", "Turn left"), .left)
                button("arrow.up", label("Vooruit", "Forward"), .forward)
                button("arrow.down", label("Achteruit", "Backward"), .backward)
                button("arrow.turn.up.right", label("Draai rechts", "Turn right"), .right)
                if walk.castleRoom != nil || walk.marketID != nil || walk.buildingID != nil {
                    Button(label("Naar buiten", "Leave building"), action: leaveBuilding)
                }
                Button(label("Terug naar kaart", "Back to map"), action: exit)
            }
            HStack(spacing: 5) {
                Button { walk.jump() } label: {
                    Image(systemName: "figure.jumprope").frame(width: 26, height: 22)
                }
                .disabled(!WalkFeatureAvailability.jump || indoors)
                .accessibilityLabel(label("Spring", "Jump"))
                .help(label("Nog niet beschikbaar: ondergrond en botsingen.",
                            "Not yet available: terrain and collision."))
                Button { walk.togglePerspective() } label: {
                    Text(label("Derde persoon", "Third person"))
                }
                .disabled(!WalkFeatureAvailability.thirdPerson || indoors)
                .help(label("Nog niet beschikbaar: camerabotsing en beeldkader.",
                            "Not yet available: camera collision and framing."))
            }
            if !WalkFeatureAvailability.thirdPerson {
                Text(label("Derde persoon geblokkeerd: camera en botsingen nog niet gereed.",
                           "Third person blocked: camera and collision are not ready."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            if !WalkFeatureAvailability.jump {
                Text(label("Springen geblokkeerd: ondergrond en botsingen nog niet gereed.",
                           "Jumping blocked: terrain and collision are not ready."))
                    .font(.caption).foregroundStyle(.secondary)
            } else if indoors {
                Text(label("Springen is alleen buiten beschikbaar.",
                           "Jumping is only available outdoors."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Text(label("Zoom", "Zoom")).font(.caption)
                Slider(value: $zoom, in: 35...85)
                    .frame(width: 120)
                    .accessibilityLabel(label("Gezichtsveld", "Field of view"))
            }
            Text(label("Pijltjes of WASD: lopen en draaien.",
                       "Arrow keys or WASD: walk and turn."))
                .font(.caption).foregroundStyle(.secondary)
            Text(label("Houd de muisknop ingedrukt en sleep om rond te kijken.",
                       "Hold and drag the mouse to look around."))
                .font(.caption).foregroundStyle(.secondary)
            if let notice = walk.notice {
                Text(notice).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(8)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
    }
}
