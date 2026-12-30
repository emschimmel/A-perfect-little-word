import Foundation
import GameCore
import SceneKit

/// Only independent presentation movement uses this factor. Snapshot routes
/// already contain their own timings, including timings saved by older journeys.
enum VisualMovement {
    static let slowdown = Balance.movementSlowdownFactor
    static let realTimeScale = slowdown * Balance.realSecondsPerDay / 300

    static func minute(_ snapshot: WorldSnapshot) -> Double {
        Double(snapshot.day) * 1440 + snapshot.dayProgress * 1440
    }

    static func phase(minute: Double, rate: Double, offset: Double = 0) -> Double {
        minute * rate / slowdown + offset
    }

    static func updateFish(in root: SCNNode, minute: Double) {
        guard let pond = root.name == "pondFish" ? root : root.childNode(withName: "pondFish", recursively: true) else { return }
        let seconds = minute * Balance.realSecondsPerDay / Double(Balance.minutesPerDay)
        for (index, orbit) in pond.childNodes.enumerated() where orbit.name == "fishOrbit" {
            let duration = (8 + Double(index) * 2) * realTimeScale
            orbit.eulerAngles.y = CGFloat(Double(index) * 2.1 +
                seconds.truncatingRemainder(dividingBy: duration) / duration * 2 * .pi)
            if index == 2, let fish = orbit.childNode(withName: "cosmeticPondFish", recursively: false) {
                let travel = 0.4 * realTimeScale
                let cycle = seconds.truncatingRemainder(dividingBy: 3 + 2 * travel)
                let height = cycle < 3 ? 0 : (cycle < 3 + travel
                    ? (cycle - 3) / travel : (3 + 2 * travel - cycle) / travel)
                fish.position.y = CGFloat(-0.11 + 0.045 * height)
            }
        }
    }

    static func updateMoatCrocodiles(in root: SCNNode, minute: Double) {
        guard let water = root.childNode(withName: "castleMoatWater", recursively: false) else { return }
        let crocodiles = root.childNodes.filter { $0.name == "decorativeMoatCrocodile" }
        for (index, crocodile) in crocodiles.enumerated() {
            let side: CGFloat = index.isMultiple(of: 2) ? -1 : 1
            let angle = phase(minute: minute, rate: 0.2, offset: Double(index) * .pi)
            crocodile.position.x = water.position.x + side * 1.53
            crocodile.position.z = water.position.z + side * -0.52 + CGFloat(0.10 * sin(angle))
            crocodile.eulerAngles.y = side * 0.1
            crocodile.childNode(withName: "crocodileTail", recursively: false)?.eulerAngles.y =
                CGFloat(0.25 * sin(angle * 4))
        }
    }
}
