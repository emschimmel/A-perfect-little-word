import AppKit
import SceneKit
import SwiftUI
import GameCore

/// Walk presentation of the castle's decided room graph. Room identity,
/// queen/jester room and worker occupancy come only from the current snapshot.
struct WalkCastleInteriorScene: NSViewRepresentable {
    let snapshot: WorldSnapshot
    let style: VisualStyle
    let room: CastleRoom
    let showingStable: Bool
    let showingCourtyard: Bool
    let roomTitle: String
    let language: Preferences.Language
    let fieldOfView: Double
    @ObservedObject var walk: WalkModeState
    @EnvironmentObject private var preferences: Preferences
    var inputEnabled = true
    var openBridge: () -> Void = {}
    var leaveCastle: () -> Void = {}
    var enterCarriage: (SCNVector3) -> Void = { _ in }
    var navigatePlace: (CastlePlace) -> Void

    func makeNSView(context: Context) -> WalkCastleInteriorSceneView {
        let view = WalkCastleInteriorSceneView()
        view.allowsCameraControl = false
        view.isPlaying = true
        view.antialiasingMode = .multisampling4X
        view.onNavigate = navigatePlace
        view.onOpenBridge = openBridge
        view.onLeaveCastle = leaveCastle
        view.onEnterCarriage = enterCarriage
        if showingCourtyard { view.carriageReturnPosition = walk.takeCarriageCourtyardReturn() }
        view.walkPerspective = walk.effectivePerspective
        view.visitorLook = walk.avatarLook
        view.visitorAppearance = preferences.walkInteractionAppearance
        view.audio = preferences.audio
        view.apply(snapshot: snapshot, style: style, room: room, showingStable: showingStable,
                   showingCourtyard: showingCourtyard, roomTitle: roomTitle, language: language,
                   commandVersion: walk.commandVersion,
                   command: walk.command, jumpVersion: walk.jumpVersion,
                   fieldOfView: fieldOfView, inputEnabled: inputEnabled,
                   inputFocusVersion: walk.inputFocusVersion)
        return view
    }

    func updateNSView(_ view: WalkCastleInteriorSceneView, context: Context) {
        view.onNavigate = navigatePlace
        view.onOpenBridge = openBridge
        view.onLeaveCastle = leaveCastle
        view.onEnterCarriage = enterCarriage
        view.walkPerspective = walk.effectivePerspective
        view.visitorLook = walk.avatarLook
        view.visitorAppearance = preferences.walkInteractionAppearance
        view.audio = preferences.audio
        view.apply(snapshot: snapshot, style: style, room: room, showingStable: showingStable,
                   showingCourtyard: showingCourtyard, roomTitle: roomTitle, language: language,
                   commandVersion: walk.commandVersion,
                   command: walk.command, jumpVersion: walk.jumpVersion,
                   fieldOfView: fieldOfView, inputEnabled: inputEnabled,
                   inputFocusVersion: walk.inputFocusVersion)
    }

    static func dismantleNSView(_ view: WalkCastleInteriorSceneView, coordinator: ()) {
        view.cleanupTransientInput()
    }
}

final class WalkCastleInteriorSceneView: SCNView {
    var onNavigate: ((CastlePlace) -> Void)?
    var onOpenBridge: (() -> Void)?
    var onLeaveCastle: (() -> Void)?
    var onEnterCarriage: ((SCNVector3) -> Void)?
    var carriageReturnPosition: SCNVector3?
    var walkPerspective: WalkPerspective = .firstPerson
    var visitorLook = WalkAvatar.Look(hair: Palette.color("#573b2c"), longHair: false)
    var visitorAppearance = WalkInteractionAppearance(skin: Palette.color("#c98e65"), clothes: Palette.color("#66819e"))
    var audio: GameAudio?
    private let interiorCamera = WalkInteriorCamera()
    private let stablePetting = WalkStablePetting()

