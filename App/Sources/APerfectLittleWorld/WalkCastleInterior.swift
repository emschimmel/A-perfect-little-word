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
    let showingStable: Bool
    let showingCourtyard: Bool
    let roomTitle: String
    let fieldOfView: Double
    @ObservedObject var walk: WalkModeState
    var inputEnabled = true
    var openBridge: () -> Void = {}
    var navigatePlace: (CastlePlace) -> Void

    func makeNSView(context: Context) -> WalkCastleInteriorSceneView {
        let view = WalkCastleInteriorSceneView()
        view.allowsCameraControl = false
        view.isPlaying = true
        view.antialiasingMode = .multisampling4X
        view.onNavigate = navigatePlace
        view.onOpenBridge = openBridge
        view.apply(snapshot: snapshot, style: style, room: room, showingStable: showingStable,
                   showingCourtyard: showingCourtyard, roomTitle: roomTitle,
                   commandVersion: walk.commandVersion,
                   command: walk.command, jumpVersion: walk.jumpVersion,
                   fieldOfView: fieldOfView, inputEnabled: inputEnabled)
        return view
    }

    func updateNSView(_ view: WalkCastleInteriorSceneView, context: Context) {
        view.onNavigate = navigatePlace
        view.onOpenBridge = openBridge
        view.apply(snapshot: snapshot, style: style, room: room, showingStable: showingStable,
                   showingCourtyard: showingCourtyard, roomTitle: roomTitle,
                   commandVersion: walk.commandVersion,
                   command: walk.command, jumpVersion: walk.jumpVersion,
                   fieldOfView: fieldOfView, inputEnabled: inputEnabled)
    }
}

final class WalkCastleInteriorSceneView: SCNView {
    var onNavigate: ((CastlePlace) -> Void)?
    var onOpenBridge: (() -> Void)?

    private var sceneFingerprint: WalkSceneFingerprint?
    private var currentPlace: CastlePlace?
    private var lastCommandVersion = -1
    private let jumpAnimator = WalkJumpAnimator()
    private var position = SCNVector3(0, 1.58, 2.45)
    private var yaw: CGFloat = 0
    private var pitch: CGFloat = 0
    private var obstacles: [WalkInteriorBounds] = []
    private var inputEnabled = true
    private let heldKeys = WalkHeldKeys()
    private var lookDrag = WalkInteriorLookDrag()

    func apply(snapshot: WorldSnapshot, style: VisualStyle, room: CastleRoom, showingStable: Bool = false,
               showingCourtyard: Bool = false, roomTitle: String,
               commandVersion: Int, command: WalkModeState.Direction, jumpVersion: Int, fieldOfView: Double,
               inputEnabled: Bool) {
        let restoreFocus = inputEnabled && !self.inputEnabled
        self.inputEnabled = inputEnabled
        if !inputEnabled { heldKeys.stop(); lookDrag.cancel() }
        let place: CastlePlace = showingStable ? .stable : (showingCourtyard ? .courtyard : .room(room))
        let fingerprint = WalkSceneFingerprint.castle(
            snapshot: snapshot, place: place.key, title: roomTitle, style: style)

        if fingerprint != sceneFingerprint {
            let firstScene = sceneFingerprint == nil
            let sameRoom = currentPlace == place
            let previousPosition = pointOfView?.position
            let previousYaw = yaw
            let newScene = CastleInteriorBuilder(
                snapshot: snapshot, style: style, room: room,
                roomTitle: roomTitle, showingStable: showingStable, showingCourtyard: showingCourtyard
            ).build()
            obstacles = WalkInteriorBounds.obstacles(in: newScene.rootNode)
            if place == .room(.throneRoom) {
                addBridgeLever(to: newScene.rootNode)
            }
            let camera = newScene.rootNode.childNode(withName: "mapCamera", recursively: false)
            guard let camera else { return }
            camera.camera?.usesOrthographicProjection = false
            camera.camera?.fieldOfView = CGFloat(min(85, max(35, fieldOfView)))
            camera.camera?.zNear = 0.03
            camera.camera?.zFar = 100

            if sameRoom, let previousPosition {
                position = previousPosition
                position.y -= jumpAnimator.offset
                yaw = previousYaw
            } else {
                // This is the transient visitor camera, not a resident position.
                position = SCNVector3(0, 1.58, 2.45)
                yaw = 0
                pitch = 0
            }
            camera.position = position
            camera.eulerAngles = SCNVector3(pitch, yaw, 0)
            scene = newScene
            pointOfView = camera
            sceneFingerprint = fingerprint
            currentPlace = place
            if firstScene {
                lastCommandVersion = commandVersion
                if inputEnabled { window?.makeFirstResponder(self) }
            }
        }

        scene?.isPaused = snapshot.isPaused
        jumpAnimator.update(
            version: jumpVersion,
            inputEnabled: inputEnabled,
            canJump: inputEnabled,
            onFrame: { [weak self] in self?.applyCamera() }
        )
        if restoreFocus { window?.makeFirstResponder(self) }
        pointOfView?.camera?.fieldOfView = CGFloat(min(85, max(35, fieldOfView)))
        guard commandVersion != lastCommandVersion else { return }
        lastCommandVersion = commandVersion
        if inputEnabled {
            step(command, elapsedSeconds: WalkMovement.commandDuration)
            window?.makeFirstResponder(self)
        }
    }

