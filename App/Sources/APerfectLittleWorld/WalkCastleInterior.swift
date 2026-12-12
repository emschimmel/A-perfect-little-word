import AppKit
import SceneKit
import SwiftUI
import GameCore

/// First-person presentation of the castle's decided room graph. Room identity,
/// queen/jester room and worker occupancy come only from the current snapshot.
struct WalkCastleInteriorScene: NSViewRepresentable {
    let snapshot: WorldSnapshot
    let style: VisualStyle
    let room: CastleRoom
    let roomTitle: String
    let fieldOfView: Double
    @ObservedObject var walk: WalkModeState

    func makeNSView(context: Context) -> WalkCastleInteriorSceneView {
        let view = WalkCastleInteriorSceneView()
        view.allowsCameraControl = false
        view.isPlaying = true
        view.antialiasingMode = .multisampling4X
        view.onNavigate = { walk.navigateCastle(to: $0) }
        view.apply(snapshot: snapshot, style: style, room: room, roomTitle: roomTitle,
                   commandVersion: walk.commandVersion,
                   command: walk.command, fieldOfView: fieldOfView)
        return view
    }

    func updateNSView(_ view: WalkCastleInteriorSceneView, context: Context) {
        view.onNavigate = { walk.navigateCastle(to: $0) }
        view.apply(snapshot: snapshot, style: style, room: room, roomTitle: roomTitle,
                   commandVersion: walk.commandVersion,
                   command: walk.command, fieldOfView: fieldOfView)
    }
}

final class WalkCastleInteriorSceneView: SCNView {
    var onNavigate: ((CastleRoom) -> Void)?

    private var sceneKey = ""
    private var currentRoom: CastleRoom?
    private var lastCommandVersion = -1
    private var position = SCNVector3(0, 1.58, 2.45)
    private var yaw: CGFloat = 0
    private var obstacles: [WalkInteriorBounds] = []
    private var mouseStart: NSPoint?
    private var dragged = false

    func apply(snapshot: WorldSnapshot, style: VisualStyle, room: CastleRoom, roomTitle: String,
               commandVersion: Int, command: WalkModeState.Direction, fieldOfView: Double) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let key = room.rawValue + roomTitle + style.rawValue +
            ((try? encoder.encode(snapshot).base64EncodedString()) ?? "")

        if key != sceneKey {
            let sameRoom = currentRoom == room
            let previousPosition = pointOfView?.position
            let previousYaw = yaw
            let newScene = CastleInteriorBuilder(
                snapshot: snapshot, style: style, room: room,
                roomTitle: roomTitle
            ).build()
            obstacles = WalkInteriorBounds.obstacles(in: newScene.rootNode)
            let camera = newScene.rootNode.childNode(withName: "mapCamera", recursively: false)
            guard let camera else { return }
            camera.camera?.usesOrthographicProjection = false
            camera.camera?.fieldOfView = 68
            camera.camera?.zNear = 0.03
            camera.camera?.zFar = 100

            if sameRoom, let previousPosition {
                position = previousPosition
                yaw = previousYaw
            } else {
                // This is the transient visitor camera, not a resident position.
                position = SCNVector3(0, 1.58, 2.45)
                yaw = 0
            }
            camera.position = position
            camera.eulerAngles = SCNVector3(0, yaw, 0)
            scene = newScene
            pointOfView = camera
            sceneKey = key
            currentRoom = room
            lastCommandVersion = commandVersion
            window?.makeFirstResponder(self)
        }

