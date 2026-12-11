import AppKit
import SwiftUI
import SceneKit
import GameCore

enum BridgePresentation {
    static func transfer(from oldScene: SCNScene?, to newScene: SCNScene, snapshot: WorldSnapshot) {
        guard let bridge = newScene.rootNode.childNode(withName: "drawbridge", recursively: true) else { return }
        guard snapshot.castle.bridge == .opening || snapshot.castle.bridge == .closing else { return }
        let target = bridge.eulerAngles.x
        let old = oldScene?.rootNode.childNode(withName: "drawbridge", recursively: true)
        let current = old?.presentation.eulerAngles.x ?? (snapshot.castle.bridge == .opening ? -.pi / 2 : 0)
        guard abs(target - current) > 0.001 else { return }
        bridge.eulerAngles.x = current
        let duration = (300.0 / 1440.0) / max(snapshot.speed, 1) * Double(abs(target - current) / (.pi / 2))
        bridge.runAction(.rotateTo(x: target, y: 0, z: 0, duration: duration), forKey: "bridgeTransition")
    }
}

struct MapScene: NSViewRepresentable {
    let snapshot: WorldSnapshot
    let style: VisualStyle
    @Binding var selection: String?
    @Binding var zoom: Double
    @Binding var rotation: Double
    let lowAngle: Bool
    let resetVersion: Int
    let panCommand: MapPanCommand
    var onManualPan: () -> Void
    var followWorkerID: ID? = nil
    var followQueen = false

    func makeNSView(context: Context) -> MapSceneView {
        let view = MapSceneView()
        view.allowsCameraControl = false
        view.isPlaying = true
        view.antialiasingMode = .multisampling4X
        view.onSelect = { selection = $0 }
        view.onZoom = { zoom = $0 }
        view.onRotation = { rotation = $0 }
        view.onManualPan = onManualPan
        view.update(snapshot: snapshot, style: style)
        view.applyCamera(zoom: zoom, rotation: rotation, lowAngle: lowAngle, resetVersion: resetVersion)
        view.ignorePreviousPanCommand(panCommand)
        return view
    }

    func updateNSView(_ view: MapSceneView, context: Context) {
        view.onSelect = { selection = $0 }
        view.onZoom = { zoom = $0 }
        view.onRotation = { rotation = $0 }
        view.onManualPan = onManualPan
        view.update(snapshot: snapshot, style: style)
        view.applyCamera(zoom: zoom, rotation: rotation, lowAngle: lowAngle, resetVersion: resetVersion)
        view.applyPanCommand(panCommand)
        view.follow(id: followWorkerID, snapshot: snapshot)
        view.setQueenFollow(followQueen, snapshot: snapshot)
    }
}

struct MapPanCommand {
    var version = 0
    var dx: CGFloat = 0
    var dy: CGFloat = 0
}

final class MapSceneView: SCNView, SCNSceneRendererDelegate {
    var onSelect: ((String?) -> Void)?
    var onZoom: ((Double) -> Void)?
    var onRotation: ((Double) -> Void)?
    var onManualPan: (() -> Void)?
    private var lastData: Data?
    private var lastStyle: VisualStyle?
    private var lastWeather: Weather?
    private struct RouteMotion {
        let position: GridPoint
        let route: [GridPoint]
        let progress: Double
        let stepMinutes: [Double]
        let isDelayed: Bool
        var baselineTime: TimeInterval?
        let speed: Double
        let isPaused: Bool
    }
    private var motions: [String: RouteMotion] = [:]
    private let motionLock = NSLock()
    private var motionGeneration = 0
    private var motionUpdatePending = false
    private var mouseStart: NSPoint?
    private var lastMouse: NSPoint?
    private var dragged = false
    private var followID: ID?
    private var isFollowingQueen = false
    private var isMap = false
    private var rotation = 0.0
    private var lowAngle = false
    private var resetVersion = 0
    private var panVersion = 0
    private var initialTarget: SCNVector3?
    var minimumZoom: Double = 9 / 1.7
    var maximumZoom: Double = 900
    static let initialZoom = 7.5
    static let mapMinimumZoom = 1.5
    static let mapMaximumZoom = 900.0

    static func sliderValue(for scale: Double) -> Double {
        1 - log(scale / mapMinimumZoom) / log(mapMaximumZoom / mapMinimumZoom)
    }

