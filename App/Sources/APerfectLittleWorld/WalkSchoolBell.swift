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
            if context == .exterior, node.name == "schoolExteriorBell" { bell = node }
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
            guard floor == 0 else { return nil }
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
}