    private func step(_ direction: WalkModeState.Direction, elapsedSeconds: TimeInterval) {
        guard inputEnabled else { return }
        switch direction {
        case .left:
            yaw += .pi / 24
        case .right:
            yaw -= .pi / 24
        case .forward, .backward:
            // The camera is transient and deliberately constrained to the
            // rendered room shell. Actual resident locations are never moved.
            for point in WalkMovement.positions(fromX: position.x, fromZ: position.z, yaw: yaw,
                                                direction: direction, elapsedSeconds: elapsedSeconds) {
                guard point.x >= -5.35 && point.x <= 5.35 &&
                      point.z >= -3.35 && point.z <= 3.35 &&
                      !obstacles.contains(where: { $0.contains(x: point.x, z: point.z, radius: 0.14) }) else {
                    break
                }
                position.x = point.x
                position.z = point.z
            }
        }
        applyCamera()
    }

    private func applyCamera() {
        guard let camera = pointOfView else { return }
        camera.position = SCNVector3(position.x, position.y + jumpAnimator.offset, position.z)
        camera.eulerAngles = SCNVector3(pitch, yaw, 0)
    }

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        guard inputEnabled, event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            .isDisjoint(with: [.command, .control, .option]) else {
            super.keyDown(with: event)
            return
        }
        guard WalkModeState.Direction.key(event.keyCode) != nil else {
            super.keyDown(with: event)
            return
        }
        heldKeys.down(event.keyCode) { [weak self] direction, elapsed in
            self?.step(direction, elapsedSeconds: elapsed)
        }
    }

    override func keyUp(with event: NSEvent) {
        if WalkModeState.Direction.key(event.keyCode) != nil { heldKeys.up(event.keyCode) }
        else { super.keyUp(with: event) }
    }

    override func resignFirstResponder() -> Bool {
        heldKeys.stop()
        return super.resignFirstResponder()
    }

    override func mouseDown(with event: NSEvent) {
        guard inputEnabled else { return }
        lookDrag.begin(at: convert(event.locationInWindow, from: nil))
    }

    override func mouseDragged(with event: NSEvent) {
        guard inputEnabled else { return }
        let rotation = lookDrag.move(to: convert(event.locationInWindow, from: nil))
        yaw -= rotation.yaw
        pitch = min(1.45, max(-1.45, pitch + rotation.pitch))
        applyCamera()
    }

    override func mouseUp(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard inputEnabled else { lookDrag.cancel(); return }
        let result = lookDrag.end(at: point)
        yaw -= result.rotation.yaw
        pitch = min(1.45, max(-1.45, pitch + result.rotation.pitch))
        if result.rotation.yaw != 0 || result.rotation.pitch != 0 { applyCamera() }
        guard result.isClick else { return }
        // Only the foremost surface may activate a portal. A wall, furniture,
        // or other foreground geometry must not select a door behind it.
        guard let hit = hitTest(point, options: [.searchMode: SCNHitTestSearchMode.closest.rawValue]).first else { return }
        var node: SCNNode? = hit.node
        while let current = node {
            if current.name == "bridgeLever:interior", currentPlace == .room(.throneRoom) {
                onOpenBridge?()
                return
            }
            if let name = current.name, name.hasPrefix("select:"),
               let target = CastlePlace(key: String(name.dropFirst("select:".count))),
               let place = currentPlace,
               CastleRooms.links(place).contains(where: { $0.target == target }),
               let root = scene?.rootNode,
               WalkCastlePortalAccess.permits(
                    visitor: position,
                    hit: root.convertPosition(hit.worldCoordinates, from: nil)) {
                onNavigate?(target)
                return
            }
            node = current.parent
        }
    }

    private func addBridgeLever(to root: SCNNode) {
        let lever = SCNNode()
        lever.name = "bridgeLever:interior"
        lever.position = SCNVector3(2, 1.45, -3.65)
        root.addChildNode(lever)

        let plate = SCNNode(geometry: SCNBox(width: 0.48, height: 0.65, length: 0.08, chamferRadius: 0.04))
        plate.geometry?.firstMaterial?.diffuse.contents = Palette.color("#b68942")
        lever.addChildNode(plate)
        let handle = SCNNode(geometry: SCNCylinder(radius: 0.055, height: 0.55))
        handle.geometry?.firstMaterial?.diffuse.contents = Palette.color("#4f5056")
        handle.position = SCNVector3(0, 0.12, 0.1)
        handle.eulerAngles.z = -0.35
        lever.addChildNode(handle)
        let knob = SCNNode(geometry: SCNSphere(radius: 0.11))
        knob.geometry?.firstMaterial?.diffuse.contents = Palette.color("#e8bf5a")
        knob.position = SCNVector3(0.095, 0.38, 0.1)
        lever.addChildNode(knob)
    }
}