    private var sceneFingerprint: WalkSceneFingerprint?
    private var currentPlace: CastlePlace?
    private var lastCommandVersion = -1
    private var lastInputFocusVersion: Int?
    private let jumpAnimator = WalkJumpAnimator()
    private var currentJumpVersion = 0
    private var position = SCNVector3(0, 1.58, 0.65)
    private var yaw: CGFloat = 0
    private var pitch: CGFloat = 0
    private var obstacles: [WalkInteriorBounds] = []
    private var inputEnabled = true
    private var seat: WalkSeat?
    private var carriageIsParked = false
    private let heldKeys = WalkHeldKeys()
    private var lookDrag = WalkInteriorLookDrag()

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        WalkInputFocus.afterAttachment(self) { $0.inputEnabled && $0.scene != nil }
    }

    func apply(snapshot: WorldSnapshot, style: VisualStyle, room: CastleRoom, showingStable: Bool = false,
               showingCourtyard: Bool = false, roomTitle: String, language: Preferences.Language = .en,
               commandVersion: Int, command: WalkModeState.Direction, jumpVersion: Int, fieldOfView: Double,
               inputEnabled: Bool, inputFocusVersion: Int = 0) {
        currentJumpVersion = jumpVersion
        carriageIsParked = WalkCarriageRideState.isParked(snapshot.castle)
        let canWalk = inputEnabled && !snapshot.isGameOver
        let restoreFocus = canWalk && !self.inputEnabled
        let focusRequested = lastInputFocusVersion.map { $0 != inputFocusVersion } ?? false
        lastInputFocusVersion = inputFocusVersion
        self.inputEnabled = canWalk
        if !canWalk { heldKeys.stop(); lookDrag.cancel(); stablePetting.stop() }
        let place: CastlePlace = showingStable ? .stable : (showingCourtyard ? .courtyard : .room(room))
        let fingerprint = WalkSceneFingerprint.castle(
            snapshot: snapshot, place: place.key, title: roomTitle + "\u{0}" + language.rawValue, style: style)

        if fingerprint != sceneFingerprint {
            stablePetting.stop()
            let firstScene = sceneFingerprint == nil
            let newScene = CastleInteriorBuilder(
                snapshot: snapshot, style: style, room: room,
                roomTitle: roomTitle, language: language,
                showingStable: showingStable, showingCourtyard: showingCourtyard,
                isWalkMode: true
            ).build()
            if let seat, (currentPlace != place || seat.node(in: newScene.rootNode) == nil ||
                          seat.occupied(in: newScene.rootNode)) {
                standUp()
            }
            let previousYaw = yaw
            for link in CastleRooms.links(place) where link.stair {
                guard let portal = newScene.rootNode.childNode(withName: "select:\(link.target.key)",
                                                               recursively: false) else { continue }
                WalkInteriorPortalAccess.addClickTarget(to: portal, name: "select:\(link.target.key)",
                    position: SCNVector3(0, 1.1, 0.95), width: 1.25, height: 2.2)
            }
            if place == .courtyard,
               let gate = newScene.rootNode.childNode(withName: "castleCourtyardExit", recursively: false) {
                WalkInteriorPortalAccess.addClickTarget(to: gate, name: "select:castleCourtyardExit",
                    position: SCNVector3(0, 1.4, 0.22), width: 2.8, height: 2.7)
            }
            obstacles = WalkInteriorBounds.obstacles(in: newScene.rootNode)
            if place == .courtyard {
                addBridgeLever(to: newScene.rootNode)
            }
            guard let newCamera = newScene.rootNode.childNode(withName: "mapCamera", recursively: false) else { return }
            let camera = pointOfView ?? newCamera
            camera.camera?.usesOrthographicProjection = false
            camera.camera?.fieldOfView = CGFloat(min(85, max(35, fieldOfView)))
            camera.camera?.zNear = 0.03
            camera.camera?.zFar = 100

            if let previousPlace = currentPlace, previousPlace != place,
               let arrival = CastleRooms.portalAnchor(from: place, to: previousPlace) {
                // A linked room has its own wall and coordinates. Enter at the
                // matching doorway, not at the old room's unrelated position.
                position = arrival.arrival
                yaw = arrival.arrivalYaw
                pitch = 0
            } else if !firstScene {
                // Snapshot refreshes within the same room retain the visitor.
                yaw = previousYaw
            } else {
                position = place == .courtyard ? (carriageReturnPosition ?? SCNVector3(0, 1.58, -2.95)) :
                    (place == .room(.balcony) ? SCNVector3(0, 1.58, 0.7) : SCNVector3(0, 1.58, 2.45))
                carriageReturnPosition = nil
                yaw = place == .courtyard ? .pi : 0
                pitch = 0
            }
            // A room change or snapshot refresh can put furniture or a person
            // at the retained position. Move only if the new scene blocks it.
            if obstacles.contains(where: { $0.contains(x: position.x, z: position.z, radius: 0.14) }),
               let open = nearestOpenPosition(to: position) {
                position = open
            }
            SCNTransaction.begin()
            SCNTransaction.disableActions = true
            let root: SCNNode
            if let currentScene = scene, camera !== newCamera {
                root = currentScene.rootNode
                for child in root.childNodes where child !== camera {
                    child.removeFromParentNode()
                }
                for child in newScene.rootNode.childNodes where child !== newCamera {
                    root.addChildNode(child)
                }
                currentScene.background.contents = newScene.background.contents
            } else {
                root = newScene.rootNode
            }
            let eye = seat?.eye(in: root) ?? SCNVector3(position.x, position.y + jumpAnimator.offset, position.z)
            interiorCamera.apply(camera: camera, root: root, eye: eye, yaw: yaw, pitch: pitch,
                                 perspective: walkPerspective, appearance: visitorAppearance, look: visitorLook,
                                 forceFirstPerson: seat != nil)
            if scene == nil || camera === newCamera {
                scene = newScene
                pointOfView = camera
            }
            SCNTransaction.commit()
            sceneFingerprint = fingerprint
            currentPlace = place
            if firstScene {
                lastCommandVersion = commandVersion
                if canWalk { window?.makeFirstResponder(self) }
            }
        }

        scene?.isPaused = snapshot.isPaused || snapshot.isGameOver
        scene?.rootNode.enumerateChildNodes { node, _ in
            guard node.name == "staff:\(StaffRole.chef.rawValue)" else { return }
            node.childNode(withName: "arm:1", recursively: false)?
                .action(forKey: "chefStir")?.speed = CGFloat(snapshot.speed)
            node.childNode(withName: "arm:-1", recursively: false)?
                .action(forKey: "chefWork")?.speed = CGFloat(snapshot.speed)
        }
        jumpAnimator.update(
            version: jumpVersion,
            inputEnabled: canWalk,
            canJump: canWalk && !stablePetting.isActive && seat == nil,
            onFrame: { [weak self] in self?.applyCamera() }
        )
        if restoreFocus || (focusRequested && canWalk) { window?.makeFirstResponder(self) }
        pointOfView?.camera?.fieldOfView = CGFloat(min(85, max(35, fieldOfView)))
        applyCamera()
        guard commandVersion != lastCommandVersion else { return }
        lastCommandVersion = commandVersion
        if canWalk {
            step(command, elapsedSeconds: WalkMovement.commandDuration)
            window?.makeFirstResponder(self)
        }
    }

    private func nearestOpenPosition(to desired: SCNVector3) -> SCNVector3? {
        var best: SCNVector3?
        var bestDistance = CGFloat.infinity
        for x in -26...26 {
            for z in -16...16 {
                let point = SCNVector3(CGFloat(x) * 0.2, desired.y, CGFloat(z) * 0.2)
                let distance = hypot(point.x - desired.x, point.z - desired.z)
                if distance < bestDistance &&
                    !obstacles.contains(where: { $0.contains(x: point.x, z: point.z, radius: 0.14) }) {
                    best = point
                    bestDistance = distance
                }
            }
        }
        return best
    }

    private func step(_ direction: WalkModeState.Direction, elapsedSeconds: TimeInterval) {
        guard inputEnabled, !stablePetting.isActive, seat == nil else { return }
        switch direction {
        case .left:
            yaw += .pi / 24
        case .right:
            yaw -= .pi / 24
        case .forward, .backward:
            // The camera is transient and deliberately constrained to the
            // rendered room shell. Actual resident locations are never moved.
            let oldPosition = position
            for point in WalkMovement.positions(fromX: position.x, fromZ: position.z, yaw: yaw,
                                                direction: direction, elapsedSeconds: elapsedSeconds,
                                                indoors: currentPlace != .courtyard && currentPlace != .room(.balcony)) {
                guard point.x >= -5.35 && point.x <= 5.35 &&
                      point.z >= -3.35 && point.z <= 3.35 &&
                      !obstacles.contains(where: { $0.contains(x: point.x, z: point.z, radius: 0.14) }) else {
                    break
                }
                position.x = point.x
                position.z = point.z
            }
            if oldPosition.x != position.x || oldPosition.z != position.z {
                interiorCamera.animateMovement(isPaused: scene?.isPaused == true)
            }
        }
        applyCamera()
    }

    private func applyCamera() {
        guard let camera = pointOfView, let root = scene?.rootNode else { return }
        let eye = seat?.eye(in: root) ?? SCNVector3(position.x, position.y + jumpAnimator.offset, position.z)
        interiorCamera.apply(camera: camera, root: root, eye: eye, yaw: yaw, pitch: pitch,
                             perspective: walkPerspective, appearance: visitorAppearance, look: visitorLook,
                             forceFirstPerson: seat != nil)
    }

    private func standUp() {
        guard let seat else { return }
        yaw = seat.previousYaw
        pitch = seat.previousPitch
        self.seat = nil
    }

    private func leaveSeat() {
        standUp()
        if obstacles.contains(where: { $0.contains(x: position.x, z: position.z, radius: 0.14) }),
           let open = nearestOpenPosition(to: position) { position = open }
        applyCamera()
    }

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        if inputEnabled, event.keyCode == 49, seat != nil {
            if !event.isARepeat { leaveSeat() }
            return
        }
        guard inputEnabled, !stablePetting.isActive, event.modifierFlags.intersection(.deviceIndependentFlagsMask)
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
        guard inputEnabled, !stablePetting.isActive else { return }
        lookDrag.begin(at: convert(event.locationInWindow, from: nil))
    }

    override func mouseDragged(with event: NSEvent) {
        guard inputEnabled, !stablePetting.isActive, seat == nil else { return }
        let rotation = lookDrag.move(to: convert(event.locationInWindow, from: nil))
        yaw -= rotation.yaw
        pitch = min(1.45, max(-1.45, pitch + rotation.pitch))
        applyCamera()
    }

    override func mouseUp(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard inputEnabled, !stablePetting.isActive else { lookDrag.cancel(); return }
        let result = lookDrag.end(at: point)
        yaw -= result.rotation.yaw
        pitch = min(1.45, max(-1.45, pitch + result.rotation.pitch))
        if result.rotation.yaw != 0 || result.rotation.pitch != 0 { applyCamera() }
        guard result.isClick else { return }
        if seat != nil {
            leaveSeat()
            return
        }
        // Only the foremost surface may activate a portal. A wall, furniture,
        // or other foreground geometry must not select a door behind it.
        guard let hit = interiorCamera.withoutAvatar({
            hitTest(point, options: [.searchMode: SCNHitTestSearchMode.closest.rawValue]).first
        }) else { return }
        if let root = scene?.rootNode,
           let (target, facing) = WalkSeating.select(hit: hit, root: root, visitor: position,
                                                      yaw: yaw, pitch: pitch, obstacles: obstacles) {
            heldKeys.stop()
            jumpAnimator.update(version: currentJumpVersion, inputEnabled: false, canJump: false) {}
            seat = target
            yaw = facing
            pitch = 0
            applyCamera()
            return
        }
        var node: SCNNode? = hit.node
        while let current = node {
            if currentPlace == .courtyard, current.name == "courtyardCarriage" {
                guard carriageIsParked, let root = scene?.rootNode else { return }
                let point = root.convertPosition(hit.worldCoordinates, from: nil)
                guard hypot(point.x - position.x, point.z - position.z) <= 1.6 else { return }
                heldKeys.stop()
                onEnterCarriage?(position)
                return
            }
            if currentPlace == .stable, current.name?.hasPrefix("stableHorse:") == true,
               let root = scene?.rootNode, let camera = pointOfView {
                let target = root.convertPosition(hit.worldCoordinates, from: nil)
                guard hypot(target.x - position.x, target.z - position.z) <= 2.4 else { return }
                heldKeys.stop()
                stablePetting.begin(horse: current, camera: camera,
                                    arm: interiorCamera.armForInteraction(),
                                    appearance: visitorAppearance) { [weak self] in
                    self?.applyCamera()
                }
                audio?.play(.horse)
                return
            }
            if current.name == "bridgeLever:interior", currentPlace == .courtyard {
                onOpenBridge?()
                return
            }
            if current.name == "castleCourtyardExit", currentPlace == .courtyard,
               let root = scene?.rootNode,
               WalkInteriorPortalAccess.permits(
                    visitor: position,
                    hit: root.convertPosition(hit.worldCoordinates, from: nil)) {
                onLeaveCastle?()
                return
            }
            if let name = current.name, name.hasPrefix("select:"),
               let target = CastlePlace(key: String(name.dropFirst("select:".count))),
               let place = currentPlace,
               CastleRooms.links(place).contains(where: { $0.target == target }),
               let root = scene?.rootNode,
               WalkInteriorPortalAccess.permits(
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

    func cleanupTransientInput() {
        inputEnabled = false
        stablePetting.stop()
        heldKeys.stop()
        lookDrag.cancel()
        jumpAnimator.update(version: 0, inputEnabled: false, canJump: false) {}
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
    var node: SCNNode? = nil

    func contains(x: CGFloat, z: CGFloat, radius: CGFloat) -> Bool {
        x >= minX - radius && x <= maxX + radius &&
        z >= minZ - radius && z <= maxZ + radius
    }

    static func isWalkableStairNode(_ node: SCNNode) -> Bool {
        if node.name == "stair" || node.name == "stairWell" { return true }
        guard node.name == nil else { return false }
        var ancestor = node.parent
        while let current = ancestor {
            if current.name?.hasPrefix("select:floor:") == true { return true }
            ancestor = current.parent
        }
        return false
    }

    static func obstacles(in root: SCNNode) -> [Self] {
        var result: [Self] = []
        func visit(_ node: SCNNode) {
            if node.name == WalkAvatar.nodeName || WalkFoliage.isPassThrough(node) { return }
            if node.geometry != nil, !(node.geometry is SCNText),
               let bounds = node.geometry?.boundingBox {
                let name = node.name ?? ""
                if !name.hasPrefix("select:"), name != "mapCamera",
                   !isWalkableStairNode(node) {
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
                        result.append(Self(minX: minX, maxX: maxX, minZ: minZ, maxZ: maxZ, node: node))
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
    let language: Preferences.Language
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

    private func text(_ key: String) -> String {
        AppLocalization.string(key, language: language)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(text("Inwoners binnen"))
                .font(.headline)
            if workersInsideCastle.isEmpty && !queenIsHere && !jesterIsHere {
                Text(text("Niemand aanwezig volgens de huidige momentopname."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if queenIsHere {
                Label(snapshot.queen.name + " · " + text("in deze kamer"),
                      systemImage: "crown.fill")
                    .font(.caption)
            }
            if jesterIsHere {
                Label(text("Hofnar · in deze kamer"),
                      systemImage: "theatermasks.fill")
                    .font(.caption)
            }
            if CastleStaffPresentation.groomPlace(snapshot: snapshot) == .room(room) {
                Label(text("Paardenverzorger · illustratief"),
                      systemImage: "figure.equestrian.sports")
                    .font(.caption)
            }
            if !workersInsideCastle.isEmpty {
                Text(text("Kamer onbekend in snapshot"))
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

struct WalkCastleInteriorLayer: View {
    let snapshot: WorldSnapshot
    let style: VisualStyle
    let room: CastleRoom
    let fieldOfView: Double
    @ObservedObject var walk: WalkModeState
    let language: Preferences.Language
    let selectResident: (ID) -> Void
    var inputEnabled = true
    var openBridge: () -> Void = {}
    @EnvironmentObject private var preferences: Preferences
    @State private var carriageExitBlocked = false

    private var place: CastlePlace {
        walk.castlePlace ?? .room(room)
    }

    private func navigate(_ target: CastlePlace) {
        walk.navigateCastle(to: target)
    }

    private func leaveCastle() {
        guard snapshot.castle.bridge == .open else {
            walk.showNotice(AppLocalization.pair(
                "De ophaalbrug is niet helemaal open.",
                englishFallback: "The drawbridge is not fully open.", language: language))
            return
        }
        walk.leaveCastle()
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if walk.isRidingCarriage {
                WalkCarriageRideScene(snapshot: snapshot, style: style, language: language,
                                      visitorAppearance: preferences.walkInteractionAppearance,
                                      visitorLook: walk.avatarLook)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .overlay {
                        carriageExitPopup
                    }
            } else {
                WalkCastleInteriorScene(snapshot: snapshot, style: style, room: room,
                                        showingStable: place == .stable,
                                        showingCourtyard: place == .courtyard,
                                        roomTitle: preferences.text(CastleRooms.title(place, language: language)),
                                        language: language,
                                        fieldOfView: fieldOfView, walk: walk,
                                        inputEnabled: inputEnabled, openBridge: openBridge,
                                        leaveCastle: leaveCastle,
                                        enterCarriage: { enterCarriageIfParked(from: $0) },
                                        navigatePlace: navigate)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            HStack(alignment: .top) {
                if walk.isRidingCarriage {
                    EmptyView()
                } else if place == .stable, let stable = snapshot.castle.stable {
                    let locationKey = stable.keeper.location == .stable
                        ? "castle.stableKeeper.stable" : "castle.stableKeeper.staffQuarters"
                    let location = AppLocalization.string(locationKey, language: preferences.language)
                    Text(AppLocalization.format(
                        "castle.stable.summary", language: preferences.language,
                        stable.horses.count, location))
                        .font(.caption).padding(10)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                } else if place == .stable {
                    Text(AppLocalization.string("Stalgegevens ontbreken in deze oudere opslag.", language: language))
                        .font(.caption).padding(10)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                } else if place == .courtyard {
                    Text(AppLocalization.string("Binnenhof", language: language)).font(.headline)
                        .padding(10).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                } else {
                    WalkCastleOccupants(snapshot: snapshot, room: room, language: language,
                                        selectResident: selectResident)
                }
            }
            .padding(12)
        }
        .onAppear {
            if snapshot.isGameOver { walk.isActive = false }
        }
        .onChange(of: snapshot.isGameOver) { _, isGameOver in
            if isGameOver { walk.isActive = false }
        }
    }

    private var carriageExitPopup: some View {
        let moving = WalkCarriageRideState.isMoving(snapshot)
        let queenAboard = WalkCarriageRideState.queenIsAboard(snapshot.castle)
        let title = AppLocalization.pair(
            moving
                ? (queenAboard ? "Je rijdt mee met de koningin." : "De koets is onderweg.")
                : (queenAboard ? "De koningin reist met je mee." : "De koets staat stil."),
            englishFallback: moving
                ? (queenAboard ? "You are travelling with the queen." : "The carriage is travelling.")
                : (queenAboard ? "The queen is travelling with you." : "The carriage is stationary."),
            language: language)
        let detail = AppLocalization.pair(
            moving ? "Je kunt pas uitstappen op de begin- of eindbestemming. Pauzeren onderweg maakt uitstappen niet mogelijk."
                   : "Je kunt nu uitstappen.",
            englishFallback: moving ? "You can leave only at the starting point or destination. Pausing mid-journey does not allow you to leave."
                                    : "You can leave now.",
            language: language)
        return VStack(spacing: 10) {
            Text(AppLocalization.pair("In de koninklijke koets", englishFallback: "In the royal carriage",
                                      language: language))
                .font(.headline)
            Text(title).font(.subheadline)
            Text(detail).font(.caption).foregroundStyle(.secondary)
            if carriageExitBlocked {
                Text(AppLocalization.pair(
                    "Er is geen vrije plek naast de koets om uit te stappen.",
                    englishFallback: "There is no clear space beside the carriage.",
                    language: language))
                    .font(.caption).foregroundStyle(.red)
            }
            Button(AppLocalization.pair("Uitstappen", englishFallback: "Leave carriage",
                                        language: language)) {
                guard !WalkCarriageRideState.isMoving(snapshot),
                      snapshot.castle.carriagePosition != nil else { return }
                if WalkCarriageRideState.isParked(snapshot.castle) {
                    carriageExitBlocked = false
                    walk.leaveCarriage(at: nil)
                } else if let position = WalkCarriageRideState.exitPosition(snapshot: snapshot, style: style) {
                    carriageExitBlocked = false
                    walk.leaveCarriage(at: position)
                } else {
                    carriageExitBlocked = true
                }
            }
            .disabled(moving || snapshot.castle.carriagePosition == nil)
            .keyboardShortcut(.defaultAction)
        }
        .padding(18)
        .frame(width: 310)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
        .shadow(color: .black.opacity(0.25), radius: 18, y: 8)
        .accessibilityElement(children: .contain)
    }

    private func enterCarriageIfParked(from position: SCNVector3) {
        guard WalkCarriageRideState.isParked(snapshot.castle) else { return }
        carriageExitBlocked = false
        walk.enterCarriage(from: position)
    }
}
