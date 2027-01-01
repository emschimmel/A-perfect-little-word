import AppKit
import GameCore
import SceneKit
import SwiftUI

/// Identifies the presentation that produced a selection, not a simulated room.
enum WalkConversationSource {
    case outdoor(position: GridPoint)
    case garden(houseID: ID)
    case building(WalkInteriorSceneContext)
    case castle(id: ID, visitorRoom: CastleRoom)
    case telephone(TelephoneCallContext)

    static func outdoorSelection(id: ID, snapshot: WorldSnapshot) -> Self? {
        guard let person = snapshot.workers.first(where: { $0.id == id && !$0.isDead }) else { return nil }
        if let position = person.position { return .outdoor(position: position) }
        if person.dinnerLocation == .garden, let home = person.homeID,
           person.insideBuildingID == home, snapshot.houses.contains(where: { $0.id == home }) {
            return .garden(houseID: home)
        }
        return nil
    }

    func permits(_ id: ID, snapshot: WorldSnapshot, generation: Int,
                 walking: Bool, buildingID: ID?, marketID: ID?, castleRoom: CastleRoom?) -> Bool {
        guard !snapshot.isGameOver else { return false }
        if case .telephone(let call) = self, call.booth == nil {
            return call.participantID == nil && call.canCall(id, in: snapshot, generation: generation)
        }
        guard walking else { return false }
        switch self {
        case .telephone(let call):
            return buildingID == nil && marketID == nil && castleRoom == nil &&
                call.canContinue(id, in: snapshot, generation: generation)
        case .outdoor(let position):
            return buildingID == nil && marketID == nil && castleRoom == nil &&
                snapshot.workers.contains { $0.id == id && !$0.isDead && $0.position == position }
        case .garden(let houseID):
            return buildingID == nil && marketID == nil && castleRoom == nil &&
                snapshot.houses.contains { $0.id == houseID } &&
                snapshot.workers.contains {
                    $0.id == id && !$0.isDead && $0.position == nil &&
                        $0.homeID == houseID && $0.insideBuildingID == houseID && $0.dinnerLocation == .garden
                }
        case .building(let context):
            return buildingID == context.buildingID && marketID == nil && castleRoom == nil &&
                context.contains(id, in: snapshot)
        case .castle(let castleID, let visitorRoom):
            // The visitor's room is only a context check; the worker's room is unknown.
            return buildingID == nil && marketID == nil && castleRoom == visitorRoom &&
                snapshot.castle.id == castleID && snapshot.workers.contains {
                    $0.id == id && !$0.isDead && $0.position == nil && $0.insideBuildingID == castleID
                }
        }
    }
}

/// `pause` may advance the engine. Validate again against its resulting snapshot.
@MainActor
enum WalkConversationStart {
    static func begin(valid: () -> Bool, isPaused: () -> Bool,
                      pause: () -> Void, canRestore: () -> Bool) -> Bool {
        guard valid() else { return false }
        let wasPaused = isPaused()
        if !wasPaused { pause() }
        guard isPaused(), valid() else {
            if !wasPaused && canRestore() { pause() }
            return false
        }
        return true
    }
}

struct WalkInteractionAppearance {
    let skin: NSColor
    let clothes: NSColor
}

/// The engine-facing owner must report success only after an atomic collection.
enum WalkGatheringResult {
    case success
    case unavailable
    case cancelled
}

struct WalkGatheringSession {
    let snapshot: () -> WorldSnapshot?
    let initialRemainingMilliseconds: Int
    let registerClock: (@escaping () -> Int) -> Bool
    let unregisterClock: () -> Void
    let updateRemaining: (Int) -> Bool
    let complete: (GatherableView) -> WalkGatheringResult
    let cancel: () -> Void
    let release: () -> Void
}

struct WalkGatheringProgressView: View {
    let title: String
    let remainingMilliseconds: Int
    let durationMilliseconds: Int
    @State private var deadline: Date

