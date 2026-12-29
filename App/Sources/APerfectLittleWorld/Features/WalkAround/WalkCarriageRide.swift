import AppKit
import GameCore
import SceneKit
import SwiftUI

enum WalkCarriageRideState {
    static func isParked(_ castle: CastleView) -> Bool {
        castle.carriagePosition == castle.position && castle.carriageRoute == nil
    }

    static func isMoving(_ snapshot: WorldSnapshot) -> Bool {
        snapshot.castle.carriageRoute != nil
    }

    static func mapPosition(_ castle: CastleView) -> (x: CGFloat, z: CGFloat) {
        guard let position = castle.carriagePosition else {
            return (CGFloat(castle.position.x), CGFloat(castle.position.y))
        }
        let route = castle.carriageRoute ?? []
        guard route.count > 1 else { return (CGFloat(position.x), CGFloat(position.y)) }
        let progress = CGFloat(min(1, max(0, castle.carriageRouteProgress ?? 0)))
        let from = route[0]
        let to = route[1]
        return (CGFloat(from.x) + CGFloat(to.x - from.x) * progress,
                CGFloat(from.y) + CGFloat(to.y - from.y) * progress)
    }

    static func queenIsAboard(_ castle: CastleView) -> Bool {
        castle.carriageRoute != nil
    }

    static func exitPosition(snapshot: WorldSnapshot, style: VisualStyle) -> SCNVector3? {
        guard snapshot.castle.carriagePosition != nil else { return nil }
        let scene = SceneBuilder(snapshot: snapshot, style: style).build()
        let collision = WalkCollision(root: scene.rootNode, bridgeOpen: snapshot.castle.bridge == .open)
        let origin = mapPosition(snapshot.castle)
        for radius: CGFloat in [0.55, 0.8, 1.05, 1.3, 1.55] {
            for index in 0..<24 {
                let angle = CGFloat(index) * .pi / 12
                let x = origin.x + radius * cos(angle)
                let z = origin.z + radius * sin(angle)
                if collision.allows(x: x, z: z) {
                    return SCNVector3(x, WalkAvatar.eyeHeight, z)
                }
            }
        }
        return nil
    }
}

struct WalkCarriageRideScene: NSViewRepresentable {
    let snapshot: WorldSnapshot
    let style: VisualStyle
    let language: Preferences.Language
    let fieldOfView: Double
    let visitorAppearance: WalkInteractionAppearance
    let visitorLook: WalkAvatar.Look
    @Environment(\.lanInterior) private var lanInterior

    func makeNSView(context: Context) -> WalkCarriageRideSceneView {
        let view = WalkCarriageRideSceneView()
        view.allowsCameraControl = false
        view.antialiasingMode = .multisampling4X
        view.isPlaying = true
        view.apply(snapshot: snapshot, style: style, language: language,
                   fieldOfView: fieldOfView,
                   visitorAppearance: visitorAppearance, visitorLook: visitorLook,
                   lanInterior: lanInterior)
        return view
    }

    func updateNSView(_ view: WalkCarriageRideSceneView, context: Context) {
        view.apply(snapshot: snapshot, style: style, language: language,
                   fieldOfView: fieldOfView,
                   visitorAppearance: visitorAppearance, visitorLook: visitorLook,
                   lanInterior: lanInterior)
    }

    static func dismantleNSView(_ view: WalkCarriageRideSceneView, coordinator: ()) {
        view.stop()
    }
}

@MainActor
final class WalkCarriageRideSceneView: SCNView {
    private weak var environment: SCNNode?
    private var sceneState: WalkCarriageSceneState?
    private let interiorPresence = LANInteriorPresence()
    private var lookDrag = WalkInteriorLookDrag()
    private var yaw: CGFloat = 0
    private var pitch: CGFloat = -0.11

