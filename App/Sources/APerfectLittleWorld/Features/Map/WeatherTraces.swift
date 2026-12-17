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
        let along = Float((puddleIndex % 3) - 1) * 0.13
        let side = Float(PedestrianRouteProjection.sidewalkOffset)
        let offsets: [(Float, Float)] = [(along, -side), (-side, along),
                                         (along, side), (side, along), (along, 0)]
        let offset = offsets[puddleIndex % offsets.count]
        puddleIndex += 1
        let puddle = SCNNode(geometry: SCNSphere(radius: 0.13))
        puddle.name = "weatherPuddle"
        puddle.geometry?.firstMaterial?.diffuse.contents = Palette.color("#799ca9")
        puddle.opacity = 0.65
        puddle.scale = SCNVector3(1.3, 0.025, 0.75)
        puddle.position = SCNVector3(Float(cell.x) + offset.0, 0.032, Float(cell.y) + offset.1)
        add(puddle, lifetime: 5)
    }

    func puddleCrossed(from start: WorkerRouteInterpolator.Position,
                       to end: WorkerRouteInterpolator.Position) -> (SCNNode, WorkerRouteInterpolator.Position)? {
        for puddle in node.childNodes where puddle.name == "weatherPuddle" && puddle.presentation.opacity > 0.1 {
            let x = Double(puddle.position.x), z = Double(puddle.position.z)
            let dx = (end.x - start.x) / 0.169, dz = (end.y - start.y) / 0.0975
            let sx = (start.x - x) / 0.169, sz = (start.y - z) / 0.0975
            let lengthSquared = dx * dx + dz * dz
            guard lengthSquared > 0 else { continue }
            let fraction = min(1, max(0, -(sx * dx + sz * dz) / lengthSquared))
            guard hypot(sx + fraction * dx, sz + fraction * dz) <= 1 else { continue }
            return (puddle, .init(x: start.x + (end.x - start.x) * fraction,
                                  y: start.y + (end.y - start.y) * fraction))
        }
        return nil
    }

    func contains(_ puddle: SCNNode, position: WorkerRouteInterpolator.Position) -> Bool {
        puddle.parent === node && puddle.presentation.opacity > 0.1 &&
        hypot((position.x - Double(puddle.position.x)) / 0.169,
              (position.y - Double(puddle.position.z)) / 0.0975) <= 1
    }

    func splash(at position: WorkerRouteInterpolator.Position) {
        let spray = SCNNode()
        spray.position = SCNVector3(position.x, 0.035, position.y)
        for index in 0..<6 {
            let angle = Double(index) * .pi / 3
            let drop = SCNNode(geometry: SCNSphere(radius: 0.018))
            drop.name = "weatherSplash"
            drop.geometry?.firstMaterial?.diffuse.contents = Palette.color("#b5dce6")
            spray.addChildNode(drop)
            let out = SCNAction.moveBy(x: CGFloat(cos(angle) * 0.13), y: 0.13,
                                       z: CGFloat(sin(angle) * 0.13), duration: 0.22)
            let reset = SCNAction.move(to: SCNVector3Zero, duration: 0)
            drop.runAction(.repeatForever(.sequence([out, reset])))
        }
        add(spray, lifetime: 2.4)
    }

    func throwSnowball(from start: SCNVector3, to end: SCNVector3) {
        let ball = SCNNode(geometry: SCNSphere(radius: 0.035))
        ball.name = "weatherSnowball"
        ball.geometry?.firstMaterial?.diffuse.contents = Palette.color("#ffffff")
        ball.position = SCNVector3(start.x, 0.24, start.z)
        let midpoint = SCNVector3((start.x + end.x) / 2, 0.48, (start.z + end.z) / 2)
        ball.runAction(.sequence([
            .move(to: midpoint, duration: 0.4),
            .move(to: SCNVector3(end.x, 0.15, end.z), duration: 0.4),
            .removeFromParentNode()
        ]))
        add(ball, lifetime: 1.8)
    }

    private func add(_ trace: SCNNode, lifetime: TimeInterval) {
        if node.childNodes.count >= 160 { node.childNodes.first?.removeFromParentNode() }
        node.addChildNode(trace)
        trace.runAction(.sequence([.wait(duration: lifetime - 1), .fadeOut(duration: 1), .removeFromParentNode()]))
    }
}