        pointOfView?.camera?.fieldOfView = CGFloat(min(85, max(35, fieldOfView)))
        guard commandVersion != lastCommandVersion else { return }
        lastCommandVersion = commandVersion
        step(command)
        window?.makeFirstResponder(self)
    }

    private func step(_ direction: WalkModeState.Direction) {
        switch direction {
        case .left:
            yaw += .pi / 24
        case .right:
            yaw -= .pi / 24
        case .forward, .backward:
            // The camera is transient and deliberately constrained to the
            // rendered room shell. Actual resident locations are never moved.
            let distance: CGFloat = direction == .forward ? 0.18 : -0.18
            let x = position.x - sin(yaw) * distance
            let z = position.z - cos(yaw) * distance
            if x >= -5.35 && x <= 5.35 && z >= -3.35 && z <= 3.35 &&
                !obstacles.contains(where: { $0.contains(x: x, z: z, radius: 0.14) }) {
                position.x = x
                position.z = z
            }
        }
        applyCamera()
    }

    private func applyCamera() {
        guard let camera = pointOfView else { return }
        camera.position = position
        camera.eulerAngles = SCNVector3(0, yaw, 0)
    }

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        guard event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            .isDisjoint(with: [.command, .control, .option]) else {
            super.keyDown(with: event)
            return
        }
        let direction: WalkModeState.Direction?
        switch event.keyCode {
        case 123: direction = .left
        case 124: direction = .right
        case 125: direction = .backward
        case 126: direction = .forward
        default: direction = nil
        }
        guard let direction else {
            super.keyDown(with: event)
            return
        }
        step(direction)
    }

    override func mouseDown(with event: NSEvent) {
        mouseStart = convert(event.locationInWindow, from: nil)
        dragged = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let mouseStart else { return }
        let point = convert(event.locationInWindow, from: nil)
        if hypot(point.x - mouseStart.x, point.y - mouseStart.y) > 3 { dragged = true }
    }

    override func mouseUp(with event: NSEvent) {
        defer { mouseStart = nil }
        guard !dragged else { return }
        let point = convert(event.locationInWindow, from: nil)
        // Only the foremost surface may activate a portal. A wall, furniture,
        // or other foreground geometry must not select a door behind it.
        guard let hit = hitTest(point, options: [.searchMode: SCNHitTestSearchMode.closest.rawValue]).first else { return }
        var node: SCNNode? = hit.node
        while let current = node {
            if let name = current.name, name.hasPrefix("select:"),
               let target = CastleRoom(rawValue: String(name.dropFirst("select:".count))),
               let room = currentRoom,
               CastleRooms.links(room).contains(where: { $0.target == target }) {
                onNavigate?(target)
                return
            }
            node = current.parent
        }
    }
}

private struct WalkInteriorBounds {
    let minX: CGFloat
    let maxX: CGFloat
    let minZ: CGFloat
    let maxZ: CGFloat

    func contains(x: CGFloat, z: CGFloat, radius: CGFloat) -> Bool {
        x >= minX - radius && x <= maxX + radius &&
        z >= minZ - radius && z <= maxZ + radius
    }

    static func obstacles(in root: SCNNode) -> [Self] {
        var result: [Self] = []
        func visit(_ node: SCNNode) {
            if node.geometry != nil, !(node.geometry is SCNText),
               let bounds = node.geometry?.boundingBox {
                let name = node.name ?? ""
                if !name.hasPrefix("select:"), name != "mapCamera" {
                    let corners = [bounds.min.x, bounds.max.x].flatMap { x in
                        [bounds.min.y, bounds.max.y].flatMap { y in
                            [bounds.min.z, bounds.max.z].map { z in
                                node.convertPosition(SCNVector3(x, y, z), to: root)
                            }
                        }
                    }
                    if let minX = corners.map(\.x).min(), let maxX = corners.map(\.x).max(),
                       let minY = corners.map(\.y).min(), let maxY = corners.map(\.y).max(),
                       let minZ = corners.map(\.z).min(), let maxZ = corners.map(\.z).max(),
                       maxY > 0.4, minY < 1.75,
                       !(maxX - minX > 8 && maxZ - minZ > 6) {
                        result.append(Self(minX: minX, maxX: maxX, minZ: minZ, maxZ: maxZ))
                    }
                }
            }
            for child in node.childNodes { visit(child) }
        }
        visit(root)
        return result
    }
}

/// Shows real snapshot occupancy without assigning workers to a castle room.
struct WalkCastleOccupants: View {
    let snapshot: WorldSnapshot
    let room: CastleRoom
    let dutch: Bool
    let selectResident: (ID) -> Void

