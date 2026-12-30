import AppKit
import GameCore
import SceneKit

/// Hit testing and presence only. A room's illustrative occupant placement is
/// not evidence that a teacher is actually inside the school.
enum WalkSchoolBell {
    enum Context: Equatable {
        case exterior
        case interior(buildingID: ID, floor: Int)
    }

    /// The caller must pass the closest hit, so other geometry occludes the bell.
    static func target(for hit: SCNHitTestResult, root: SCNNode,
                       visitorPosition: SCNVector3, snapshot: WorldSnapshot,
                       walking: Bool, inputEnabled: Bool, context: Context) -> ID? {
        target(node: hit.node, point: root.convertPosition(hit.worldCoordinates, from: nil),
               root: root, visitorPosition: visitorPosition, snapshot: snapshot,
               walking: walking, inputEnabled: inputEnabled, context: context)
    }

    static func target(node hitNode: SCNNode, point: SCNVector3, root: SCNNode,
                       visitorPosition: SCNVector3, snapshot: WorldSnapshot,
                       walking: Bool, inputEnabled: Bool, context: Context) -> ID? {
        guard walking, inputEnabled, !snapshot.isGameOver else { return nil }
        let reach: CGFloat = context == .exterior ? 1.2 : 1.6
        guard hypot(point.x - visitorPosition.x, point.z - visitorPosition.z) <= reach else { return nil }

        var current: SCNNode? = hitNode
        var bell: SCNNode?
        var buildingID: ID?
        while let node = current, node !== root {
            if context == .exterior,
               node.name == "schoolExteriorBell" || node.name == "schoolExteriorBellHitTarget" {
                bell = node
            }
            if case .interior = context, node.name == "schoolBell" { bell = node }
            if let name = node.name, name.hasPrefix("select:building:") {
                buildingID = ID(name.dropFirst("select:building:".count))
            }
            current = node.parent
        }
        guard current === root, bell != nil else { return nil }
        let id: ID
        switch context {
        case .exterior:
            guard let buildingID else { return nil }
            id = buildingID
        case let .interior(interiorID, floor):
            guard floor == 0 || floor == -1 else { return nil }
            id = interiorID
        }
        guard snapshot.buildings.contains(where: { $0.id == id && $0.type == .school }) else { return nil }
        return id
    }

    /// Teacher assignment alone does not establish present location. Called
    /// against a fresh snapshot after the bell animation, not at click time.
    static func presentTeacher(in snapshot: WorldSnapshot, schoolID: ID) -> ID? {
        guard !snapshot.isGameOver, let school = snapshot.school,
              school.buildingID == schoolID,
              snapshot.buildings.contains(where: { $0.id == schoolID && $0.type == .school }) else { return nil }
        return school.teacherIDs.first { id in
            snapshot.workers.contains {
                $0.id == id && !$0.isDead && $0.position == nil && $0.insideBuildingID == schoolID
            }
        }
    }

    struct Session {
        let generation: Int
        let snapshot: () -> WorldSnapshot?
        let isCurrent: () -> Bool
        let release: () -> Void
        var onRung: () -> Void = {}
    }

    /// Time-based boundary for the bell and reaction. It has no engine or
    /// resident-state effects; snapshots are consulted only for presence.
    struct Animation {
        enum Phase: Equatable {
            case idle
            case ringing
            case leaving(ID)
            case angry(ID)
            case returning(ID)
            case finished
            case cancelled
        }

        enum Frame: Equatable {
            case running(Phase, progress: Double)
            case finished(teacherID: ID?)
            case cancelled
        }

        static let ringingDuration: TimeInterval = 2
        static let walkingDuration: TimeInterval = 0.65
        static let angryDuration: TimeInterval = 2

        private(set) var phase: Phase = .idle
        private(set) var teacherID: ID?
        private var schoolID: ID?
        private var generation: Int?
        private var phaseStartedAt: TimeInterval = 0

        mutating func begin(schoolID: ID, snapshot: WorldSnapshot, generation: Int,
                            contextIsCurrent: Bool, now: TimeInterval) -> Bool {
            guard phase == .idle, contextIsCurrent, !snapshot.isPaused,
                  !snapshot.isGameOver,
                  snapshot.buildings.contains(where: { $0.id == schoolID && $0.type == .school }) else {
                return false
            }
            self.schoolID = schoolID
            self.generation = generation
            phaseStartedAt = now
            phase = .ringing
            return true
        }

