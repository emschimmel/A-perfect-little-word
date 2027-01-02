import AppKit
import GameCore
import SceneKit
import SwiftUI

struct WalkMarketInterior: View {
    @ObservedObject var controller: EngineController
    @ObservedObject var walk: WalkModeState
    let snapshot: WorldSnapshot
    let remoteParticipantID: String?
    let remotePreview: LANMarketPreview?
    let refreshRemotePreview: () -> Void
    let clearRemotePreview: () -> Void
    let remoteBuy: (VisitorMarketOffer, Int, Int, FoodKind?, CraftedProductSubtype?,
                    @escaping () -> Bool) -> Result<Void, WalkCommerceFailure>
    let marketID: ID
    let style: VisualStyle
    @Binding var fieldOfView: Double
    let generation: Int
    let exitWalk: () -> Void
    var inputEnabled = true
    @State private var selectedStall: Int?

    private var remotePending: Bool {
        guard let remoteParticipantID else { return false }
        guard let requests = controller.pendingRemoteVisitorAcquisitions() else { return true }
        return requests.contains {
            guard $0.destinationID == remoteParticipantID,
                  case .purchase(let id, _, _, _, _, _, _, _, _) = $0.acquisition else { return false }
            return id == marketID
        }
    }

    var body: some View {
        ZStack {
            WalkMarketScene(snapshot: snapshot, marketID: marketID, style: style,
                            fieldOfView: fieldOfView, walk: walk, inputEnabled: inputEnabled && selectedStall == nil,
                            selectStall: { selectedStall = $0 }, leaveMarket: { walk.leaveMarket() })
                .overlay(alignment: .bottomLeading) {
                    WalkControls(walk: walk, language: controller.preferences.language,
                                 zoom: $fieldOfView, exit: exitWalk,
                                 leaveBuilding: walk.leaveMarket)
                        .padding(10)
                }
            if let stall = selectedStall {
                Color.black.opacity(0.25)
                    .contentShape(Rectangle())
                    .onTapGesture { selectedStall = nil }
                WalkMarketView(controller: controller, marketID: marketID, stall: stall,
                               expectedGeneration: generation,
                               currentMarketID: {
                                   guard walk.isActive, walk.marketID == marketID,
                                         selectedStall == stall else { return nil }
                                   return marketID
                               },
                               dismiss: { selectedStall = nil },
                               remoteSnapshot: remoteParticipantID == nil ? nil : snapshot,
                               remotePreview: remotePreview, remotePending: remotePending,
                               remoteBuy: remoteParticipantID == nil ? nil : remoteBuy)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .onChange(of: snapshot.buildings.contains(where: {
            $0.id == marketID && $0.type == .market
        })) { _, exists in
            if !exists { walk.leaveMarket() }
        }
        .task(id: remoteParticipantID) {
            guard remoteParticipantID != nil else { return }
            while !Task.isCancelled {
                refreshRemotePreview()
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
        .onDisappear(perform: clearRemotePreview)
    }
}

private struct WalkMarketScene: NSViewRepresentable {
    let snapshot: WorldSnapshot
    let marketID: ID
    let style: VisualStyle
    let fieldOfView: Double
    @ObservedObject var walk: WalkModeState
    let inputEnabled: Bool
    let selectStall: (Int) -> Void
    let leaveMarket: () -> Void
    @EnvironmentObject private var preferences: Preferences
    @Environment(\.lanInterior) private var lanInterior

    func makeNSView(context: Context) -> WalkMarketSceneView {
        let view = WalkMarketSceneView()
        view.isPlaying = true
        view.antialiasingMode = .multisampling4X
        updateNSView(view, context: context)
        return view
    }

    func updateNSView(_ view: WalkMarketSceneView, context: Context) {
        view.selectStall = selectStall
        view.leaveMarket = leaveMarket
        view.walkPerspective = walk.effectivePerspective
        view.visitorLook = walk.avatarLook
        view.visitorAppearance = preferences.walkInteractionAppearance
        view.apply(snapshot: snapshot, marketID: marketID, style: style,
                   fieldOfView: fieldOfView, commandVersion: walk.commandVersion,
                   jumpVersion: walk.jumpVersion,
                   command: walk.command, inputEnabled: inputEnabled,
                   inputFocusVersion: walk.inputFocusVersion)
        view.updateLANPresence(environment: lanInterior, marketID: marketID)
    }

    static func dismantleNSView(_ view: WalkMarketSceneView, coordinator: ()) {
        view.cleanupTransientInput()
    }
}

enum WalkMarketClickTarget: Equatable {
    case stall(Int)
    case exit

    static func resolve(_ hits: [SCNHitTestResult], root: SCNNode, visitor: SCNVector3) -> Self? {
        guard let hit = hits.first else { return nil }
        let point = root.convertPosition(hit.worldCoordinates, from: nil)
        let distance = hypot(point.x - visitor.x, point.z - visitor.z)
        var target: Self?
        var node: SCNNode? = hit.node
        while let current = node, current !== root {
            if let name = current.name {
                if name == "walkMarketExit", distance <= 1.6 {
                    target = .exit
                }
                let parts = name.split(separator: ":")
                if parts.count == 3, parts[0] == "stall",
                   let stall = Int(parts[1]), (0..<10).contains(stall), distance <= 2.0 {
                    target = .stall(stall)
                }
            }
            node = current.parent
        }
        return node === root ? target : nil
    }
}

enum WalkMarketExitThreshold {
    static func crossed(from: SCNVector3, to: SCNVector3) -> Bool {
        from.x < 6.7 && to.x >= 6.7 && abs(to.z) < 0.5
    }
}

private final class WalkMarketSceneView: SCNView {
    var selectStall: ((Int) -> Void)?
    var leaveMarket: (() -> Void)?
    var walkPerspective: WalkPerspective = .firstPerson
    var visitorLook = WalkAvatar.Look(hair: Palette.color("#573b2c"), longHair: false)
    var visitorAppearance = WalkInteractionAppearance(skin: Palette.color("#c98e65"), clothes: Palette.color("#66819e"))
    private let interiorCamera = WalkInteriorCamera()
    private let lanPresence = LANInteriorPresence()
    private var sceneFingerprint: WalkSceneFingerprint?
    private var position = SCNVector3(0, 1.58, 0)
    private var yaw: CGFloat = 0
    private var pitch: CGFloat = 0
    private var obstacles: [WalkInteriorBounds] = []
    private var lastCommandVersion = -1
    private var lastInputFocusVersion: Int?
    private let jumpAnimator = WalkJumpAnimator()
    private var inputEnabled = true
    private let heldKeys = WalkHeldKeys()
    private var lookDrag = WalkInteriorLookDrag()

    func updateLANPresence(environment: LANInteriorEnvironment?, marketID: ID) {
        lanPresence.update(root: scene?.rootNode, environment: environment,
                           place: .market(id: marketID)) { [weak self] in
            guard let self else { return nil }
            return (self.position, self.yaw, nil)
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        WalkInputFocus.afterAttachment(self) { $0.inputEnabled && $0.scene != nil }
    }

    func apply(snapshot: WorldSnapshot, marketID: ID, style: VisualStyle, fieldOfView: Double,
               commandVersion: Int, jumpVersion: Int, command: WalkModeState.Direction,
               inputEnabled: Bool, inputFocusVersion: Int = 0) {
        let enableFocus = inputEnabled && !self.inputEnabled
        let focusRequested = lastInputFocusVersion.map { $0 != inputFocusVersion } ?? false
        lastInputFocusVersion = inputFocusVersion
        self.inputEnabled = inputEnabled
        if !inputEnabled { heldKeys.stop(); lookDrag.cancel() }
        // Seller routes change as they travel, but the interior only depends on
        // whether each seller is present. Keep the original snapshot for building.
        var fingerprintSnapshot = snapshot
        let sellerIDs = Set(snapshot.markets.first { $0.buildingID == marketID }?.workerIDs ?? [])
        for index in fingerprintSnapshot.workers.indices where sellerIDs.contains(snapshot.workers[index].id) {
            let present = MarketInteriorPresentation.presentSeller(
                snapshot.workers[index].id, at: marketID, in: snapshot
            ) != nil
            fingerprintSnapshot.workers[index].position = nil
            fingerprintSnapshot.workers[index].destination = nil
            fingerprintSnapshot.workers[index].route = []
            fingerprintSnapshot.workers[index].insideBuildingID = present ? marketID : nil
        }
        let fingerprint = WalkSceneFingerprint.market(snapshot: fingerprintSnapshot, id: marketID, style: style)
        if fingerprint != sceneFingerprint {
            let firstScene = sceneFingerprint == nil
            let newScene = MarketInteriorBuilder(snapshot: snapshot, id: marketID, style: style).build()
            addBoundary(to: newScene.rootNode)
            guard let newCamera = newScene.rootNode.childNode(withName: "mapCamera", recursively: false) else { return }
            let camera = pointOfView ?? newCamera
            obstacles = WalkInteriorBounds.obstacles(in: newScene.rootNode)
            // The queen can occupy the market's initial visitor position, and
            // snapshot updates can add an obstacle at the current position.
            if obstacles.contains(where: { $0.contains(x: position.x, z: position.z, radius: 0.14) }),
               let open = nearestOpenPosition(to: position) {
                position = open
            }
            camera.camera?.usesOrthographicProjection = false
            camera.camera?.zNear = 0.03
            camera.camera?.zFar = 100
            camera.position = position
            camera.eulerAngles = SCNVector3(pitch, yaw, 0)
            camera.camera?.fieldOfView = CGFloat(min(85, max(35, fieldOfView)))
            SCNTransaction.begin()
            SCNTransaction.disableActions = true
            if let currentScene = scene, camera !== newCamera {
                for child in currentScene.rootNode.childNodes where child !== camera {
                    child.removeFromParentNode()
                }
                for child in newScene.rootNode.childNodes where child !== newCamera {
                    currentScene.rootNode.addChildNode(child)
                }
                currentScene.background.contents = newScene.background.contents
            } else {
                scene = newScene
                pointOfView = camera
            }
            SCNTransaction.commit()
            sceneFingerprint = fingerprint
            if firstScene {
                lastCommandVersion = commandVersion
                if inputEnabled { window?.makeFirstResponder(self) }
            }
        }
        SceneKitPresentationSupport.setPaused(snapshot.isPaused, on: scene)
        jumpAnimator.update(
            version: jumpVersion,
            inputEnabled: inputEnabled,
            canJump: inputEnabled,
            onFrame: { [weak self] in self?.applyCamera() }
        )
        if enableFocus || (focusRequested && inputEnabled) { window?.makeFirstResponder(self) }
        pointOfView?.camera?.fieldOfView = CGFloat(min(85, max(35, fieldOfView)))
        applyCamera()
        guard commandVersion != lastCommandVersion else { return }
        lastCommandVersion = commandVersion
        if inputEnabled {
            step(command, elapsedSeconds: WalkMovement.commandDuration)
            window?.makeFirstResponder(self)
        }
    }

    private func addBoundary(to root: SCNNode) {
        func shrub(x: CGFloat, z: CGFloat) {
            let node = SCNNode(geometry: SCNSphere(radius: 0.48))
            node.name = "marketHedge"
            node.position = SCNVector3(x, 0.65, z)
            node.scale = SCNVector3(1, 1.4, 1)
            node.geometry?.firstMaterial?.diffuse.contents = Palette.color("#527b45")
            root.addChildNode(node)
        }
        for i in -15...15 {
            let x = CGFloat(i) * 0.48
            shrub(x: x, z: -4.85)
            shrub(x: x, z: 4.85)
        }
        for i in -9...9 {
            let z = CGFloat(i) * 0.5
            shrub(x: -7.3, z: z)
            if abs(z) > 1.0 { shrub(x: 7.3, z: z) }
        }
        let gate = SCNNode()
        gate.name = "walkMarketExit"
        gate.position = SCNVector3(7.3, 0, 0)
        gate.eulerAngles.y = .pi / 2
        root.addChildNode(gate)
        func rail(width: CGFloat, height: CGFloat, length: CGFloat,
                  x: CGFloat, y: CGFloat, z: CGFloat) {
            let node = SCNNode(geometry: SCNBox(width: width, height: height, length: length, chamferRadius: 0.02))
            node.position = SCNVector3(x, y, z)
            node.geometry?.firstMaterial?.diffuse.contents = Palette.color("#9b7049")
            gate.addChildNode(node)
        }
        for x: CGFloat in [-0.72, 0.72] {
            rail(width: 0.12, height: 2, length: 0.12, x: x, y: 1, z: 0)
        }
        rail(width: 1.56, height: 0.12, length: 0.12, x: 0, y: 2, z: 0)
        rail(width: 0.1, height: 1.1, length: 1.35, x: -0.66, y: 0.58, z: -0.65)
    }

    private func step(_ direction: WalkModeState.Direction, elapsedSeconds: TimeInterval) {
        guard inputEnabled else { return }
        switch direction {
        case .left: yaw += .pi / 24
        case .right: yaw -= .pi / 24
        case .forward, .backward:
            let oldPosition = position
            for point in WalkMovement.positions(fromX: position.x, fromZ: position.z, yaw: yaw,
                                                direction: direction, elapsedSeconds: elapsedSeconds, indoors: true) {
                guard point.x >= -7.0 && point.x <= 7.0 &&
                      point.z >= -4.6 && point.z <= 4.6 &&
                      !obstacles.contains(where: { $0.contains(x: point.x, z: point.z, radius: 0.14) }) else {
                    break
                }
                if WalkMarketExitThreshold.crossed(from: position, to: point) {
                    heldKeys.stop()
                    leaveMarket?()
                    return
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
        let eye = SCNVector3(position.x, position.y + jumpAnimator.offset, position.z)
        interiorCamera.apply(camera: camera, root: root, eye: eye, yaw: yaw, pitch: pitch,
                             perspective: walkPerspective, appearance: visitorAppearance, look: visitorLook)
    }

    private func nearestOpenPosition(to desired: SCNVector3) -> SCNVector3? {
        var best: SCNVector3?
        var bestDistance = CGFloat.infinity
        for x in -35...35 {
            for z in -23...23 {
                let point = SCNVector3(CGFloat(x) * 0.2, 1.58, CGFloat(z) * 0.2)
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

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        guard inputEnabled, event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            .isDisjoint(with: [.command, .control, .option]) else {
            super.keyDown(with: event)
            return
        }
        if WalkModeState.Direction.key(event.keyCode) != nil {
            heldKeys.down(event.keyCode) { [weak self] direction, elapsed in
                self?.step(direction, elapsedSeconds: elapsed)
            }
        }
        else { super.keyDown(with: event) }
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
        guard result.isClick, let root = scene?.rootNode else { return }
        let hits = interiorCamera.withoutAvatar {
            hitTest(point, options: [.searchMode: SCNHitTestSearchMode.closest.rawValue])
        }
        guard let target = WalkMarketClickTarget.resolve(hits, root: root, visitor: position) else { return }
        switch target {
        case .exit:
            leaveMarket?()
        case .stall(let stall):
            selectStall?(stall)
        }
    }

    func cleanupTransientInput() {
        lanPresence.stop()
        inputEnabled = false
        heldKeys.stop()
        lookDrag.cancel()
        jumpAnimator.update(version: 0, inputEnabled: false, canJump: false) {}
    }
}
