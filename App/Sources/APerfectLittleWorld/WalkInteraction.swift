import AppKit
import GameCore
import SceneKit

/// Presentation only. The caller owns the game-clock pause and its restoration;
/// neither the snapshot nor an engine entity is changed here.
@MainActor
final class WalkInteraction {
    enum Target: Equatable {
        case animal(ID, AnimalKind)
        case wildlife(ID)
        case swing(ID)
        case slide(ID)
    }

    enum Update {
        case running
        case finished
        case cancelled
    }

    private struct Pose {
        let node: SCNNode
        let position: SCNVector3
        let eulerAngles: SCNVector3
    }

    private let duration: TimeInterval = 2
    private(set) var target: Target?
    private var startedAt: TimeInterval = 0
    private var poses: [Pose] = []
    private var hands: SCNNode?

    /// Pass only the *first* SceneKit hit, not the first eligible hit: an
    /// unrelated foreground object must occlude an animal or playground.
    static func target(
        for hit: SCNHitTestResult, snapshot: WorldSnapshot, root: SCNNode,
        visitorPosition: SCNVector3
    ) -> Target? {
        guard !snapshot.isGameOver else { return nil }
        let point = root.convertPosition(hit.worldCoordinates, from: nil)
        guard hypot(point.x - visitorPosition.x, point.z - visitorPosition.z) <= 1.2 else { return nil }
        var node: SCNNode? = hit.node
        var candidate: Target?
        while let current = node, current !== root {
            if let name = current.name {
                if name.hasPrefix("animalID:"),
                   let id = ID(name.dropFirst("animalID:".count)),
                   let animal = snapshot.animals.first(where: { $0.id == id && $0.position != nil }) {
                    candidate = .animal(id, animal.kind)
                } else if name.hasPrefix("gatherableID:"),
                          let id = ID(name.dropFirst("gatherableID:".count)),
                          snapshot.gatherables.contains(where: { $0.id == id && $0.kind == .wildAnimal }) {
                    candidate = .wildlife(id)
                } else {
                    let parts = name.split(separator: ":")
                    if parts.count == 3, parts[0] == "walkPlayground",
                       let id = ID(parts[2]), snapshot.school?.buildingID == id,
                       snapshot.buildings.contains(where: { $0.id == id && $0.type == .school }) {
                        if parts[1] == "swing" { candidate = .swing(id) }
                        if parts[1] == "slide" { candidate = .slide(id) }
                    }
                }
            }
            node = current.parent
        }
        // A hit from an old scene cannot identify a target in the new scene.
        return node === root ? candidate : nil
    }

    /// Start only after the host has successfully paused the current game.
    /// `now` is monotonic real time (e.g. systemUptime), not village time.
    func begin(_ target: Target, snapshot: WorldSnapshot, root: SCNNode, now: TimeInterval) -> Bool {
        guard self.target == nil, snapshot.isPaused, !snapshot.isGameOver,
              resolve(target, snapshot: snapshot, root: root) != nil else { return false }
        self.target = target
        startedAt = now
        return true
    }

    /// Call on the main thread from a real-time timer even while SceneKit and
    /// the game clock are paused. Re-resolves after every snapshot/scene rebuild.
    /// On either terminal result the host must release its own pause/input token.
    func update(snapshot: WorldSnapshot, root: SCNNode, camera: SCNNode, now: TimeInterval) -> Update {
        guard let target else { return .cancelled }
        restorePose()
        guard snapshot.isPaused, !snapshot.isGameOver,
              let node = resolve(target, snapshot: snapshot, root: root) else {
            cancel()
            return .cancelled
        }
        let progress = max(0, (now - startedAt) / duration)
        guard progress < 1 else {
            cancel()
            return .finished
        }
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        switch target {
        case .animal(_, .cat):
            if let model = node.childNode(withName: "animalVisual", recursively: true) {
                remember(model)
                model.eulerAngles.z += CGFloat(sin(progress * .pi * 6) * 0.26 * sin(progress * .pi))
                model.position.y += CGFloat(abs(sin(progress * .pi * 4)) * 0.035)
            }
        case .animal(_, .rooster), .animal(_, .hen), .animal(_, .chick):
            if let model = node.childNode(withName: "animalVisual", recursively: true) {
                let wings = model.childNodes.filter { $0.name == "birdWing" }
                for (index, wing) in wings.enumerated() {
                    remember(wing)
                    wing.eulerAngles.z += CGFloat(index == 0 ? 1 : -1) *
                        CGFloat(abs(sin(progress * .pi * 8)) * 0.85)
                }
            }
        case .animal(_, .mouse):
            if let model = node.childNode(withName: "animalVisual", recursively: true) {
                flee(model, root: root, camera: camera, progress: progress)
            }
        case .wildlife:
            if let model = node.childNodes.first(where: { $0.name == "gatherableKind:wildAnimal" }) {
                flee(model, root: root, camera: camera, progress: progress)
            }
        case .swing:
            remember(node)
            node.eulerAngles.x += CGFloat(sin(progress * .pi * 4) * 0.36 * sin(progress * .pi))
            showHands(camera: camera, progress: progress, swing: true)
        case .slide:
            showHands(camera: camera, progress: progress, swing: false)
        }
        SCNTransaction.commit()
        return .running
    }