    init(title: String, remainingMilliseconds: Int, durationMilliseconds: Int) {
        self.title = title
        self.remainingMilliseconds = remainingMilliseconds
        self.durationMilliseconds = durationMilliseconds
        _deadline = State(initialValue: Date().addingTimeInterval(
            Double(max(0, remainingMilliseconds)) / 1_000))
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { context in
            let duration = max(1, durationMilliseconds)
            let remaining = min(duration, max(0, Int(deadline.timeIntervalSince(context.date) * 1_000)))
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 8) {
                    Image(systemName: "hammer.fill")
                    Text(title)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text((Double(remaining) / 1_000).formatted(.number.precision(.fractionLength(1))) + " s")
                        .monospacedDigit()
                }
                ProgressView(value: Double(duration - remaining), total: Double(duration))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .frame(width: 230)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
            .accessibilityElement(children: .combine)
        }
        .onChange(of: remainingMilliseconds) { _, remaining in
            deadline = Date().addingTimeInterval(Double(max(0, remaining)) / 1_000)
        }
    }
}

/// Outdoor gathering is presentation only; the engine owns removal and reward.
@MainActor
final class WalkGathering {
    private(set) var object: GatherableView?
    private var startedAt: TimeInterval = 0
    private var duration: TimeInterval = WalkGathering.duration
    private var tool: SCNNode?
    private var reachAnchor: SCNVector3?
    static let duration: TimeInterval = 15

    static func object(for hit: SCNHitTestResult, snapshot: WorldSnapshot, root: SCNNode) -> GatherableView? {
        var node: SCNNode? = hit.node
        var id: ID?
        while let current = node, current !== root {
            if let name = current.name, name.hasPrefix("gatherableID:") {
                id = ID(name.dropFirst("gatherableID:".count))
            }
            node = current.parent
        }
        guard node === root, let id else { return nil }
        return snapshot.gatherables.first { $0.id == id && $0.kind != .wildAnimal }
    }

    static func inReach(_ hit: SCNHitTestResult, root: SCNNode, visitor: SCNVector3) -> Bool {
        let point = root.convertPosition(hit.worldCoordinates, from: nil)
        return inReach(point, visitor: visitor)
    }

    static func inReach(_ point: SCNVector3, visitor: SCNVector3) -> Bool {
        hypot(point.x - visitor.x, point.z - visitor.z) <= 1.2
    }

    func begin(_ object: GatherableView, remainingMilliseconds: Int,
               reachAnchor: SCNVector3? = nil, now: TimeInterval) {
        self.object = object
        self.reachAnchor = reachAnchor
        startedAt = now
        duration = TimeInterval(max(0, remainingMilliseconds)) / 1_000
    }

    func remainsInReach(visitor: SCNVector3) -> Bool {
        guard let reachAnchor else { return true }
        return Self.inReach(reachAnchor, visitor: visitor)
    }

    func remainingMilliseconds(now: TimeInterval) -> Int {
        let remaining = max(0, duration - max(0, now - startedAt))
        return Int((remaining * 1_000).rounded(.down))
    }