    override var acceptsFirstResponder: Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        WalkInputFocus.afterAttachment(self) { _ in true }
    }

    func apply(snapshot: WorldSnapshot, style: VisualStyle, language: Preferences.Language,
               fieldOfView: Double,
               visitorAppearance: WalkInteractionAppearance, visitorLook: WalkAvatar.Look,
               lanInterior: LANInteriorEnvironment?) {
        let next = WalkCarriageSceneState(
            map: Self.mapFingerprint(snapshot, style: style, language: language),
            rider: Self.riderFingerprint(snapshot), hasScene: scene != nil)
        if sceneState != next {
            rebuild(snapshot: snapshot, style: style, language: language,
                    visitorAppearance: visitorAppearance, visitorLook: visitorLook)
            sceneState = WalkCarriageSceneState(map: next.map, rider: next.rider, hasScene: true)
        }
        guard let environment else { return }
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        positionEnvironment(environment, for: snapshot.castle)
        positionBuses(in: environment, snapshot: snapshot)
        pointOfView?.camera?.fieldOfView = CGFloat(min(85, max(35, fieldOfView)))
        SCNTransaction.commit()
        SceneKitPresentationSupport.setPaused(snapshot.isPaused || snapshot.isGameOver, on: scene)
        if lanInterior == nil {
            interiorPresence.stop()
        } else {
            interiorPresence.update(
                root: scene?.rootNode, environment: lanInterior,
                place: .castle(place: "carriage"),
                pose: { (SCNVector3(-0.23, 2.49, -0.45), 0, .seated) })
        }
    }

    func stop() {
        lookDrag.cancel()
        interiorPresence.stop()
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
        pointOfView?.eulerAngles = SCNVector3(pitch, yaw, 0)
    }

    private func rebuild(snapshot: WorldSnapshot, style: VisualStyle, language: Preferences.Language,
                         visitorAppearance: WalkInteractionAppearance, visitorLook: WalkAvatar.Look) {
        let parked = WalkCarriageRideState.isParked(snapshot.castle)
        let outsideScene = parked
            ? CastleInteriorBuilder(snapshot: snapshot, style: style, room: .throneRoom,
                                    language: language, showingCourtyard: true, isWalkMode: true).build()
            : SceneBuilder(snapshot: snapshot, style: style, language: language).build()
        let rideScene = SCNScene()
        _ = Palette.configureLighting(scene: rideScene, snapshot: snapshot, style: style)
        rideScene.background.contents = outsideScene.background.contents

        let movingWorld = SCNNode()
        movingWorld.name = "carriageRideWorld"
        for node in Array(outsideScene.rootNode.childNodes) {
            switch node.name {
            case "mapCamera", "mapAmbientLight", "mapSunLight", "weather",
                 "carriage", "courtyardCarriage", "queen":
                continue
            default:
                SceneKitPresentationSupport.removeNode(node)
                movingWorld.addChildNode(node)
            }
        }
        rideScene.rootNode.addChildNode(movingWorld)
        environment = movingWorld

        addCabin(to: rideScene.rootNode)
        if WalkCarriageRideState.queenIsAboard(snapshot.castle) {
            addQueenPassenger(to: rideScene.rootNode, name: snapshot.queen.name)
        }
        let horses = snapshot.castle.stable?.horses.filter { $0.location == .carriage } ?? []
        for (index, horseView) in horses.prefix(2).enumerated() {
            let horse = RoyalCarriageVisual.makeHorse()
            horse.name = "rideHorse:\(horseView.id)"
            horse.scale = SCNVector3(2.7, 2.7, 2.7)
            horse.eulerAngles.y = .pi
            horse.position = SCNVector3(index == 0 ? -0.54 : 0.54, 0, -2.0)
            rideScene.rootNode.addChildNode(horse)
        }

        let camera = SCNCamera()
        camera.fieldOfView = 70
        camera.zNear = 0.02
        camera.zFar = 180
        let cameraNode = SCNNode()
        cameraNode.name = "carriageRideCamera"
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 1.48, 0.08)
        cameraNode.eulerAngles = SCNVector3(pitch, yaw, 0)
        rideScene.rootNode.addChildNode(cameraNode)
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        if let currentScene = scene, let currentCamera = pointOfView {
            for child in currentScene.rootNode.childNodes where child !== currentCamera {
                SceneKitPresentationSupport.removeNode(child)
            }
            for child in rideScene.rootNode.childNodes where child !== cameraNode {
                currentScene.rootNode.addChildNode(child)
            }
            currentScene.background.contents = rideScene.background.contents
        } else {
            scene = rideScene
            pointOfView = cameraNode
        }
        SCNTransaction.commit()
        SceneKitPresentationSupport.setPaused(snapshot.isPaused || snapshot.isGameOver, on: scene)
        self.visitorAppearance = visitorAppearance
        self.visitorLook = visitorLook
    }

    private var visitorAppearance = WalkInteractionAppearance(
        skin: Palette.color("#c98e65"), clothes: Palette.color("#66819e"))
    private var visitorLook = WalkAvatar.Look(hair: Palette.color("#573b2c"), longHair: false)

    private func positionBuses(in root: SCNNode, snapshot: WorldSnapshot) {
        guard let service = snapshot.busService else { return }
        func position(_ name: String, at point: GridPoint, route: [GridPoint],
                      progress: Double, steps: [Double], parkedSecond: Bool) {
            guard let node = root.childNode(withName: name, recursively: false),
                  let sample = WorkerRouteInterpolator.sample(
                    route: route.isEmpty ? [point] : route, progress: progress,
                    stepMinutes: steps, elapsedRealSeconds: 0, speed: snapshot.speed,
                    isPaused: snapshot.isPaused, isDelayed: false) else { return }
            var x = sample.position.x, z = sample.position.y
            if parkedSecond && route.isEmpty && point == service.station {
                x -= Double(service.station.y - service.stationRoad.y) * 0.5
                z += Double(service.station.x - service.stationRoad.x) * 0.5
            }
            node.position = SCNVector3(x, 0.03, z)
            if let direction = sample.direction,
               let model = node.childNode(withName: "busDirection", recursively: false) {
                model.eulerAngles.y = CGFloat(atan2(direction.x, direction.y))
            }
        }
        position("bus", at: service.position, route: service.route,
                 progress: service.routeProgress, steps: service.routeStepMinutes, parkedSecond: false)
        if let second = service.secondBus {
            position("bus:1", at: second.position, route: second.route,
                     progress: second.routeProgress, steps: second.routeStepMinutes, parkedSecond: true)
        }
    }

    private func positionEnvironment(_ node: SCNNode, for castle: CastleView) {
        if WalkCarriageRideState.isParked(castle) {
            node.scale = SCNVector3(1, 1, 1)
            node.eulerAngles.y = .pi
            node.position = SCNVector3(0, 0.22, 0.644)
            return
        }
        let position = WalkCarriageRideState.mapPosition(castle)
        let route = castle.carriageRoute ?? []
        let heading: CGFloat
        if route.count > 1 {
            heading = atan2(CGFloat(route[0].x - route[1].x),
                            CGFloat(route[0].y - route[1].y))
        } else {
            heading = 0
        }
        let rotation = -heading
        let cosine = cos(rotation), sine = sin(rotation)
        let x = -position.x, z = -position.z
        let scale = 1.58 / WalkAvatar.eyeHeight
        node.scale = SCNVector3(scale, scale, scale)
        node.eulerAngles.y = rotation
        node.position = SCNVector3((x * cosine - z * sine) * scale, 0.55,
                                   (x * sine + z * cosine) * scale)
    }

    private func addCabin(to root: SCNNode) {
        func material(_ hex: String, transparency: CGFloat = 1) -> SCNMaterial {
            let value = SCNMaterial()
            value.diffuse.contents = Palette.color(hex)
            value.lightingModel = .lambert
            value.transparency = transparency
            value.isDoubleSided = true
            return value
        }
        func box(_ name: String, _ width: CGFloat, _ height: CGFloat, _ depth: CGFloat,
                 _ x: CGFloat, _ y: CGFloat, _ z: CGFloat, _ color: String) {
            let geometry = SCNBox(width: width, height: height, length: depth, chamferRadius: 0)
            geometry.firstMaterial = material(color)
            let node = SCNNode(geometry: geometry)
            node.name = name
            node.position = SCNVector3(x, y, z)
            root.addChildNode(node)
        }

        box("rideCabinFloor", 1.12, 0.08, 1.55, 0, 0.87, 0.02, "#5b3824")
        box("rideCabinRoof", 1.12, 0.08, 1.55, 0, 2.12, 0.02, "#6a421f")
        for side: CGFloat in [-1, 1] {
            box("rideSideLowPanel", 0.08, 0.34, 1.52, side * 0.52, 1.08, 0.02, "#704c2b")
            box("rideSideHighPanel", 0.08, 0.33, 1.52, side * 0.52, 1.915, 0.02, "#704c2b")
            for z: CGFloat in [-0.70, 0.74] {
                box("rideSidePost", 0.08, 1.17, 0.08, side * 0.52, 1.495, z, "#704c2b")
                box("rideEndPost", 0.16, 1.17, 0.08, side * 0.44, 1.495, z, "#704c2b")
            }
        }
        for z: CGFloat in [-0.70, 0.74] {
            box("rideEndLowPanel", 1.04, 0.34, 0.08, 0, 1.08, z, "#704c2b")
            box("rideEndHighPanel", 1.04, 0.33, 0.08, 0, 1.915, z, "#704c2b")
        }

        for side: CGFloat in [-1, 1] {
            let glass = SCNPlane(width: 1.42, height: 0.52)
            let glassMaterial = material("#9fd7e5", transparency: 0.22)
            glassMaterial.writesToDepthBuffer = false
            glass.firstMaterial = glassMaterial
            let pane = SCNNode(geometry: glass)
            pane.name = "rideWindow"
            pane.position = SCNVector3(side * 0.475, 1.50, 0.02)
            pane.eulerAngles.y = side < 0 ? .pi / 2 : -.pi / 2
            root.addChildNode(pane)
            box("rideWindowSill", 0.10, 0.04, 1.44, side * 0.52, 1.25, 0.02, "#c8a05a")
            box("rideWindowLintel", 0.10, 0.04, 1.44, side * 0.52, 1.75, 0.02, "#c8a05a")
        }
        for z: CGFloat in [-0.655, 0.695] {
            let glass = SCNPlane(width: 0.74, height: 0.52)
            let glassMaterial = material("#9fd7e5", transparency: 0.20)
            glassMaterial.writesToDepthBuffer = false
            glass.firstMaterial = glassMaterial
            let pane = SCNNode(geometry: glass)
            pane.name = z < 0 ? "rideFrontWindow" : "rideRearWindow"
            pane.position = SCNVector3(0, 1.50, z)
            root.addChildNode(pane)
        }
        box("rideSeat", 0.82, 0.13, 0.48, 0, 1.02, 0.38, "#8d2826")
        box("rideSeatBack", 0.82, 0.42, 0.12, 0, 1.27, 0.64, "#8d2826")
        box("rideOppositeSeat", 0.82, 0.13, 0.38, 0, 1.02, -0.47, "#8d2826")
        box("rideOppositeSeatBack", 0.82, 0.42, 0.12, 0, 1.27, -0.60, "#8d2826")

        let lamp = SCNNode(geometry: SCNSphere(radius: 0.055))
        lamp.name = "rideCabinLamp"
        lamp.position = SCNVector3(0, 2.02, 0.02)
        lamp.geometry?.firstMaterial = material("#f5d783")
        lamp.geometry?.firstMaterial?.emission.contents = Palette.color("#d29b43")
        root.addChildNode(lamp)
    }

    private func addQueenPassenger(to root: SCNNode, name: String) {
        let figure = WalkAvatar.build(
            appearance: WalkInteractionAppearance(skin: Palette.color("#f0c9a6"),
                                                   clothes: Palette.color("#9772bf")),
            look: WalkAvatar.Look(hair: Palette.color("#765343"), longHair: true))
        figure.name = "carriageQueenPassenger:\(name)"
        let scale: CGFloat = 2.15
        figure.position = SCNVector3(0.23, 1.085 - 0.14 * scale, -0.45)
        figure.scale = SCNVector3(scale, scale, scale)
        figure.eulerAngles.y = .pi
        for side in ["left", "right"] {
            figure.childNode(withName: "walkAvatarLeg:\(side)", recursively: false)?.eulerAngles.x = .pi / 2
            figure.childNode(withName: "walkAvatarArm:\(side)", recursively: true)?.eulerAngles.x = -.pi / 5
        }
        let mouth = SCNNode(geometry: SCNBox(width: 0.026, height: 0.005, length: 0.005, chamferRadius: 0.002))
        mouth.name = "carriageQueenMouth"
        mouth.geometry?.firstMaterial?.diffuse.contents = Palette.color("#a9645e")
        mouth.position = SCNVector3(0, 0.293, -0.048)
        figure.addChildNode(mouth)
        let crown = SCNNode(geometry: SCNTorus(ringRadius: 0.043, pipeRadius: 0.009))
        crown.name = "carriageQueenCrown"
        crown.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f0c84f")
        crown.position.y = 0.366
        figure.addChildNode(crown)
        for index in 0..<5 {
            let angle = CGFloat(index) * 2 * .pi / 5
            let point = SCNNode(geometry: SCNCone(topRadius: 0, bottomRadius: 0.009, height: 0.038))
            point.name = "carriageQueenCrownPoint"
            point.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f0c84f")
            point.position = SCNVector3(cos(angle) * 0.043, 0.382, sin(angle) * 0.043)
            figure.addChildNode(point)
        }
        root.addChildNode(figure)
    }

    static func mapFingerprint(_ snapshot: WorldSnapshot, style: VisualStyle,
                               language: Preferences.Language) -> Int {
        var hash = Hasher()
        hash.combine(style.rawValue)
        hash.combine(language.rawValue)
        // The train also uses this key for outdoor village scenes even when
        // the carriage itself happens to be parked in its courtyard.
        FairSiteScenery.hash(snapshot, into: &hash)
        hash.combine(snapshot.fair?.isFairWeek == true)
        for worker in snapshot.workers {
            hash.combine(worker.id)
            hash.combine(worker.fairSouvenir)
        }
        if WalkCarriageRideState.isParked(snapshot.castle) {
            hash.combine(WalkSceneFingerprint.castle(snapshot: snapshot, place: "courtyard",
                                                    title: language.rawValue, style: style))
            return hash.finalize()
        }
        hash.combine(snapshot.season)
        hash.combine(Int(snapshot.dayProgress * 24))
        hash.combine(snapshot.roads)
        hash.combine(snapshot.squareCells)
        hash.combine(snapshot.castle.position)
        hash.combine(snapshot.castle.appearance)
        hash.combine(snapshot.castle.name)
        hash.combine(snapshot.busService?.station)
        hash.combine(snapshot.busService?.stationRoad)
        hash.combine(snapshot.busService?.stops)
        hash.combine(snapshot.busService?.passengerIDs)
        hash.combine(snapshot.busService?.secondBus?.passengerIDs)
        hash.combine(snapshot.houses.map { "\($0.id):\($0.name):\($0.position.x):\($0.position.y):\($0.appearance)" })
        hash.combine(snapshot.buildings.map { "\($0.id):\($0.name ?? ""):\($0.type.rawValue):\($0.position.x):\($0.position.y):\($0.appearance)" })
        hash.combine(snapshot.gatherables.map { "\($0.id):\($0.position.x):\($0.position.y):\($0.kind.rawValue)" })
        hash.combine(snapshot.workers.compactMap { worker in
            worker.position.map { "\(worker.id):\($0.x):\($0.y):\(worker.sex.rawValue):\(worker.kind.rawValue)" }
        })
        hash.combine(snapshot.animals.compactMap { animal in
            animal.position.map { "\(animal.id):\($0.x):\($0.y):\(animal.kind.rawValue)" }
        })
        return hash.finalize()
    }

    private static func riderFingerprint(_ snapshot: WorldSnapshot) -> Int {
        var hash = Hasher()
        hash.combine(WalkCarriageRideState.queenIsAboard(snapshot.castle))
        hash.combine(snapshot.queen.name)
        hash.combine(snapshot.castle.stable?.horses.filter { $0.location == .carriage })
        return hash.finalize()
    }
}
