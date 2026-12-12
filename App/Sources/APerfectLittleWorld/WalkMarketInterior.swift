import AppKit
import GameCore
import SceneKit
import SwiftUI

struct WalkMarketInterior: View {
    @ObservedObject var controller: EngineController
    @ObservedObject var walk: WalkModeState
    let marketID: ID
    let style: VisualStyle
    let fieldOfView: Double
    let generation: Int
    @State private var selectedStall: Int?

    var body: some View {
        ZStack {
            WalkMarketScene(snapshot: controller.snapshot, marketID: marketID, style: style,
                            fieldOfView: fieldOfView, walk: walk, inputEnabled: selectedStall == nil,
                            selectStall: { selectedStall = $0 })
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
                               dismiss: { selectedStall = nil })
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .onChange(of: controller.snapshot.buildings.contains(where: {
            $0.id == marketID && $0.type == .market
        })) { _, exists in
            if !exists { walk.leaveMarket() }
        }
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

    func makeNSView(context: Context) -> WalkMarketSceneView {
        let view = WalkMarketSceneView()
        view.isPlaying = true
        view.antialiasingMode = .multisampling4X
        updateNSView(view, context: context)
        return view
    }

    func updateNSView(_ view: WalkMarketSceneView, context: Context) {
        view.selectStall = selectStall
        view.apply(snapshot: snapshot, marketID: marketID, style: style,
                   fieldOfView: fieldOfView, commandVersion: walk.commandVersion,
                   command: walk.command, inputEnabled: inputEnabled)
    }
}

private final class WalkMarketSceneView: SCNView {
    var selectStall: ((Int) -> Void)?
    private var sceneKey = ""
    private var position = SCNVector3(0, 1.58, 0)
    private var yaw: CGFloat = 0
    private var obstacles: [WalkInteriorBounds] = []
    private var lastCommandVersion = -1
    private var inputEnabled = true
    private var mouseStart: NSPoint?
    private var dragged = false

    func apply(snapshot: WorldSnapshot, marketID: ID, style: VisualStyle, fieldOfView: Double,
               commandVersion: Int, command: WalkModeState.Direction, inputEnabled: Bool) {
        let enableFocus = inputEnabled && !self.inputEnabled
        self.inputEnabled = inputEnabled
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let key = "\(marketID):\(style.rawValue):" + ((try? encoder.encode(snapshot).base64EncodedString()) ?? "")
        if key != sceneKey {
            let firstScene = sceneKey.isEmpty
            let newScene = MarketInteriorBuilder(snapshot: snapshot, id: marketID, style: style).build()
            guard let camera = newScene.rootNode.childNode(withName: "mapCamera", recursively: false) else { return }
            obstacles = WalkInteriorBounds.obstacles(in: newScene.rootNode)
            camera.camera?.usesOrthographicProjection = false
            camera.camera?.zNear = 0.03
            camera.camera?.zFar = 100
            scene = newScene
            pointOfView = camera
            sceneKey = key
            applyCamera()
            if firstScene {
                lastCommandVersion = commandVersion
                window?.makeFirstResponder(self)
            }
        }
        if enableFocus { window?.makeFirstResponder(self) }
        pointOfView?.camera?.fieldOfView = CGFloat(min(85, max(35, fieldOfView)))
        guard commandVersion != lastCommandVersion else { return }
        lastCommandVersion = commandVersion
        if inputEnabled { step(command) }
    }

    private func step(_ direction: WalkModeState.Direction) {
        guard inputEnabled else { return }
        switch direction {
        case .left: yaw += .pi / 24
        case .right: yaw -= .pi / 24
        case .forward, .backward:
            let distance: CGFloat = direction == .forward ? 0.18 : -0.18
            let x = position.x - sin(yaw) * distance
            let z = position.z - cos(yaw) * distance
            if x >= -7.0 && x <= 7.0 && z >= -4.6 && z <= 4.6 &&
                !obstacles.contains(where: { $0.contains(x: x, z: z, radius: 0.14) }) {
                position.x = x
                position.z = z
            }
        }
        applyCamera()
    }

    private func applyCamera() {
        pointOfView?.position = position
        pointOfView?.eulerAngles = SCNVector3(0, yaw, 0)
    }

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        guard inputEnabled, event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            .isDisjoint(with: [.command, .control, .option]) else {
            super.keyDown(with: event)
            return
        }
        if let direction = WalkModeState.Direction.key(event.keyCode) { step(direction) }
        else { super.keyDown(with: event) }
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
        guard inputEnabled, !dragged, let root = scene?.rootNode else { return }
        let point = convert(event.locationInWindow, from: nil)
        guard let hit = hitTest(point, options: [.searchMode: SCNHitTestSearchMode.closest.rawValue]).first else { return }
        let hitPosition = root.convertPosition(hit.worldCoordinates, from: nil)
        guard hypot(hitPosition.x - position.x, hitPosition.z - position.z) <= 1.6 else { return }
        var node: SCNNode? = hit.node
        while let current = node, current !== root {
            if let name = current.name {
                let parts = name.split(separator: ":")
                if parts.count == 3, parts[0] == "stall", let stall = Int(parts[1]), (0..<10).contains(stall) {
                    selectStall?(stall)
                    return
                }
            }
            node = current.parent
        }
    }
}
