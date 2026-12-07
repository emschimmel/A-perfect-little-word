import AppKit
import SwiftUI
import SceneKit
import GameCore

struct MapScene: NSViewRepresentable {
    let snapshot: WorldSnapshot
    let style: VisualStyle
    @Binding var selection: String?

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
    }
}

final class MapSceneView: SCNView {
    var onSelect: ((String?) -> Void)?
    private var lastData: Data?
    private var lastStyle: VisualStyle?
    private var lastSnapshot: WorldSnapshot?
    private var mouseStart: NSPoint?
    private var lastMouse: NSPoint?
    private var dragged = false
    var minimumZoom: Double = 9 / 1.7
    var maximumZoom: Double = 900

    func update(snapshot: WorldSnapshot, style: VisualStyle) {
        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
        let data = try? encoder.encode(snapshot)
        guard data != lastData || style != lastStyle || scene == nil else { return }
        lastData = data; lastStyle = style
        let previous = lastSnapshot
        lastSnapshot = snapshot
        let oldCamera = pointOfView
        let newScene = SceneBuilder(snapshot: snapshot, style: style).build()
        let camera = newScene.rootNode.childNode(withName: "mapCamera", recursively: false)
        if let oldCamera, let camera {
            camera.position = oldCamera.position
            camera.camera?.orthographicScale = oldCamera.camera?.orthographicScale ?? 9
        }
        if let previous, !snapshot.isPaused, !previous.isPaused {
            let elapsedMinutes = (snapshot.day - previous.day) * 1440 + Int(snapshot.dayProgress * 1440) - Int(previous.dayProgress * 1440)
            if elapsedMinutes > 0 && elapsedMinutes <= 2 {
                let oldWorkers = Dictionary(uniqueKeysWithValues: previous.workers.map { ($0.id, $0) })
                let roads = Set(snapshot.roads).intersection(previous.roads)
                for worker in snapshot.workers {
                    guard let old = oldWorkers[worker.id]?.position,
                          let current = worker.position,
                          roads.contains(old), roads.contains(current),
                          abs(old.x - current.x) + abs(old.y - current.y) == 1,
                          let node = newScene.rootNode.childNode(withName: "workerID:\(worker.id)", recursively: false) else { continue }
                    let end = node.position
                    node.position = SCNVector3(Float(old.x), 0, Float(old.y))
                    node.runAction(.move(to: end, duration: 0.1))
                }
            }
        }
        scene = newScene
        pointOfView = camera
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
