import AppKit
import GameCore
import SceneKit
import SwiftUI

struct WalkTrainRideScene: NSViewRepresentable {
    let localSnapshot: WorldSnapshot
    let remoteSnapshots: [String: WorldSnapshot]
    let remoteTravellers: [String: LANTravellerPresentation]
    let travellerConnection: LANRailConnection?
    let connection: LANRailConnection
    let plan: TrainRoutePlan
    let positionX: Double
    let style: VisualStyle
    let language: Preferences.Language
    let fieldOfView: Double
    let appearance: WalkInteractionAppearance
    @ObservedObject var walk: WalkModeState

    func makeNSView(context: Context) -> WalkTrainRideSceneView {
        let view = WalkTrainRideSceneView(frame: .zero)
        view.antialiasingMode = .multisampling4X
        view.allowsCameraControl = false
        view.isPlaying = true
        updateNSView(view, context: context)
        return view
    }

    func updateNSView(_ view: WalkTrainRideSceneView, context: Context) {
        view.apply(localSnapshot: localSnapshot, remoteSnapshots: remoteSnapshots,
                   remoteTravellers: remoteTravellers, travellerConnection: travellerConnection,
                   connection: connection, plan: plan, positionX: positionX,
                   style: style, language: language, fieldOfView: fieldOfView,
                   appearance: appearance, walk: walk)
    }
}

@MainActor
final class WalkTrainRideSceneView: SCNView {
    private struct VillageScene {
        let node: SCNNode
        let fingerprint: Int
        let placement: LANRemoteVillagePlacement
        let railConnection: LANRailConnection?
    }

    private let world = SCNNode()
    private let cameraNode = SCNNode()
    private let remoteTravellers = LANTravellerDisplay()
    private let interiorCamera = WalkInteriorCamera()
    private var villages: [String: VillageScene] = [:]
    private var lookDrag = WalkInteriorLookDrag()
    private var yaw: CGFloat = 0
    private var pitch: CGFloat = 0
    private var visitorAppearance = WalkInteractionAppearance(
        skin: Palette.color("#c98e65"), clothes: Palette.color("#66819e"))
    private var look = WalkAvatar.Look(hair: Palette.color("#573b2c"), longHair: false)
    private var perspective: WalkPerspective = .firstPerson
    private var previousPlan: TrainRoutePlan?
    private var previousX: Double?

    override init(frame: NSRect, options: [String: Any]? = nil) {
        super.init(frame: frame, options: options)
        configureScene()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configureScene()
    }

    private func configureScene() {
        let rideScene = SCNScene()
        world.name = "trainRideWorld"
        rideScene.rootNode.addChildNode(world)
        addCabin(to: rideScene.rootNode)
        let camera = SCNCamera()
        camera.zNear = 0.02
        camera.zFar = 1_000
        cameraNode.camera = camera
        rideScene.rootNode.addChildNode(cameraNode)
        scene = rideScene
        pointOfView = cameraNode
    }