        mutating func update(snapshot: WorldSnapshot, generation: Int,
                             contextIsCurrent: Bool, now: TimeInterval) -> Frame {
            switch phase {
            case .idle, .cancelled:
                return .cancelled
            case .finished:
                return .finished(teacherID: teacherID)
            default:
                break
            }
            guard contextIsCurrent, generation == self.generation,
                  !snapshot.isPaused, !snapshot.isGameOver else {
                cancel()
                return .cancelled
            }

            let elapsed = max(0, now - phaseStartedAt)
            switch phase {
            case .ringing:
                guard elapsed >= Self.ringingDuration else {
                    return .running(.ringing, progress: min(1, elapsed / Self.ringingDuration))
                }
                // This is the first point at which teacher presence is read.
                guard let schoolID,
                      let teacher = WalkSchoolBell.presentTeacher(in: snapshot, schoolID: schoolID) else {
                    phase = .finished
                    return .finished(teacherID: nil)
                }
                teacherID = teacher
                phase = .leaving(teacher)
                phaseStartedAt = now
                return .running(phase, progress: 0)
            case .leaving(let id):
                guard elapsed < Self.walkingDuration else {
                    phase = .angry(id)
                    phaseStartedAt = now
                    return .running(phase, progress: 0)
                }
                return .running(phase, progress: min(1, elapsed / Self.walkingDuration))
            case .angry(let id):
                guard elapsed < Self.angryDuration else {
                    phase = .returning(id)
                    phaseStartedAt = now
                    return .running(phase, progress: 0)
                }
                return .running(phase, progress: min(1, elapsed / Self.angryDuration))
            case .returning(let id):
                guard elapsed < Self.walkingDuration else {
                    phase = .finished
                    return .finished(teacherID: id)
                }
                return .running(phase, progress: min(1, elapsed / Self.walkingDuration))
            case .idle, .finished, .cancelled:
                return .cancelled
            }
        }

        mutating func cancel() {
            guard phase != .finished else { return }
            phase = .cancelled
        }
    }
}

enum WalkSchoolBellCamera {
    static func position(target: SCNVector3, schoolYaw: CGFloat, visitorEye: SCNVector3,
                         collision: WalkCollision?) -> SCNVector3 {
        let angles: [CGFloat] = [0, .pi / 4, -.pi / 4, .pi / 2, -.pi / 2,
                                 3 * .pi / 4, -3 * .pi / 4, .pi]
        var bestDirection = SCNVector3Zero
        var bestDistance: CGFloat = 0
        for offset in angles {
            let yaw = schoolYaw + offset
            let direction = SCNVector3(sin(yaw), 0, cos(yaw))
            let distance = collision?.clearDistance(from: target, direction: direction, maximum: 1.2) ?? 1.2
            if distance > bestDistance {
                bestDistance = distance
                bestDirection = direction
            }
            if bestDistance >= 1.19 { break }
        }
        if bestDistance >= 0.3 {
            return SCNVector3(target.x + bestDirection.x * bestDistance, target.y + 0.12,
                              target.z + bestDirection.z * bestDistance)
        }
        if hypot(visitorEye.x - target.x, visitorEye.z - target.z) >= 0.1 {
            return visitorEye
        }
        return SCNVector3(target.x, target.y + 0.5, target.z)
    }
}

/// Scene-only bell animation. Presentation changes are restored before rebinding
/// to refreshed scene nodes, when the walk ends, or when the interaction cancels.
@MainActor
final class WalkSchoolBellRun {
    let schoolID: ID
    private let context: WalkSchoolBell.Context
    private let session: WalkSchoolBell.Session
    private var animation = WalkSchoolBell.Animation()
    private weak var root: SCNNode?
    private weak var bell: SCNNode?
    private var bellEuler: SCNVector3
    private var actor: SCNNode?
    private var actorWasCreated = false
    private var actorStart = SCNVector3Zero
    private var actorGoal = SCNVector3Zero
    private var actorOriginalPosition = SCNVector3Zero
    private var actorOriginalEuler = SCNVector3Zero
    private var actorEuler = SCNVector3Zero
    private var armEulers: [(SCNNode, SCNVector3)] = []
    private var angerFeatures: [SCNNode] = []
    private var released = false

    private init(schoolID: ID, context: WalkSchoolBell.Context, root: SCNNode,
                 bell: SCNNode, session: WalkSchoolBell.Session) {
        self.schoolID = schoolID
        self.context = context
        self.root = root
        self.bell = bell
        self.session = session
        bellEuler = bell.eulerAngles
    }

    static func start(schoolID: ID, context: WalkSchoolBell.Context, root: SCNNode,
                      bell: SCNNode, session: WalkSchoolBell.Session,
                      now: TimeInterval) -> WalkSchoolBellRun? {
        guard session.isCurrent(), let snapshot = session.snapshot() else { return nil }
        let run = WalkSchoolBellRun(schoolID: schoolID, context: context, root: root,
                                    bell: bell, session: session)
        guard run.animation.begin(schoolID: schoolID, snapshot: snapshot,
                                  generation: session.generation,
                                  contextIsCurrent: session.isCurrent(), now: now) else { return nil }
        return run
    }