/// Shared click threshold and look sensitivity for every walk interior.
struct WalkInteriorLookDrag {
    private var start: NSPoint?
    private var last: NSPoint?
    private var dragged = false

    mutating func begin(at point: NSPoint) {
        start = point
        last = point
        dragged = false
    }

    mutating func move(to point: NSPoint) -> (yaw: CGFloat, pitch: CGFloat) {
        guard let start, let last else { return (0, 0) }
        if !dragged && hypot(point.x - start.x, point.y - start.y) > 3 {
            dragged = true
            self.last = point
            return ((point.x - start.x) * 0.008, (point.y - start.y) * 0.008)
        }
        guard dragged else { return (0, 0) }
        self.last = point
        return ((point.x - last.x) * 0.008, (point.y - last.y) * 0.008)
    }

    mutating func end(at point: NSPoint) -> (rotation: (yaw: CGFloat, pitch: CGFloat), isClick: Bool) {
        guard start != nil else { return ((0, 0), false) }
        let rotation = move(to: point)
        let isClick = !dragged
        cancel()
        return (rotation, isClick)
    }

    mutating func cancel() {
        start = nil
        last = nil
        dragged = false
    }
}

struct WalkInteriorBounds {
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
            if CastleStaffPresentation.groomPlace(snapshot: snapshot) == .room(room) {
                Label(text("Paardenverzorger · illustratief", "Horse groom · illustrative"),
                      systemImage: "figure.equestrian.sports")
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
    let showingStable: Bool
    let showingCourtyard: Bool
    let dutch: Bool
    @EnvironmentObject private var preferences: Preferences

    private func text(_ nl: String, _ en: String) -> String { dutch ? nl : en }
    private var place: CastlePlace {
        if showingStable { return .stable }
        if showingCourtyard { return .courtyard }
        return .room(room)
    }
    private func title(_ place: CastlePlace) -> String {
        preferences.text(CastleRooms.title(place, dutch: dutch))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title(place)).font(.headline)
            Text(text("Loop naar een zichtbare deur of trap om verder te gaan.",
                      "Walk to a visible door or stairs to continue."))
                .font(.caption).foregroundStyle(.secondary)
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
    var inputEnabled = true
    var openBridge: () -> Void = {}
    @EnvironmentObject private var preferences: Preferences
    @State private var showingStable = false
    @State private var showingCourtyard = false

    private var place: CastlePlace {
        if showingStable { return .stable }
        if showingCourtyard { return .courtyard }
        return .room(room)
    }

    private func navigate(_ target: CastlePlace) {
        guard CastleRooms.links(place).contains(where: { $0.target == target }) else { return }
        switch target {
        case .stable: showingStable = true; showingCourtyard = false
        case .courtyard: showingStable = false; showingCourtyard = true
        case .room(let targetRoom):
            showingStable = false
            showingCourtyard = false
            walk.navigateCastle(to: targetRoom)
        }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            WalkCastleInteriorScene(snapshot: snapshot, style: style, room: room, showingStable: showingStable,
                                    showingCourtyard: showingCourtyard,
                                    roomTitle: preferences.text(CastleRooms.title(place, dutch: dutch)),
                                    fieldOfView: fieldOfView, walk: walk,
                                    inputEnabled: inputEnabled, openBridge: openBridge, navigatePlace: navigate)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            HStack(alignment: .top) {
                if showingStable, let stable = snapshot.castle.stable {
                    Text(dutch
                         ? "\(stable.horses.count) paarden · Paardenverzorger: \(stable.keeper.location == .stable ? "stal" : "personeelsruimte")"
                         : "\(stable.horses.count) horses · Horse groom: \(stable.keeper.location == .stable ? "stable" : "staff quarters")")
                        .font(.caption).padding(10)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                } else if showingStable {
                    Text(dutch ? "Stalgegevens ontbreken in deze oudere opslag."
                         : "Stable data is unavailable in this older save.")
                        .font(.caption).padding(10)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                } else if showingCourtyard {
                    Text(dutch ? "Binnenhof" : "Courtyard").font(.headline)
                        .padding(10).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                } else {
                    WalkCastleOccupants(snapshot: snapshot, room: room, dutch: dutch,
                                        selectResident: selectResident)
                }
                Spacer(minLength: 12)
                WalkCastleRoomNavigation(room: room, showingStable: showingStable, showingCourtyard: showingCourtyard,
                                         dutch: dutch)
            }
            .onChange(of: room) { _, _ in showingStable = false; showingCourtyard = false }
            .padding(12)
        }
    }
}