    static func zoomScale(for slider: Double) -> Double {
        mapMinimumZoom * pow(mapMaximumZoom / mapMinimumZoom, 1 - min(1, max(0, slider)))
    }

    func update(snapshot: WorldSnapshot, style: VisualStyle) {
        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
        let data = try? encoder.encode(snapshot)
        guard data != lastData || style != lastStyle || scene == nil else { return }
        let sameStyle = style == lastStyle
        lastData = data; lastStyle = style
        let newScene = SceneBuilder(snapshot: snapshot, style: style).build()
        // Snapshots arrive frequently. Keep existing precipitation alive instead of
        // restarting the particle system before its particles reach the ground.
        if lastWeather == snapshot.season.weather,
           let previous = scene?.rootNode.childNode(withName: "weather", recursively: false),
           let replacement = newScene.rootNode.childNode(withName: "weather", recursively: false) {
            previous.removeFromParentNode()
            replacement.removeFromParentNode()
            newScene.rootNode.addChildNode(previous)
        }
        // Fish are cosmetic, but rebuilding them every snapshot would restart
        // their swimming before it can be seen. Do not retain them across a
        // frozen pond, a style/weather change, or a relocated pond.
        if sameStyle, lastWeather == snapshot.season.weather,
           let previous = scene?.rootNode.childNode(withName: "pondFish", recursively: false),
           let replacement = newScene.rootNode.childNode(withName: "pondFish", recursively: false),
           previous.position.x == replacement.position.x,
           previous.position.z == replacement.position.z {
            previous.removeFromParentNode()
            replacement.removeFromParentNode()
            newScene.rootNode.addChildNode(previous)
        }
        lastWeather = snapshot.season.weather
        let camera = newScene.rootNode.childNode(withName: "mapCamera", recursively: false)
        isMap = true
        minimumZoom = Self.mapMinimumZoom
        if initialTarget == nil, let camera {
            initialTarget = SCNVector3(camera.position.x - 18, 0, camera.position.z - 25)
        }
        if let oldCamera = pointOfView, let camera {
            camera.position = oldCamera.position
            camera.orientation = oldCamera.orientation
            camera.camera?.orthographicScale = oldCamera.camera?.orthographicScale ?? 9
        }
        let queenMotion: [(String, RouteMotion)] = snapshot.castle.queenPosition.map { position in
            [("queen", RouteMotion(position: position, route: snapshot.castle.queenRoute ?? [],
                progress: snapshot.castle.queenRouteProgress ?? 0, stepMinutes: snapshot.castle.queenRouteStepMinutes ?? [],
                isDelayed: false, baselineTime: nil, speed: snapshot.speed, isPaused: snapshot.isPaused))]
        } ?? []
        let newMotions = Dictionary(uniqueKeysWithValues: snapshot.workers.compactMap { worker in
            guard let position = worker.position, !worker.isDead else { return nil }
            return ("workerID:\(worker.id)", RouteMotion(position: position, route: worker.route,
                progress: worker.routeProgress, stepMinutes: worker.routeStepMinutes,
                isDelayed: worker.isRouteDelayed, baselineTime: nil,
                speed: snapshot.speed, isPaused: snapshot.isPaused))
        } + snapshot.animals.compactMap { animal in
            guard let position = animal.position else { return nil }
            return ("animalID:\(animal.id)", RouteMotion(position: position, route: animal.route,
                progress: animal.routeProgress, stepMinutes: animal.routeStepMinutes,
                isDelayed: false, baselineTime: nil, speed: snapshot.speed, isPaused: snapshot.isPaused))
        } + queenMotion)
        BridgePresentation.transfer(from: scene, to: newScene, snapshot: snapshot)
        scene = newScene
        pointOfView = camera
        positionWeather()
        delegate = self
        motionLock.lock()
        motions = newMotions
        motionGeneration += 1
        motionLock.unlock()
        updatePositions(newMotions, at: 0)
    }

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        guard time.isFinite else { return }
        motionLock.lock()
        motions = motions.mapValues { motion in
            var motion = motion
            if motion.baselineTime == nil { motion.baselineTime = time }
            return motion
        }
        let currentMotions = motions
        let generation = motionGeneration
        if Thread.isMainThread {
            motionLock.unlock()
            updatePositions(currentMotions, at: time)
            return
        }
        guard !motionUpdatePending else {
            motionLock.unlock()
            return
        }
        motionUpdatePending = true
        motionLock.unlock()
        // Keep SceneKit and camera changes on the main thread, outside motionLock.
        // A queued frame from a replaced scene must not update its successor.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.motionLock.lock()
            self.motionUpdatePending = false
            let isCurrent = self.motionGeneration == generation
            self.motionLock.unlock()
            guard isCurrent else { return }
            self.updatePositions(currentMotions, at: time)
        }
    }

    private func updatePositions(_ motions: [String: RouteMotion], at time: TimeInterval) {
        guard let root = scene?.rootNode else { return }
        for (name, motion) in motions {
            guard let node = root.childNode(withName: name, recursively: false) else { continue }
            let route = motion.route.isEmpty ? [motion.position] : motion.route
            guard let sample = WorkerRouteInterpolator.sample(
                route: route,
                progress: motion.progress,
                stepMinutes: motion.stepMinutes,
                elapsedRealSeconds: motion.baselineTime.map { max(0, time - $0) } ?? 0,
                speed: motion.speed,
                isPaused: motion.isPaused,
                isDelayed: motion.isDelayed,
                maximumElapsedMinutes: 1
            ) else { continue }
            let pose = sample.position
            node.position = SCNVector3(Float(pose.x), 0, Float(pose.y))
            if let direction = sample.direction,
               let model = node.childNode(withName: name.hasPrefix("animalID:") ? "animalDirection" : "villagerDirection", recursively: false) {
                model.eulerAngles.y = CGFloat(atan2(direction.x, direction.y))
            }
        }
        if isFollowingQueen, let queen = root.childNode(withName: "queen", recursively: false) {
            centerCamera(x: queen.position.x, z: queen.position.z)
        } else if let id = followID, let worker = root.childNode(withName: "workerID:\(id)", recursively: false) {
            centerCamera(x: worker.position.x, z: worker.position.z)
        }
    }

    func follow(id: ID?, snapshot: WorldSnapshot) {
        guard let id, let worker = snapshot.workers.first(where: { $0.id == id && !$0.isDead }) else {
            followID = nil
            return
        }
        followID = id
        let point = worker.position ?? snapshot.houses.first(where: { $0.id == worker.insideBuildingID })?.position ?? snapshot.buildings.first(where: { $0.id == worker.insideBuildingID })?.position
        guard let point else { return }
        let carrier = scene?.rootNode.childNode(withName: "workerID:\(id)", recursively: false)?.position
        centerCamera(x: carrier?.x ?? CGFloat(point.x), z: carrier?.z ?? CGFloat(point.y))
    }

    func setQueenFollow(_ enabled: Bool, snapshot: WorldSnapshot) {
        isFollowingQueen = enabled
        guard enabled else { return }
        if let queen = scene?.rootNode.childNode(withName: "queen", recursively: false) {
            centerCamera(x: queen.position.x, z: queen.position.z)
        } else if let point = QueenNavigationDestination.mapPosition(in: snapshot) {
            centerCamera(x: CGFloat(point.x), z: CGFloat(point.y))
        }
    }

    private func centerCamera(x: CGFloat, z: CGFloat) {
        guard let camera = pointOfView else { return }
        let offset = cameraOffset
        camera.position = SCNVector3(x + offset.x, offset.y, z + offset.z)
        positionWeather()
    }

    private func positionWeather() {
        guard let camera = pointOfView,
              let emitter = scene?.rootNode.childNode(withName: "weather", recursively: false) else { return }
        let offset = cameraOffset
        emitter.position = SCNVector3(camera.position.x - offset.x, 12, camera.position.z - offset.z)
    }

    private var cameraOffset: SCNVector3 {
        let c = cos(rotation), s = sin(rotation)
        return SCNVector3(18 * c + 25 * s, lowAngle ? 8 : 24, 25 * c - 18 * s)
    }

    func applyCamera(zoom: Double, rotation newRotation: Double, lowAngle newLowAngle: Bool, resetVersion newResetVersion: Int) {
        guard let camera = pointOfView, let lens = camera.camera else { return }
        let oldOffset = cameraOffset
        var target = SCNVector3(camera.position.x - oldOffset.x, 0, camera.position.z - oldOffset.z)
        if newResetVersion != resetVersion {
            target = initialTarget ?? target
            resetVersion = newResetVersion
        }
        // D-490: the overview stays fixed; street view permits yaw only.
        // Both pitches are fixed so the camera cannot turn upside down.
        lowAngle = newLowAngle
        rotation = lowAngle && newRotation.isFinite
            ? newRotation.truncatingRemainder(dividingBy: 2 * .pi) : 0
        let offset = cameraOffset
        camera.position = SCNVector3(target.x + offset.x, offset.y, target.z + offset.z)
        camera.look(at: target)
        if zoom.isFinite { lens.orthographicScale = min(maximumZoom, max(minimumZoom, zoom)) }
        positionWeather()
    }

    func applyPanCommand(_ command: MapPanCommand) {
        guard command.version != panVersion else { return }
        panVersion = command.version
        pan(dx: command.dx, dy: command.dy, notify: false)
    }

    func ignorePreviousPanCommand(_ command: MapPanCommand) {
        panVersion = command.version
    }

    private func pan(dx: CGFloat, dy: CGFloat, notify: Bool = true) {
        guard dx != 0 || dy != 0 else { return }
        guard let camera = pointOfView, let lens = camera.camera else { return }
        let factor = lens.orthographicScale * 2 / max(bounds.height, 1)
        let offset = cameraOffset
        let length = hypot(offset.x, offset.z)
        let rightX = offset.z / length, rightZ = -offset.x / length
        camera.position.x -= (dx * rightX + dy * offset.x / length) * factor
        camera.position.z -= (dx * rightZ + dy * offset.z / length) * factor
        positionWeather()
        followID = nil
        isFollowingQueen = false
        if notify { onManualPan?() }
    }

    override func mouseDown(with event: NSEvent) {
        if isMap { window?.makeFirstResponder(self) }
        mouseStart = convert(event.locationInWindow, from: nil)
        lastMouse = mouseStart
        dragged = false
    }
    override func mouseDragged(with event: NSEvent) {
        guard let lastMouse, let camera = pointOfView, let lens = camera.camera else { return }
        let point = convert(event.locationInWindow, from: nil)
        if let mouseStart, hypot(point.x - mouseStart.x, point.y - mouseStart.y) > 3 { dragged = true }
        if isMap {
            guard dragged else { return }
            if lowAngle && !event.modifierFlags.contains(.shift) {
                rotateStreetView(by: Double(point.x - lastMouse.x) * 0.008)
            } else {
                pan(dx: point.x - lastMouse.x, dy: lastMouse.y - point.y)
            }
            self.lastMouse = point
            return
        }
        let factor = Float(lens.orthographicScale * 2 / max(bounds.height, 1))
        let dx = Float(point.x - lastMouse.x) * factor
        let dy = Float(point.y - lastMouse.y) * factor
        // The fixed camera's screen-right and ground-forward basis vectors.
        let rightX: Float = 0.811
        let rightZ: Float = 0.585
        let shiftX: Float = dx * rightX + dy * rightZ
        let shiftZ: Float = dx * rightZ - dy * rightX
        camera.position = SCNVector3(camera.position.x - CGFloat(shiftX), camera.position.y, camera.position.z + CGFloat(shiftZ))
        self.lastMouse = point
    }
    override func mouseUp(with event: NSEvent) {
        defer { mouseStart = nil; lastMouse = nil }
        guard !dragged else { return }
        let point = convert(event.locationInWindow, from: nil)
        for hit in hitTest(point, options: nil) {
            var node: SCNNode? = hit.node
            while let current = node {
                // A villager in front of a building must not open that building.
                if current.name?.hasPrefix("mapFigure:") == true { return }
                if let name = current.name, name.hasPrefix("select:") {
                    onSelect?(String(name.dropFirst(7))); return
                }
                node = current.parent
            }
        }
        onSelect?(nil)
    }
    override func scrollWheel(with event: NSEvent) {
        if isMap && event.hasPreciseScrollingDeltas && !event.modifierFlags.contains(.control) {
            pan(dx: event.scrollingDeltaX, dy: event.scrollingDeltaY)
        } else {
            zoom(by: exp(-Double(event.scrollingDeltaY) * 0.015))
        }
    }
    override func magnify(with event: NSEvent) {
        zoom(by: exp(-Double(event.magnification)))
    }
    override func rotate(with event: NSEvent) {
        guard isMap, lowAngle else { return }
        rotateStreetView(by: Double(event.rotation) * .pi / 180)
    }
    private func rotateStreetView(by delta: Double) {
        guard lowAngle, delta.isFinite, delta != 0 else { return }
        let next = (rotation + delta).truncatingRemainder(dividingBy: 2 * .pi)
        applyCamera(zoom: pointOfView?.camera?.orthographicScale ?? Self.initialZoom,
                    rotation: next, lowAngle: true, resetVersion: resetVersion)
        onRotation?(next)
    }
    override var acceptsFirstResponder: Bool { isMap || super.acceptsFirstResponder }
    override func keyDown(with event: NSEvent) {
        guard isMap, event.modifierFlags.intersection(.deviceIndependentFlagsMask).isDisjoint(with: [.command, .control, .option]) else {
            super.keyDown(with: event)
            return
        }
        switch event.keyCode {
        case 123: pan(dx: 60, dy: 0)
        case 124: pan(dx: -60, dy: 0)
        case 125: pan(dx: 0, dy: 60)
        case 126: pan(dx: 0, dy: -60)
        default: super.keyDown(with: event)
        }
    }
    private func zoom(by factor: Double) {
        guard let camera = pointOfView?.camera else { return }
        camera.orthographicScale = min(maximumZoom, max(minimumZoom, camera.orthographicScale * factor))
        onZoom?(camera.orthographicScale)
    }
}