    func rebind(schoolID: ID, context: WalkSchoolBell.Context,
                root: SCNNode, bell: SCNNode) -> Bool {
        guard !released, schoolID == self.schoolID, context == self.context,
              session.isCurrent() else { return false }
        restorePresentation()
        self.root = root
        self.bell = bell
        bellEuler = bell.eulerAngles
        return true
    }

    /// Returns true once the animation is finished or has been invalidated.
    func update(now: TimeInterval) -> Bool {
        guard let root, let bell, session.isCurrent(), let snapshot = session.snapshot() else {
            cancel()
            return true
        }
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        defer { SCNTransaction.commit() }
        let wasRinging = animation.phase == .ringing
        let frame = animation.update(snapshot: snapshot, generation: session.generation,
                                     contextIsCurrent: session.isCurrent(), now: now)
        if wasRinging && animation.phase != .ringing && animation.phase != .cancelled {
            session.onRung()
        }
        switch frame {
        case .running(let phase, let progress):
            if phase != .ringing { bell.eulerAngles = bellEuler }
            switch phase {
            case .ringing:
                bell.eulerAngles = SCNVector3(bellEuler.x, bellEuler.y,
                                               bellEuler.z + CGFloat(sin(now * 18) * 0.18))
            case .leaving(let id):
                prepareActor(id: id, snapshot: snapshot, root: root, bell: bell)
                moveActor(progress: progress)
            case .angry:
                prepareActorIfNeeded(snapshot: snapshot, root: root)
                animateAnger(progress: progress)
            case .returning:
                prepareActorIfNeeded(snapshot: snapshot, root: root)
                moveActor(progress: progress, returning: true)
            case .idle, .finished, .cancelled:
                break
            }
            return false
        case .finished:
            finish()
            return true
        case .cancelled:
            finish()
            return true
        }
    }

    func cancel() {
        animation.cancel()
        finish()
    }

    private func prepareActorIfNeeded(snapshot: WorldSnapshot, root: SCNNode) {
        guard actor == nil, let id = animation.teacherID,
              let worker = snapshot.workers.first(where: { $0.id == id && !$0.isDead }) else { return }
        prepareActor(worker: worker, root: root, bell: bell)
    }

    private func prepareActor(id: ID, snapshot: WorldSnapshot, root: SCNNode, bell: SCNNode) {
        guard actor == nil, let worker = snapshot.workers.first(where: { $0.id == id && !$0.isDead }) else { return }
        prepareActor(worker: worker, root: root, bell: bell)
    }

    private func prepareActor(worker: WorkerView, root: SCNNode, bell: SCNNode?) {
        guard let bell else { return }
        let existingFigure = root.childNodes.first {
            $0.name?.hasPrefix("occupant:\(worker.id):") == true
        }
        let figure: SCNNode
        if let existingFigure {
            figure = existingFigure
            actorWasCreated = false
        } else {
            figure = Self.teacherFigure(worker)
            actorWasCreated = true
            if case .exterior = context { figure.scale = SCNVector3(0.42, 0.42, 0.42) }
            root.addChildNode(figure)
        }
        actor = figure
        actorStart = figure.position
        actorOriginalPosition = figure.position
        actorOriginalEuler = figure.eulerAngles
        actorEuler = actorOriginalEuler
        armEulers = figure.childNodes.filter { $0.name == "arm" }.map { ($0, $0.eulerAngles) }
        angerFeatures = figure.childNodes.filter {
            $0.name == "angryBrow" || $0.name == "angryMouth"
        }
        angerFeatures.forEach { $0.isHidden = true }
        let bellPoint = root.convertPosition(bell.worldPosition, from: nil)
        switch context {
        case .exterior:
            let school = root.childNode(withName: "select:building:\(schoolID)", recursively: false)
            if let school {
                figure.eulerAngles.y = school.eulerAngles.y
                actorEuler = figure.eulerAngles
            }
            let center = school?.convertPosition(SCNVector3(0, 0, 0), to: root) ?? bellPoint
            actorStart = SCNVector3(center.x, 0, center.z)
            figure.position = actorStart
            let outside = school?.convertPosition(SCNVector3(0.3, 0, 1.2), to: root) ??
                SCNVector3(bellPoint.x, 0, bellPoint.z + 0.34)
            actorGoal = SCNVector3(outside.x, 0, outside.z)
        case .interior(_, let floor):
            if actorWasCreated {
                actorStart = floor == -1 ? SCNVector3(0, 0, -3.3) : SCNVector3(0, 0, 0.7)
                figure.position = actorStart
            }
            actorGoal = SCNVector3(bellPoint.x, 0, bellPoint.z + (floor == -1 ? 0.68 : -0.68))
        }
    }