    private var workersInsideCastle: [WorkerView] {
        snapshot.workers
            .filter { $0.insideBuildingID == snapshot.castle.id && $0.position == nil && !$0.isDead }
            .sorted { $0.id < $1.id }
    }

    private var queenIsHere: Bool {
        snapshot.castle.queenPosition == nil &&
        (snapshot.castle.queenTargetBuildingID == nil ||
         snapshot.castle.queenTargetBuildingID == snapshot.castle.id) &&
        snapshot.castle.queenRoom == room
    }

    private var jesterIsHere: Bool {
        snapshot.castle.jester?.room == room
    }

    private func text(_ nl: String, _ en: String) -> String { dutch ? nl : en }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(text("Inwoners binnen", "Residents inside"))
                .font(.headline)
            if workersInsideCastle.isEmpty && !queenIsHere && !jesterIsHere {
                Text(text("Niemand aanwezig volgens de huidige momentopname.",
                          "No occupants in the current snapshot."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if queenIsHere {
                Label(snapshot.queen.name + " · " + text("in deze kamer", "in this room"),
                      systemImage: "crown.fill")
                    .font(.caption)
            }
            if jesterIsHere {
                Label(text("Hofnar · in deze kamer", "Court jester · in this room"),
                      systemImage: "theatermasks.fill")
                    .font(.caption)
            }
            if !workersInsideCastle.isEmpty {
                Text(text("Kamer onbekend in snapshot", "Room not provided by snapshot"))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                ForEach(workersInsideCastle) { worker in
                    Button {
                        selectResident(worker.id)
                    } label: {
                        HStack(spacing: 6) {
                            Text(worker.name).bold()
                            Text(worker.activityText).foregroundStyle(.secondary)
                        }
                        .font(.caption)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(worker.name), \(worker.activityText)")
                }
            }
        }
        .padding(10)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
        .frame(maxWidth: 250, alignment: .leading)
    }
}

struct WalkCastleRoomNavigation: View {
    let room: CastleRoom
    let dutch: Bool
    let navigate: (CastleRoom) -> Void
    @EnvironmentObject private var preferences: Preferences

    private func text(_ nl: String, _ en: String) -> String { dutch ? nl : en }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(preferences.text(CastleRooms.title(room))).font(.headline)
            Text(text("Deuren en trappen", "Doors and stairs"))
                .font(.caption)
                .foregroundStyle(.secondary)
            ForEach(CastleRooms.links(room), id: \.target) { link in
                Button {
                    navigate(link.target)
                } label: {
                    Label(
                        "\(text(link.stair ? "Trap" : "Deur", link.stair ? "Stairs" : "Door")) · \(preferences.text(CastleRooms.title(link.target)))",
                        systemImage: link.stair ? "stairs" : "door.left.hand.open"
                    )
                }
                .buttonStyle(.plain)
                .font(.caption)
            }
        }
        .padding(10)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
        .frame(maxWidth: 230, alignment: .leading)
    }
}

struct WalkCastleInteriorLayer: View {
    let snapshot: WorldSnapshot
    let style: VisualStyle
    let room: CastleRoom
    let fieldOfView: Double
    @ObservedObject var walk: WalkModeState
    let dutch: Bool
    let selectResident: (ID) -> Void
    @EnvironmentObject private var preferences: Preferences

    var body: some View {
        ZStack(alignment: .topLeading) {
            WalkCastleInteriorScene(snapshot: snapshot, style: style, room: room,
                                    roomTitle: preferences.text(CastleRooms.title(room)),
                                    fieldOfView: fieldOfView, walk: walk)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            HStack(alignment: .top) {
                WalkCastleOccupants(snapshot: snapshot, room: room, dutch: dutch,
                                    selectResident: selectResident)
                Spacer(minLength: 12)
                WalkCastleRoomNavigation(room: room, dutch: dutch,
                                         navigate: { walk.navigateCastle(to: $0) })
            }
            .padding(12)
        }
    }
}