    /// Also call on exit, game switch, an overlay opening or any interruption.
    /// The caller must not resume a different game after cancellation.
    func cancel() {
        restorePose()
        hands?.removeFromParentNode()
        hands = nil
        target = nil
    }

    private func resolve(_ target: Target, snapshot: WorldSnapshot, root: SCNNode) -> SCNNode? {
        switch target {
        case let .animal(id, kind):
            guard snapshot.animals.contains(where: { $0.id == id && $0.kind == kind && $0.position != nil }) else { return nil }
            return root.childNode(withName: "animalID:\(id)", recursively: false)
        case let .wildlife(id):
            guard snapshot.gatherables.contains(where: { $0.id == id && $0.kind == .wildAnimal }) else { return nil }
            return root.childNode(withName: "gatherableID:\(id)", recursively: false)
        case let .swing(id), let .slide(id):
            guard snapshot.school?.buildingID == id,
                  snapshot.buildings.contains(where: { $0.id == id && $0.type == .school }),
                  let yard = root.childNode(withName: "schoolPlayground", recursively: false) else { return nil }
            let kind: String
            if case .swing = target { kind = "swing" } else { kind = "slide" }
            return yard.childNode(withName: "walkPlayground:\(kind):\(id)", recursively: false)
        }
    }

    private func remember(_ node: SCNNode) {
        poses.append(Pose(node: node, position: node.position, eulerAngles: node.eulerAngles))
    }

    private func restorePose() {
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        for pose in poses {
            pose.node.position = pose.position
            pose.node.eulerAngles = pose.eulerAngles
        }
        poses.removeAll()
        SCNTransaction.commit()
    }

    private func flee(_ model: SCNNode, root: SCNNode, camera: SCNNode, progress: Double) {
        guard let parent = model.parent else { return }
        remember(model)
        let from = root.convertPosition(model.worldPosition, from: nil)
        let visitor = root.convertPosition(camera.worldPosition, from: nil)
        let dx = from.x - visitor.x, dz = from.z - visitor.z
        let length = hypot(dx, dz)
        let direction = length > 0.0001 ? SCNVector3(dx / length, 0, dz / length) : SCNVector3(0, 0, 1)
        let local = parent.convertVector(direction, from: root)
        let distance = CGFloat(0.35 * sin(progress * .pi))
        model.position.x += local.x * distance
        model.position.z += local.z * distance
        model.position.y += CGFloat(abs(sin(progress * .pi * 8)) * 0.025)
    }

    private func showHands(camera: SCNNode, progress: Double, swing: Bool) {
        if hands?.parent !== camera {
            hands?.removeFromParentNode()
            let group = SCNNode()
            group.name = "walkInteractionHands"
            for side: CGFloat in [-1, 1] {
                let hand = SCNNode(geometry: SCNSphere(radius: 0.035))
                hand.geometry?.firstMaterial?.diffuse.contents = NSColor(calibratedRed: 0.86, green: 0.66, blue: 0.52, alpha: 1)
                hand.position = SCNVector3(side * 0.12, -0.10, -0.35)
                group.addChildNode(hand)
            }
            camera.addChildNode(group)
            hands = group
        }
        let phase = swing ? sin(progress * .pi * 4) * 0.04 : -sin(progress * .pi) * 0.07
        hands?.position = SCNVector3(0, CGFloat(phase), 0)
    }
}
