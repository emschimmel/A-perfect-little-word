import GameCore
import SceneKit

final class WeatherTraces {
    let node = SCNNode()
    private var roads: [GridPoint] = []
    private var lastPuddleTime: TimeInterval?
    private var puddleIndex = 0

    init() {
        node.name = "weatherTraces"
    }

    func configure(snapshot: WorldSnapshot) {
        roads = snapshot.roads.filter {
            hypot(Double($0.x - snapshot.castle.position.x),
                  Double($0.y - snapshot.castle.position.y)) > 2
        }.sorted { $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y }
        if snapshot.season.weather != .rain && snapshot.season.weather != .storm {
            lastPuddleTime = nil
        }
    }

    func footprint(x: Double, z: Double, directionX: Double, directionZ: Double, left: Bool) {
        let dx = directionX, dz = directionZ
        let length = hypot(dx, dz)
        guard length > 0.0001,
              roads.contains(where: { abs(Double($0.x) - x) <= 1 && abs(Double($0.y) - z) <= 1 }) else { return }
        let offset = left ? 0.035 : -0.035
        let mark = SCNNode(geometry: SCNSphere(radius: 0.045))
        mark.name = "weatherFootprint"
        mark.geometry?.firstMaterial?.diffuse.contents = Palette.color("#9eafb8")
        mark.scale = SCNVector3(0.65, 0.06, 1.15)
        mark.position = SCNVector3(x + dz / length * offset, 0.065, z - dx / length * offset)
        mark.eulerAngles.y = CGFloat(atan2(dx, dz))
        add(mark, lifetime: 5)
    }

    func update(time: TimeInterval, snapshot: WorldSnapshot) {
        guard time > 0, !snapshot.isPaused,
              snapshot.season.weather == .rain || snapshot.season.weather == .storm,
              !roads.isEmpty else { return }
        if let lastPuddleTime, time >= lastPuddleTime, time - lastPuddleTime < 0.8 { return }
        lastPuddleTime = time
        let cell = roads[puddleIndex % roads.count]
        let offset = Float((puddleIndex % 3) - 1) * 0.13
        puddleIndex += 1
        let puddle = SCNNode(geometry: SCNSphere(radius: 0.13))
        puddle.name = "weatherPuddle"
        puddle.geometry?.firstMaterial?.diffuse.contents = Palette.color("#799ca9")
        puddle.opacity = 0.65
        puddle.scale = SCNVector3(1.3, 0.025, 0.75)
        puddle.position = SCNVector3(Float(cell.x) + offset, 0.027, Float(cell.y))
        add(puddle, lifetime: 5)
    }

    private func add(_ trace: SCNNode, lifetime: TimeInterval) {
        if node.childNodes.count >= 160 { node.childNodes.first?.removeFromParentNode() }
        node.addChildNode(trace)
        trace.runAction(.sequence([.wait(duration: lifetime - 1), .fadeOut(duration: 1), .removeFromParentNode()]))
    }
}