    func animate(camera: SCNNode, appearance: WalkInteractionAppearance, now: TimeInterval) -> Bool {
        guard let object else { return false }
        let elapsed = max(0, now - startedAt)
        guard elapsed < duration else { return true }
        if tool?.parent !== camera {
            tool?.removeFromParentNode()
            let group = SCNNode()
            group.name = "visitorGatheringTool"
            SceneKitPresentationSupport.addVisitorHand(to: group, appearance: appearance)
            if object.kind != .plant {
                let handle = SCNNode(geometry: SCNBox(width: 0.035, height: 0.32, length: 0.035, chamferRadius: 0.01))
                handle.position = SCNVector3(0.13, 0.01, -0.39)
                handle.geometry?.firstMaterial?.diffuse.contents = Palette.color("#805b39")
                group.addChildNode(handle)
                let head = SCNNode(geometry: SCNBox(width: object.kind == .tree ? 0.16 : 0.22,
                                                    height: object.kind == .tree ? 0.10 : 0.045,
                                                    length: 0.06, chamferRadius: 0.01))
                head.position = SCNVector3(0.13, 0.17, -0.39)
                head.geometry?.firstMaterial?.diffuse.contents = Palette.color(
                    object.kind == .iron ? "#a4b9c3" : "#858b8a")
                group.addChildNode(head)
            }
            camera.addChildNode(group)
            tool = group
        }
        let phase = sin(elapsed * (object.kind == .plant ? 5 : 6))
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        tool?.eulerAngles.z = CGFloat(phase * (object.kind == .plant ? 0.12 : 0.45))
        tool?.position = SCNVector3(0, CGFloat(phase * 0.045),
                                   CGFloat(object.kind == .plant ? -0.05 * (1 + phase) : 0))
        SCNTransaction.commit()
        return false
    }

    func cancel() {
        tool?.removeFromParentNode()
        tool = nil
        object = nil
        reachAnchor = nil
        duration = Self.duration
    }
}

/// Presentation only; neither the snapshot nor an engine entity is changed here.
@MainActor
final class WalkInteraction {
    enum Target: Equatable {
        case animal(ID, AnimalKind)
        case wildlife(ID)
        case swing(ID)
        case slide(ID)
        case yardSwing(ID)
        case yardSlide(ID)
        case yardSeesaw(ID)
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

    private func duration(for target: Target) -> TimeInterval {
        switch target {
        case .swing, .slide, .yardSwing, .yardSlide, .yardSeesaw: 3.2
        case .animal, .wildlife: 2
        }
    }
    private(set) var target: Target?
    private var startedAt: TimeInterval = 0
    private var poses: [Pose] = []
    private var hands: SCNNode?
    private var runningClock = false
    private var localHitPosition: SCNVector3?