    private func moveActor(progress: Double, returning: Bool = false) {
        guard let actor else { return }
        angerFeatures.forEach { $0.isHidden = true }
        let eased = CGFloat(progress * progress * (3 - 2 * progress))
        let from = returning ? actorGoal : actorStart
        let to = returning ? actorStart : actorGoal
        actor.position = SCNVector3(from.x + (to.x - from.x) * eased,
                                    from.y + (to.y - from.y) * eased,
                                    from.z + (to.z - from.z) * eased)
    }

    private func animateAnger(progress: Double) {
        guard let actor else { return }
        angerFeatures.forEach { $0.isHidden = false }
        actor.position = actorGoal
        actor.eulerAngles = SCNVector3(actorEuler.x, actorEuler.y,
                                       actorEuler.z + CGFloat(sin(progress * .pi * 10) * 0.12))
        for (index, (arm, original)) in armEulers.enumerated() {
            arm.eulerAngles = SCNVector3(original.x, original.y,
                                         original.z + CGFloat(index == 0 ? 1 : -1) *
                                            CGFloat(abs(sin(progress * .pi * 8)) * 0.8))
        }
    }

    private func finish() {
        restorePresentation()
        guard !released else { return }
        released = true
        session.release()
    }

    private func restorePresentation() {
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        defer { SCNTransaction.commit() }
        if let bell { bell.eulerAngles = bellEuler }
        if let actor {
            if actorWasCreated {
                actor.removeFromParentNode()
            } else {
                actor.position = actorOriginalPosition
                actor.eulerAngles = actorOriginalEuler
                for (arm, euler) in armEulers { arm.eulerAngles = euler }
            }
        }
        actor = nil
        armEulers.removeAll()
        angerFeatures.removeAll()
    }

    private static func teacherFigure(_ worker: WorkerView) -> SCNNode {
        let figure = SCNNode()
        figure.name = "walkSchoolBellTeacher:\(worker.id)"
        let shirt = Palette.color(WorkerFigureAppearance.clothingHex(for: worker))
        let skin = Palette.color(WorkerFigureAppearance.skinHex(for: worker))
        func part(_ name: String, _ geometry: SCNGeometry,
                  _ position: SCNVector3, _ color: NSColor) -> SCNNode {
            let node = SCNNode(geometry: geometry)
            node.name = name
            node.position = position
            node.geometry?.firstMaterial?.diffuse.contents = color
            figure.addChildNode(node)
            return node
        }
        _ = part("body", SCNBox(width: 0.38, height: 0.62, length: 0.28, chamferRadius: 0.03),
                 SCNVector3(0, 0.55, 0), shirt)
        for side: CGFloat in [-1, 1] {
            let arm = part("arm", SCNCapsule(capRadius: 0.06, height: 0.42),
                           SCNVector3(side * 0.25, 0.55, 0), shirt)
            arm.eulerAngles.z = side * 0.16
            _ = part("leg", SCNCapsule(capRadius: 0.07, height: 0.42),
                     SCNVector3(side * 0.11, 0.21, 0), Palette.color("#65575b"))
        }
        _ = part("head", SCNSphere(radius: 0.19), SCNVector3(0, 1.03, 0), skin)
        _ = part("hair", SCNSphere(radius: 0.18), SCNVector3(0, 1.17, -0.025),
                 Palette.color(WorkerFigureAppearance.hairHex))
        for side: CGFloat in [-1, 1] {
            _ = part("hairLock", SCNSphere(radius: 0.075),
                     SCNVector3(side * 0.115, 1.12, -0.06),
                     Palette.color(WorkerFigureAppearance.hairHex))
        }
        for side: CGFloat in [-1, 1] {
            let brow = part("angryBrow", SCNBox(width: 0.08, height: 0.018, length: 0.025,
                                                 chamferRadius: 0),
                            SCNVector3(side * 0.065, 1.08, 0.17), Palette.color("#5e3931"))
            brow.eulerAngles.z = side * 0.25
        }
        _ = part("angryMouth", SCNBox(width: 0.09, height: 0.025, length: 0.02,
                                      chamferRadius: 0),
                 SCNVector3(0, 0.95, 0.175), Palette.color("#9b3434"))
        FairSouvenirScenery.add(to: figure, kind: worker.fairSouvenir, partyHatCenterY: 1.37)
        return figure
    }
}
