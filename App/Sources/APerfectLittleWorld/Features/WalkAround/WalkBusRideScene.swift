import AppKit
import GameCore
import SceneKit
import SwiftUI

/// Bus interior: look around, see residents currently riding the bus, world moving outside.
struct WalkBusRideScene: NSViewRepresentable {
    let snapshot: WorldSnapshot
    let style: VisualStyle
    let language: Preferences.Language
    let appearance: WalkInteractionAppearance
    @ObservedObject var walk: WalkModeState

    func makeNSView(context: Context) -> WalkBusRideSceneView {
        let view = WalkBusRideSceneView(frame: .zero)
        view.antialiasingMode = .multisampling4X
        view.allowsCameraControl = false
        view.isPlaying = true
        updateNSView(view, context: context)
        return view
    }

    func updateNSView(_ view: WalkBusRideSceneView, context: Context) {
        view.apply(snapshot: snapshot, style: style, language: language,
                   appearance: appearance, walk: walk)
    }
}

@MainActor
final class WalkBusRideSceneView: SCNView {
    private let outsideWorld = SCNNode()
    private let cameraNode = SCNNode()
    private let interiorCamera = WalkInteriorCamera()
    private let passengerRoot = SCNNode()
    private var lookDrag = WalkInteriorLookDrag()
    private var yaw: CGFloat = 0
    private var pitch: CGFloat = 0
    private var visitorAppearance = WalkInteractionAppearance(skin: Palette.color("#c98e65"), clothes: Palette.color("#66819e"))
    private var look = WalkAvatar.Look(hair: Palette.color("#573b2c"), longHair: false)
    private var perspective: WalkPerspective = .firstPerson
    private struct PassengerSignature: Equatable {
        let id: ID
        let name: String
        let sex: Sex
        let kind: WorkerKind
        let souvenir: FairSouvenirKind?
    }
    private var passengerSignature: [PassengerSignature] = []
    private var worldFingerprint: Int = 0

    override init(frame: NSRect, options: [String: Any]? = nil) {
        super.init(frame: frame, options: options)
        configureScene()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configureScene()
    }

    private func configureScene() {
        let scene = SCNScene()
        scene.background.contents = Palette.color("#bfd9ea")
        outsideWorld.name = "busOutsideWorld"
        scene.rootNode.addChildNode(outsideWorld)
        addCabin(to: scene.rootNode)
        passengerRoot.name = "busPassengers"
        scene.rootNode.addChildNode(passengerRoot)
        let camera = SCNCamera()
        camera.zNear = 0.02
        camera.zFar = 1_000
        cameraNode.camera = camera
        scene.rootNode.addChildNode(cameraNode)
        self.scene = scene
        pointOfView = cameraNode
    }