struct WorkerRouteInterpolator {
    struct Position: Equatable {
        let x: Double
        let y: Double
    }

    struct Sample {
        let position: Position
        let direction: Position?
    }

    static func position(
        route: [GridPoint],
        progress: Double,
        stepMinutes: [Double],
        elapsedRealSeconds: Double,
        speed: Double,
        isPaused: Bool,
        isDelayed: Bool
    ) -> Position? {
        sample(route: route, progress: progress, stepMinutes: stepMinutes,
               elapsedRealSeconds: elapsedRealSeconds, speed: speed, isPaused: isPaused,
               isDelayed: isDelayed)?.position
    }

    static func sample(
        route: [GridPoint],
        progress: Double,
        stepMinutes: [Double],
        elapsedRealSeconds: Double,
        speed: Double,
        isPaused: Bool,
        isDelayed: Bool,
        maximumElapsedMinutes: Double? = nil
    ) -> Sample? {
        guard let first = route.first else { return nil }
        guard route.count > 1 else {
            return Sample(position: Position(x: Double(first.x), y: Double(first.y)), direction: nil)
        }

        var segmentProgress = progress.isFinite ? min(1, max(0, progress)) : 0
        var current = 0
        var remaining = 0.0
        if !isPaused, !isDelayed, elapsedRealSeconds.isFinite, elapsedRealSeconds > 0,
           speed.isFinite, speed > 0 {
            remaining = elapsedRealSeconds * speed * 1440 / 300
        }
        if let maximumElapsedMinutes {
            remaining = min(remaining, max(0, maximumElapsedMinutes))
        }

        while current < route.count - 1 {
            let start = route[current]
            let end = route[current + 1]
            guard current < stepMinutes.count,
                  stepMinutes[current].isFinite, stepMinutes[current] > 0 else {
                return sample(start, end, fraction: segmentProgress)
            }
            let needed = (1 - segmentProgress) * stepMinutes[current]
            if remaining >= needed {
                remaining -= needed
                current += 1
                segmentProgress = 0
                if current == route.count - 1 {
                    return sample(start, end, fraction: 1)
                }
            } else {
                segmentProgress += remaining / stepMinutes[current]
                return sample(start, end, fraction: segmentProgress)
            }
        }
        let destination = route[route.count - 1]
        return Sample(position: Position(x: Double(destination.x), y: Double(destination.y)), direction: nil)
    }

    private static func sample(_ start: GridPoint, _ end: GridPoint, fraction: Double) -> Sample {
        let dx = Double(end.x) - Double(start.x)
        let dy = Double(end.y) - Double(start.y)
        return Sample(position: Position(x: Double(start.x) + fraction * dx,
                                         y: Double(start.y) + fraction * dy),
                      direction: dx == 0 && dy == 0 ? nil : Position(x: dx, y: dy))
    }
}
