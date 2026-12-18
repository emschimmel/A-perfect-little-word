import SceneKit

/// Transient presentation state: the visitor remains at the approach position
/// so standing never teleports them through the furniture.
struct WalkSeat {
    let name: String
    let x: CGFloat
    let z: CGFloat
    let offsetX: CGFloat
    let offsetZ: CGFloat
    let previousYaw: CGFloat
    let previousPitch: CGFloat

    func node(in root: SCNNode) -> SCNNode? {
        root.childNodes.first {
            $0.name == name && abs($0.position.x - x) < 0.01 && abs($0.position.z - z) < 0.01
        }
    }

    func eye(in root: SCNNode) -> SCNVector3? {
        guard let node = node(in: root), let bounds = node.geometry?.boundingBox else { return nil }
        return node.convertPosition(SCNVector3(offsetX, bounds.max.y + 0.9, offsetZ), to: root)
    }

    func occupied(in root: SCNNode) -> Bool {
        guard let eye = eye(in: root) else { return true }
        return root.childNodes.contains { node in
            let name = node.name ?? ""
            guard name.hasPrefix("occupant:") || name == "queen" || name == "jester" ||
                    name.hasPrefix("staff:") || name == "decorativeAudience" else { return false }
            return hypot(node.position.x - eye.x, node.position.z - eye.z) < 0.42
        }
    }
}

enum WalkSeating {
    private static let aliases = [
        "chairBack": "chairSeat", "chairLeg": "chairSeat",
        "schoolChairBack": "schoolChairSeat", "schoolChairLeg": "schoolChairSeat",
        "pupilChairBack": "pupilChairSeat", "pupilChairLeg": "pupilChairSeat",
        "childDeskChairBack": "childDeskChair", "childDeskChairLeg": "childDeskChair",
        "sofaBack": "sofa", "sofaCushion": "sofa", "benchLeg": "gardenBench",
        "finishedStoolLeg": "finishedStoolSeat",
        "castleThroneBack": "castleThroneSeat", "castleThroneArm": "castleThroneSeat",
        "castleDiningChairBack": "castleDiningChair"
    ]
    private static let names: Set<String> = [
        "chairSeat", "schoolChairSeat", "pupilChairSeat", "childDeskChair",
        "diningChair", "sofa", "gardenBench", "finishedStoolSeat",
        "castleThroneSeat", "castleDiningChair"
    ]

    static func select(hit: SCNHitTestResult, root: SCNNode, visitor: SCNVector3,
                       yaw: CGFloat, pitch: CGFloat,
                       obstacles: [WalkInteriorBounds]) -> (WalkSeat, CGFloat)? {
        let point = root.convertPosition(hit.worldCoordinates, from: nil)
        guard hypot(point.x - visitor.x, point.z - visitor.z) <= 1.6,
              let name = hit.node.name,
              let wanted = names.contains(name) ? name : aliases[name] else { return nil }
        let candidates = root.childNodes.filter {
            $0.name == wanted && (wanted != "chairSeat" || $0.position.y < 0.7)
        }
        guard let node = candidates.min(by: {
            hypot($0.position.x - point.x, $0.position.z - point.z) <
                hypot($1.position.x - point.x, $1.position.z - point.z)
        }), let bounds = node.geometry?.boundingBox else { return nil }
        let local = node.convertPosition(hit.worldCoordinates, from: nil)
        let margin: CGFloat = 0.2
        guard local.x >= bounds.min.x - margin, local.x <= bounds.max.x + margin,
              local.z >= bounds.min.z - margin, local.z <= bounds.max.z + margin else { return nil }
        let offsetX = wanted == "gardenBench" ? min(bounds.max.x - 0.2, max(bounds.min.x + 0.2, local.x)) : 0
        let offsetZ = wanted == "sofa" ? min(bounds.max.z - 0.2, max(bounds.min.z + 0.2, local.z)) : 0
        let seat = WalkSeat(name: wanted, x: node.position.x, z: node.position.z,
                            offsetX: offsetX, offsetZ: offsetZ, previousYaw: yaw, previousPitch: pitch)
        guard let eye = seat.eye(in: root),
              hypot(eye.x - visitor.x, eye.z - visitor.z) <= 1.6,
              !seat.occupied(in: root),
              approachIsClear(from: visitor, to: eye, seatNode: node,
                              root: root, obstacles: obstacles) else { return nil }
        let facing: CGFloat
        switch wanted {
        case "sofa": facing = .pi / 2
        case "diningChair": facing = atan2(node.position.x, node.position.z + 2.1)
        case "gardenBench": facing = node.position.z < 0 ? .pi : 0
        case "castleDiningChair": facing = node.position.z < -1 ? .pi : 0
        case "castleThroneSeat": facing = .pi
        default: facing = 0
        }
        return (seat, facing)
    }

    private static func approachIsClear(from start: SCNVector3, to end: SCNVector3,
                                        seatNode: SCNNode, root: SCNNode,
                                        obstacles: [WalkInteriorBounds]) -> Bool {
        let distance = hypot(end.x - start.x, end.z - start.z)
        let steps = max(1, Int(ceil(distance / 0.05)))
        let seatName = seatNode.name ?? ""
        let relevant = obstacles.filter { obstacle in
            guard let node = obstacle.node else { return true }
            if node === seatNode { return false }
            guard let name = node.name, aliases[name] == seatName else { return true }
            let center = node.convertPosition(SCNVector3Zero, to: root)
            let seatCenter = seatNode.convertPosition(SCNVector3Zero, to: root)
            return hypot(center.x - seatCenter.x, center.z - seatCenter.z) > 1.2
        }
        for step in 1...steps {
            let fraction = CGFloat(step) / CGFloat(steps)
            let x = start.x + (end.x - start.x) * fraction
            let z = start.z + (end.z - start.z) * fraction
            if relevant.contains(where: { $0.contains(x: x, z: z, radius: 0.14) }) {
                return false
            }
        }
        return true
    }
}
