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
    var followWorkerID: ID? = nil
    var followQueen = false

    func makeNSView(context: Context) -> MapSceneView {
        let view = MapSceneView()
        view.allowsCameraControl = false
        view.isPlaying = true
        view.antialiasingMode = .multisampling4X
        view.onSelect = { selection = $0 }
        view.update(snapshot: snapshot, style: style)
        return view
    }

    func updateNSView(_ view: MapSceneView, context: Context) {
        view.onSelect = { selection = $0 }
        view.update(snapshot: snapshot, style: style)
        view.follow(id: followWorkerID, snapshot: snapshot)
        view.setQueenFollow(followQueen, snapshot: snapshot)
    }
}

final class MapSceneView: SCNView, SCNSceneRendererDelegate {
    var onSelect: ((String?) -> Void)?
    private var lastData: Data?
    private var lastStyle: VisualStyle?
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
    private let motionLock = NSRecursiveLock()
    private var mouseStart: NSPoint?
    private var lastMouse: NSPoint?
    private var dragged = false
    private var followID: ID?
    private var isFollowingQueen = false
    var minimumZoom: Double = 9 / 1.7
    var maximumZoom: Double = 900

    func update(snapshot: WorldSnapshot, style: VisualStyle) {
        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
        let data = try? encoder.encode(snapshot)
        guard data != lastData || style != lastStyle || scene == nil else { return }
        lastData = data; lastStyle = style
        let newScene = SceneBuilder(snapshot: snapshot, style: style).build()
        let camera = newScene.rootNode.childNode(withName: "mapCamera", recursively: false)
        if let oldCamera = pointOfView, let camera {
            camera.position = oldCamera.position
            camera.camera?.orthographicScale = oldCamera.camera?.orthographicScale ?? 9
        }
        motionLock.lock()
        let queenMotion: [(String, RouteMotion)] = snapshot.castle.queenPosition.map { position in
            [("queen", RouteMotion(position: position, route: snapshot.castle.queenRoute ?? [],
                progress: snapshot.castle.queenRouteProgress ?? 0, stepMinutes: snapshot.castle.queenRouteStepMinutes ?? [],
                isDelayed: false, baselineTime: nil, speed: snapshot.speed, isPaused: snapshot.isPaused))]
        } ?? []
        motions = Dictionary(uniqueKeysWithValues: snapshot.workers.compactMap { worker in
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
        delegate = self
        updatePositions(at: 0)
        motionLock.unlock()
    }

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        guard time.isFinite else { return }
        motionLock.lock()
        defer { motionLock.unlock() }
        motions = motions.mapValues { motion in
            var motion = motion
            if motion.baselineTime == nil { motion.baselineTime = time }
            return motion
        }
        updatePositions(at: time)
    }

    private func updatePositions(at time: TimeInterval) {
        motionLock.lock()
        defer { motionLock.unlock() }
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
            if name.hasPrefix("animalID:"), let direction = sample.direction,
               let model = node.childNode(withName: "animalDirection", recursively: false) {
                model.eulerAngles.y = CGFloat(atan2(direction.x, direction.y))
            }
        }
        if isFollowingQueen, let queen = root.childNode(withName: "queen", recursively: false) {
            centerCamera(x: queen.position.x, z: queen.position.z)
        }
    }

    func follow(id: ID?, snapshot: WorldSnapshot) {
        guard let id, let worker = snapshot.workers.first(where: { $0.id == id }), let camera = pointOfView else {
            followID = nil
            return
        }
        let point = worker.position ?? snapshot.houses.first(where: { $0.id == worker.insideBuildingID })?.position ?? snapshot.buildings.first(where: { $0.id == worker.insideBuildingID })?.position
        guard let point else { return }
        let carrier = scene?.rootNode.childNode(withName: "workerID:\(id)", recursively: false)?.presentation.position
        let x = (carrier?.x ?? CGFloat(point.x)) + 18, z = (carrier?.z ?? CGFloat(point.y)) + 25
        if followID != id || camera.position.x != x || camera.position.z != z {
            camera.position = SCNVector3(x, camera.position.y, z)
        }
        followID = id
    }

    func setQueenFollow(_ enabled: Bool, snapshot: WorldSnapshot) {
        motionLock.lock()
        defer { motionLock.unlock() }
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
        camera.position = SCNVector3(x + 18, camera.position.y, z + 25)
    }

    override func mouseDown(with event: NSEvent) {
        mouseStart = convert(event.locationInWindow, from: nil)
        lastMouse = mouseStart
        dragged = false
    }
    override func mouseDragged(with event: NSEvent) {
        guard let lastMouse, let camera = pointOfView, let lens = camera.camera else { return }
        let point = convert(event.locationInWindow, from: nil)
        if let mouseStart, hypot(point.x - mouseStart.x, point.y - mouseStart.y) > 3 { dragged = true }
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
                if let name = current.name, name.hasPrefix("select:") {
                    onSelect?(String(name.dropFirst(7))); return
                }
                node = current.parent
            }
        }
        onSelect?(nil)
    }
    override func scrollWheel(with event: NSEvent) {
        zoom(by: exp(-Double(event.scrollingDeltaY) * 0.015))
    }
    override func magnify(with event: NSEvent) {
        zoom(by: exp(-Double(event.magnification)))
    }
    private func zoom(by factor: Double) {
        guard let camera = pointOfView?.camera else { return }
        camera.orthographicScale = min(maximumZoom, max(minimumZoom, camera.orthographicScale * factor))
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