    /// Pass only the *first* SceneKit hit, not the first eligible hit: an
    /// unrelated foreground object must occlude an animal or playground.
    static func target(
        for hit: SCNHitTestResult, snapshot: WorldSnapshot, root: SCNNode,
        visitorPosition: SCNVector3, yardBuildingID: ID? = nil
    ) -> Target? {
        guard !snapshot.isGameOver else { return nil }
        let point = root.convertPosition(hit.worldCoordinates, from: nil)
        let reach: CGFloat = yardBuildingID == nil ? 1.2 : 1.6
        guard hypot(point.x - visitorPosition.x, point.z - visitorPosition.z) <= reach else { return nil }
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
                    if parts.count == 3, parts[0] == "walkYard",
                       let id = ID(parts[2]), yardBuildingID == id {
                        if parts[1] == "swing" { candidate = .yardSwing(id) }
                        if parts[1] == "slide" { candidate = .yardSlide(id) }
                        if parts[1] == "seesaw" { candidate = .yardSeesaw(id) }
                    }
                }
            }
            node = current.parent
        }
        // A hit from an old scene cannot identify a target in the new scene.
        return node === root ? candidate : nil
    }

    /// `now` is monotonic real time (e.g. systemUptime), not village time.
    func begin(_ target: Target, snapshot: WorldSnapshot, root: SCNNode, now: TimeInterval,
               allowsRunningClock: Bool = false, hitWorldPosition: SCNVector3? = nil) -> Bool {
        guard self.target == nil, snapshot.isPaused || allowsRunningClock, !snapshot.isGameOver,
              let node = resolve(target, snapshot: snapshot, root: root),
              snapshot.isPaused || hitWorldPosition != nil else { return false }
        self.target = target
        startedAt = now
        runningClock = !snapshot.isPaused
        localHitPosition = hitWorldPosition.map { node.convertPosition($0, from: nil) }
        return true
    }

    /// Call on the main thread from a real-time timer even while SceneKit and
    /// the game clock are paused. Re-resolves after every snapshot/scene rebuild.
    /// On either terminal result the host must release its own pause/input token.
    func update(snapshot: WorldSnapshot, root: SCNNode, camera: SCNNode,
                appearance: WalkInteractionAppearance, now: TimeInterval,
                allowsRunningClock: Bool = false, visitorPosition: SCNVector3? = nil) -> Update {
        guard let target else { return .cancelled }
        restorePose()
        guard (runningClock ? allowsRunningClock && !snapshot.isPaused : snapshot.isPaused),
              !snapshot.isGameOver,
              let node = resolve(target, snapshot: snapshot, root: root) else {
            cancel()
            return .cancelled
        }
        if runningClock {
            guard let localHitPosition, let visitorPosition else {
                cancel()
                return .cancelled
            }
            let point = node.convertPosition(localHitPosition, to: root)
            let reach: CGFloat
            switch target {
            case .yardSwing, .yardSlide, .yardSeesaw: reach = 1.6
            default: reach = 1.2
            }
            guard hypot(point.x - visitorPosition.x, point.z - visitorPosition.z) <= reach else {
                cancel()
                return .cancelled
            }
        }
        let progress = max(0, (now - startedAt) / duration(for: target))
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
        case .swing, .yardSwing:
            remember(node)
            node.eulerAngles.x += CGFloat(sin(progress * .pi * 4) * 0.36 * sin(progress * .pi))
            showHands(camera: camera, appearance: appearance, progress: progress, swing: true)
        case .slide, .yardSlide:
            showHands(camera: camera, appearance: appearance, progress: progress, swing: false)
        case .yardSeesaw:
            remember(node)
            node.eulerAngles.z += CGFloat(sin(progress * .pi * 4) * 0.3 * sin(progress * .pi))
            showHands(camera: camera, appearance: appearance, progress: progress, swing: true)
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
        runningClock = false
        localHitPosition = nil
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
        case let .yardSwing(id), let .yardSlide(id), let .yardSeesaw(id):
            guard snapshot.houses.contains(where: { $0.id == id }) ||
                    snapshot.buildings.contains(where: { $0.id == id && $0.type == .school }) else { return nil }
            let kind: String
            switch target {
            case .yardSwing: kind = "swing"
            case .yardSlide: kind = "slide"
            default: kind = "seesaw"
            }
            guard let node = root.childNode(withName: "walkYard:\(kind):\(id)", recursively: false) else { return nil }
            return kind == "swing" ? node.childNode(withName: "yardSwingMoving", recursively: false) : node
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

    private func showHands(camera: SCNNode, appearance: WalkInteractionAppearance,
                           progress: Double, swing: Bool) {
        if hands?.parent !== camera {
            hands?.removeFromParentNode()
            let group = SCNNode()
            group.name = "walkInteractionHands"
            for side: CGFloat in [-1, 1] {
                let hand = SCNNode(geometry: SCNSphere(radius: 0.035))
                hand.name = "visitorHand"
                hand.position = SCNVector3(side * 0.12, -0.10, -0.35)
                group.addChildNode(hand)
                let sleeve = SCNNode(geometry: SCNBox(width: 0.055, height: 0.055,
                                                      length: 0.23, chamferRadius: 0.02))
                sleeve.name = "visitorSleeve"
                sleeve.position = SCNVector3(side * 0.12, -0.12, -0.235)
                group.addChildNode(sleeve)
            }
            camera.addChildNode(group)
            hands = group
        }
        for node in hands?.childNodes ?? [] {
            if node.name == "visitorHand" {
                node.geometry?.firstMaterial?.diffuse.contents = appearance.skin
            } else if node.name == "visitorSleeve" {
                node.geometry?.firstMaterial?.diffuse.contents = appearance.clothes
            }
        }
        let phase = swing ? sin(progress * .pi * 4) * 0.04 : -sin(progress * .pi) * 0.07
        hands?.position = SCNVector3(0, CGFloat(phase), 0)
    }
}