    override var acceptsFirstResponder: Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        WalkInputFocus.afterAttachment(self) { _ in true }
    }

    func apply(snapshot: WorldSnapshot, style: VisualStyle, language: Preferences.Language,
               appearance: WalkInteractionAppearance, walk: WalkModeState) {
        guard let scene else { return }
        if scene.rootNode.childNode(withName: "mapAmbientLight", recursively: false) == nil {
            _ = Palette.configureLighting(scene: scene, snapshot: snapshot, style: style)
        } else {
            Palette.updateLighting(scene: scene, snapshot: snapshot, style: style)
        }
        let fingerprint = mapFingerprint(snapshot: snapshot, style: style, language: language)
        if fingerprint != worldFingerprint {
            worldFingerprint = fingerprint
            rebuildOutsideWorld(snapshot: snapshot, style: style, language: language)
        }
        // Move world past the bus windows based on in-game time (simple scenic motion).
        let minutes = Double(snapshot.day * Balance.minutesPerDay) + snapshot.dayProgress * Double(Balance.minutesPerDay)
        let travel = minutes.truncatingRemainder(dividingBy: 240) / 240.0
        let span = 120.0
        let x = (travel * span - span / 2)
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        outsideWorld.position = SCNVector3(-CGFloat(x), -0.05, -6.0)
        SCNTransaction.commit()

        visitorAppearance = appearance
        look = walk.avatarLook
        perspective = walk.effectivePerspective
        let passengers = snapshot.workers.filter { !$0.isDead && $0.isRidingBus == true }
            .sorted { $0.id < $1.id }
        let signature = passengers.map {
            PassengerSignature(id: $0.id, name: $0.name, sex: $0.sex, kind: $0.kind, souvenir: $0.fairSouvenir)
        }
        if signature != passengerSignature {
            passengerSignature = signature
            rebuildPassengers(snapshot: snapshot, ids: passengers.map(\.id))
        }
        applyCamera()
        SceneKitPresentationSupport.setPaused(snapshot.isPaused || snapshot.isGameOver, on: scene)
    }

    override func mouseDown(with event: NSEvent) { lookDrag.begin(at: convert(event.locationInWindow, from: nil)) }
    override func mouseDragged(with event: NSEvent) { rotate(lookDrag.move(to: convert(event.locationInWindow, from: nil))) }
    override func mouseUp(with event: NSEvent) { rotate(lookDrag.end(at: convert(event.locationInWindow, from: nil)).rotation) }

    private func rotate(_ delta: (yaw: CGFloat, pitch: CGFloat)) {
        yaw -= delta.yaw
        pitch = min(1.45, max(-1.45, pitch + delta.pitch))
        applyCamera()
    }

    private func applyCamera() {
        guard let root = scene?.rootNode else { return }
        interiorCamera.apply(camera: cameraNode, root: root, eye: SCNVector3(0, 1.58, 0),
                             yaw: yaw, pitch: pitch, perspective: perspective,
                             appearance: visitorAppearance, look: look)
    }

    private func rebuildOutsideWorld(snapshot: WorldSnapshot, style: VisualStyle, language: Preferences.Language) {
        outsideWorld.childNodes.forEach { $0.removeFromParentNode() }
        let mapScene = SceneBuilder(snapshot: snapshot, style: style, language: language, railConnection: nil).build()
        for child in Array(mapScene.rootNode.childNodes) {
            if child.name == "mapCamera" || child.name == "mapAmbientLight" ||
                child.name == "mapSunLight" || child.name == "weather" { continue }
            child.removeFromParentNode()
            outsideWorld.addChildNode(child)
        }
    }

    private func mapFingerprint(snapshot: WorldSnapshot, style: VisualStyle, language: Preferences.Language) -> Int {
        var hasher = Hasher()
        hasher.combine(snapshot.day)
        hasher.combine(snapshot.fair?.isFairWeek == true)
        FairSiteScenery.hash(snapshot, into: &hasher)
        hasher.combine(snapshot.buildings.count)
        hasher.combine(snapshot.houses.count)
        hasher.combine(snapshot.roads.count)
        for worker in snapshot.workers {
            hasher.combine(worker.id)
            hasher.combine(worker.fairSouvenir)
        }
        hasher.combine(style)
        hasher.combine(language.rawValue)
        return hasher.finalize()
    }

    private func rebuildPassengers(snapshot: WorldSnapshot, ids: [ID]) {
        passengerRoot.childNodes.forEach { $0.removeFromParentNode() }
        let seats: [(SCNVector3, CGFloat)] = [
            (SCNVector3(-1.2, 0.52, -0.55), 0),
            (SCNVector3(-1.2, 0.52, 0.55), .pi),
            (SCNVector3(0.0, 0.52, -0.55), 0),
            (SCNVector3(0.0, 0.52, 0.55), .pi),
            (SCNVector3(1.2, 0.52, -0.55), 0),
            (SCNVector3(1.2, 0.52, 0.55), .pi),
        ]
        let workers = Dictionary(uniqueKeysWithValues: snapshot.workers.map { ($0.id, $0) })
        for (index, id) in ids.prefix(seats.count).enumerated() {
            guard let worker = workers[id] else { continue }
            let node = makePassenger(worker: worker)
            node.position = seats[index].0
            node.eulerAngles.y = seats[index].1
            passengerRoot.addChildNode(node)
        }
    }

    private func makePassenger(worker: WorkerView) -> SCNNode {
        // Use the same avatar style as outside walkers.
        let palette = avatarPalette(for: worker)
        let appearance = WalkInteractionAppearance(skin: palette.skin, clothes: palette.clothes)
        let avatar = WalkAvatar.build(appearance: appearance, look: WalkAvatar.Look(hair: palette.hair, longHair: worker.sex == .female))
        let scale: CGFloat = worker.kind == .child ? 0.78 : 1.0
        avatar.scale = SCNVector3(scale, scale, scale)
        avatar.name = "busPassenger:\(worker.id)"
        if let souvenir = worker.fairSouvenir {
            let holder = SCNNode()
            holder.scale = SCNVector3(0.4, 0.4, 0.4)
            holder.eulerAngles.y = .pi
            if souvenir == .balloon { holder.position.y = 0.07 }
            FairSouvenirScenery.add(to: holder, kind: souvenir)
            avatar.addChildNode(holder)
        }

        let label = SCNText(string: worker.name as NSString, extrusionDepth: 0.1)
        label.font = NSFont.systemFont(ofSize: 0.08, weight: .semibold)
        label.firstMaterial?.diffuse.contents = NSColor.white
        label.firstMaterial?.lightingModel = .constant
        let ln = SCNNode(geometry: label)
        ln.scale = SCNVector3(0.35, 0.35, 0.35)
        let min = ln.boundingBox.min
        let max = ln.boundingBox.max
        ln.position = SCNVector3(-CGFloat(max.x - min.x) * 0.175, 0.95 * scale, 0)
        ln.constraints = [SCNBillboardConstraint()]
        avatar.addChildNode(ln)
        return avatar
    }

    private func avatarPalette(for worker: WorkerView) -> (skin: NSColor, clothes: NSColor, hair: NSColor) {
        let skins = ["#c98e65", "#d6a07a", "#b97a57", "#e2b18d"]
        let clothes = ["#66819e", "#7b6ea8", "#8b5e5e", "#5f8a6b", "#a07a4b", "#4f7ea8"]
        let hairs = ["#573b2c", "#2f241f", "#8a5a3a", "#6d4c41"]
        func pick(_ values: [String], salt: UInt64) -> NSColor {
            let idx = Int((UInt64(bitPattern: Int64(worker.id)) &* 131542391 ^ salt) % UInt64(values.count))
            return Palette.color(values[abs(idx) % values.count])
        }
        let skin = worker.sex == .female ? pick(["#d6a07a", "#e2b18d", "#c98e65"], salt: 1) : pick(skins, salt: 1)
        let shirt = worker.kind == .child ? pick(["#7db0df", "#e7a6c0", "#8bc28a", "#f0c36a"], salt: 2) : pick(clothes, salt: 2)
        return (skin, shirt, pick(hairs, salt: 3))
    }

    private func addCabin(to root: SCNNode) {
        func box(_ name: String, _ width: CGFloat, _ height: CGFloat, _ depth: CGFloat,
                 _ x: CGFloat, _ y: CGFloat, _ z: CGFloat, _ color: String) {
            let geometry = SCNBox(width: width, height: height, length: depth, chamferRadius: 0.02)
            geometry.firstMaterial?.diffuse.contents = Palette.color(color)
            geometry.firstMaterial?.lightingModel = .lambert
            let node = SCNNode(geometry: geometry)
            node.name = name
            node.position = SCNVector3(x, y, z)
            root.addChildNode(node)
        }
        // Transparent-ish window openings by leaving gaps (simple cabin).
        box("busFloor", 4.2, 0.12, 2.0, 0, -0.06, 0, "#6d6f73")
        box("busRoof", 4.2, 0.12, 2.0, 0, 2.45, 0, "#d9dbe0")
        for side: CGFloat in [-1, 1] {
            box("busEnd", 0.12, 2.4, 2.0, side * 2.04, 1.2, 0, "#d3d7dc")
            box("busLowerWall", 4.0, 0.95, 0.12, 0, 0.48, side * 0.94, "#d3d7dc")
            box("busUpperWall", 4.0, 0.45, 0.12, 0, 2.18, side * 0.94, "#d3d7dc")
            for x: CGFloat in [-1.4, -0.2, 1.0] {
                box("busWindowPost", 0.10, 1.0, 0.12, x, 1.43, side * 0.94, "#b9bec6")
            }
            for x: CGFloat in [-1.2, 0.0, 1.2] {
                box("busSeat", 0.9, 0.16, 0.55, x, 0.42, side * 0.74, "#4f7ea8")
                box("busSeatBack", 0.9, 0.58, 0.12, x, 0.73, side * 0.92, "#4f7ea8")
            }
        }
        box("busAisle", 4.0, 0.02, 0.55, 0, 0.01, 0, "#8a8d92")
        box("busFrontGlassFrame", 4.0, 0.08, 0.08, 0, 1.0, -0.95, "#b9bec6")
    }
}