    override var acceptsFirstResponder: Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        WalkInputFocus.afterAttachment(self) { _ in true }
    }

    func apply(localSnapshot: WorldSnapshot, remoteSnapshots: [String: WorldSnapshot],
               remoteTravellers presentations: [String: LANTravellerPresentation],
               travellerConnection: LANRailConnection?,
               connection: LANRailConnection, plan: TrainRoutePlan, positionX: Double,
               style: VisualStyle, language: Preferences.Language, fieldOfView: Double,
               appearance: WalkInteractionAppearance, walk: WalkModeState) {
        guard let scene, let placements = connection.placements(),
              let origin = plan.stations.first, let destination = plan.stations.last,
              positionX.isFinite else { return }
        if scene.rootNode.childNode(withName: "mapAmbientLight", recursively: false) == nil {
            _ = Palette.configureLighting(scene: scene, snapshot: localSnapshot, style: style)
        } else {
            Palette.updateLighting(scene: scene, snapshot: localSnapshot, style: style)
        }

        var active = Set<String>()
        for placement in placements where placement.isConnected {
            let isLocal = placement.participantID == connection.localParticipantID
            let snapshot = isLocal ? localSnapshot : remoteSnapshots[placement.participantID]
            guard let snapshot, let station = snapshot.trainStation,
                  let layout = connection.villages.first(where: {
                      $0.participantID == placement.participantID
                  })?.layout, layout.station == station.position else { continue }
            active.insert(placement.participantID)
            let fingerprint = WalkCarriageRideSceneView.mapFingerprint(snapshot, style: style, language: language)
            let rail = isLocal ? connection : nil
            if let existing = villages[placement.participantID],
               existing.fingerprint == fingerprint, existing.placement == placement,
               existing.railConnection == rail { continue }
            villages.removeValue(forKey: placement.participantID)?.node.removeFromParentNode()
            let mapScene = SceneBuilder(snapshot: snapshot, style: style, language: language,
                                        railConnection: rail).build()
            let node = SCNNode()
            node.name = "multiplayerRemoteVisual:\(placement.participantID)"
            node.position = SCNVector3(CGFloat(placement.station.x - station.position.x), 0,
                                       CGFloat(placement.station.y - station.position.y))
            for child in Array(mapScene.rootNode.childNodes) {
                if child.name == "mapCamera" || child.name == "mapAmbientLight" ||
                    child.name == "mapSunLight" || child.name == "weather" ||
                    (!isLocal && (child.name == "ground" || child.name == "moatGround")) {
                    continue
                }
                child.removeFromParentNode()
                node.addChildNode(child)
            }
            world.addChildNode(node)
            villages[placement.participantID] = VillageScene(
                node: node, fingerprint: fingerprint, placement: placement, railConnection: rail)
        }
        for id in Array(villages.keys) where !active.contains(id) {
            villages.removeValue(forKey: id)?.node.removeFromParentNode()
        }
        remoteTravellers.update(root: world, connection: travellerConnection, presentations: presentations)
        if let local = villages[connection.localParticipantID]?.node {
            for placeholder in local.childNodes where placeholder.name == "multiplayerRemoteLayout" {
                placeholder.isHidden = active.contains { id in
                    id != connection.localParticipantID &&
                        placeholder.childNode(withName: "multiplayerRemoteStation:\(id)", recursively: true) != nil
                }
            }
        }

        let lane = WalkTrainTravel.laneOffset(from: origin, to: destination)
        let scale = 1.58 / WalkAvatar.eyeHeight
        let target = SCNVector3(-CGFloat(positionX) * scale, 0,
                                -(CGFloat(origin.position.y) + lane) * scale)
        let elapsedMinutes = previousPlan == plan
            ? previousX.map { abs(positionX - $0) / plan.distance * plan.travelMinutes } : nil
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        world.scale = SCNVector3(scale, scale, scale)
        if let elapsedMinutes, elapsedMinutes > 0, elapsedMinutes <= 1.5,
           !localSnapshot.isPaused, !localSnapshot.isGameOver {
            let current = world.presentation.position
            world.removeAction(forKey: "trainMovement")
            world.position = current
            let duration = elapsedMinutes * Balance.realSecondsPerDay /
                Double(Balance.minutesPerDay) / max(localSnapshot.speed, 1)
            world.runAction(.move(to: target, duration: duration), forKey: "trainMovement")
        } else if previousPlan != plan || previousX != positionX {
            world.removeAction(forKey: "trainMovement")
            world.position = target
        }
        cameraNode.camera?.fieldOfView = fieldOfView
        SCNTransaction.commit()
        previousPlan = plan
        previousX = positionX
        visitorAppearance = appearance
        look = walk.avatarLook
        perspective = walk.effectivePerspective
        applyCamera()
        SceneKitPresentationSupport.setPaused(localSnapshot.isPaused || localSnapshot.isGameOver, on: scene)
    }

    override func mouseDown(with event: NSEvent) {
        lookDrag.begin(at: convert(event.locationInWindow, from: nil))
    }

    override func mouseDragged(with event: NSEvent) {
        rotate(lookDrag.move(to: convert(event.locationInWindow, from: nil)))
    }

    override func mouseUp(with event: NSEvent) {
        rotate(lookDrag.end(at: convert(event.locationInWindow, from: nil)).rotation)
    }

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
        box("trainFloor", 4, 0.12, 1.8, 0, -0.06, 0, "#65452f")
        box("trainRoof", 4, 0.12, 1.8, 0, 2.45, 0, "#65452f")
        for side: CGFloat in [-1, 1] {
            box("trainEnd", 0.12, 2.4, 1.8, side * 1.94, 1.2, 0, "#765137")
            box("trainLowerWall", 3.8, 0.92, 0.12, 0, 0.46, side * 0.84, "#765137")
            box("trainUpperWall", 3.8, 0.48, 0.12, 0, 2.16, side * 0.84, "#765137")
            for x: CGFloat in [-1.4, 0, 1.4] {
                box("trainWindowPost", 0.10, 1, 0.12, x, 1.4, side * 0.84, "#765137")
            }
            for (x, width): (CGFloat, CGFloat) in [(-1.675, 0.45), (-0.7, 1.3), (0.7, 1.3), (1.675, 0.45)] {
                let glass = SCNBox(width: width, height: 1, length: 0.01, chamferRadius: 0)
                glass.firstMaterial?.diffuse.contents = Palette.color("#cfe8f7")
                glass.firstMaterial?.transparency = 0.18
                glass.firstMaterial?.isDoubleSided = true
                glass.firstMaterial?.writesToDepthBuffer = false
                let window = SCNNode(geometry: glass)
                window.name = "trainWindow"
                window.position = SCNVector3(x, 1.42, side * 0.9)
                root.addChildNode(window)
            }
            box("trainBench", 1.1, 0.16, 0.55, side * 1.23, 0.51, 0, "#8d2826")
            box("trainBenchBack", 0.14, 0.65, 0.55, side * 1.72, 0.85, 0, "#8d2826")
        }
        box("trainLamp", 0.35, 0.08, 0.35, 0, 2.36, 0, "#f5d783")
    }
}
