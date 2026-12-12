import AppKit
import SceneKit
import SwiftUI
import GameCore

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
            guard water || (maxY > 0.13 && minY < 0.45) else { return }
            obstacles.append(Rect(minX: minX, maxX: maxX, minZ: minZ, maxZ: maxZ))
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
                        name.hasPrefix("walkPark:") {
                visit(node)
            }
        }
    }

    func allows(x: CGFloat, z: CGFloat) -> Bool {
        !obstacles.contains { $0.contains(x: x, z: z, margin: radius) }
    }
}

struct WalkControls: View {
    @ObservedObject var walk: WalkModeState
    let dutch: Bool
    @Binding var zoom: Double
    let exit: () -> Void
    let leaveBuilding: () -> Void

    private func label(_ nl: String, _ en: String) -> String { dutch ? nl : en }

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
            HStack {
                Text(label("Zoom", "Zoom")).font(.caption)
                Slider(value: $zoom, in: 35...85)
                    .frame(width: 120)
                    .accessibilityLabel(label("Gezichtsveld", "Field of view"))
            }
            Text(label("Pijltjes of WASD: lopen en draaien", "Arrow keys or WASD: walk and turn"))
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
