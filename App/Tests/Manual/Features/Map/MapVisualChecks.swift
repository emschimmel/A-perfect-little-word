// Standalone, windowless SceneKit checks; compile with SceneBuilder, Palette,
// FarmVisuals, TelephoneBoothLayout and GameCore. No game is opened or saved.
import AppKit
import GameCore
import SceneKit

enum MapSceneView {
    static let initialZoom = 7.5
}

@main
struct MapVisualChecks {
    @MainActor static func main() {
        for seed in 0..<20 {
            let snapshot = GameEngine(seed: UInt64(seed)).snapshot
            let scene = SceneBuilder(snapshot: snapshot, style: .realistic).build()
            let root = scene.rootNode
            let roads = root.childNodes.filter { $0.name == "road" && $0.geometry is SCNPlane }
            precondition(!roads.isEmpty)
            precondition(root.childNodes.contains { $0.name == "sidewalk" })
            precondition(root.childNodes.contains { $0.name == "sidewalkJoint" })
            let expectedBooths = TelephoneBoothLayout.positions(in: snapshot)
            let booths = root.childNodes.filter { $0.name?.hasPrefix("telephoneBooth:") == true }
            precondition(booths.count == expectedBooths.count)
            for position in expectedBooths {
                let name = "telephoneBooth:\(position.road.x):\(position.road.y)"
                guard let booth = booths.first(where: { $0.name == name }) else {
                    preconditionFailure("missing telephone booth \(name)")
                }
                let x = CGFloat(position.road.x) + CGFloat(position.offsetX) *
                    CGFloat(PedestrianRouteProjection.sidewalkOffset)
                let z = CGFloat(position.road.y) + CGFloat(position.offsetY) *
                    CGFloat(PedestrianRouteProjection.sidewalkOffset)
                precondition(abs(booth.position.x - x) < 0.0001)
                precondition(abs(booth.position.z - z) < 0.0001)
                precondition(!booth.childNodes.isEmpty)
                precondition(abs(sin(booth.eulerAngles.y) + CGFloat(position.offsetX)) < 0.0001)
                precondition(abs(cos(booth.eulerAngles.y) + CGFloat(position.offsetY)) < 0.0001)
            }
            let parks = root.childNodes.filter { $0.name?.hasPrefix("walkPark:") == true }
            precondition(!parks.isEmpty, "no park for seed \(seed)")
            let occupied = Set(snapshot.roads + snapshot.houses.map(\.position) +
                               snapshot.buildings.map(\.position) + snapshot.gatherables.map(\.position) +
                               [snapshot.castle.position])
            for (index, park) in parks.enumerated() {
                let benches = park.childNodes.filter { $0.name?.hasPrefix("walkParkBench:") == true }
                precondition(benches.count == 2)
                let pond = park.childNode(withName: "parkPond", recursively: false)
                precondition((pond != nil) == index.isMultiple(of: 2))
                if let pond {
                    precondition(pond.childNode(withName: "parkPondWater", recursively: false) != nil)
                    let ducks = pond.childNodes.filter { $0.name == "parkDuckOrbit" }
                    precondition(ducks.count == 2)
                    for orbit in ducks {
                        let duck = orbit.childNode(withName: "decorativeParkDuck", recursively: false)
                        precondition(duck != nil && duck!.childNodes.count >= 5)
                        precondition(orbit.action(forKey: "parkDuckSwim") != nil)
                    }
                    guard let bank = pond.childNode(withName: "parkPondBank", recursively: false),
                          let bounds = bank.geometry?.boundingBox else {
                        preconditionFailure("missing collision bank")
                    }
                    // WalkCollision only visits park meshes that extend above
                    // 0.13; its current margin is 0.09 around rendered bounds.
                    let top = bank.convertPosition(bounds.max, to: root)
                    let left = bank.convertPosition(bounds.min, to: park).x
                    precondition(top.y > 0.13)
                    precondition(left - 0.09 > 0)
                }
                for (benchIndex, bench) in benches.enumerated() {
                    precondition(bench.name == "walkParkBench:\(Int(park.position.x)):\(Int(park.position.z)):\(benchIndex)")
                    precondition(abs(bench.position.z - (benchIndex == 0 ? -0.65 : 0.65)) < 0.0001)
                }
                for dx in -1...1 {
                    for dz in -1...1 {
                        precondition(!occupied.contains {
                            $0.x == Int(park.position.x) + dx && $0.y == Int(park.position.z) + dz
                        })
                    }
                }
                if seed == 0 {
                    var paused = snapshot
                    paused.isPaused = true
                    let pausedScene = SceneBuilder(snapshot: paused, style: .realistic).build()
                    precondition(pausedScene.isPaused)
                    precondition(pausedScene.rootNode.childNode(withName: "parkDuckOrbit", recursively: true)?
                        .action(forKey: "parkDuckSwim") != nil)
                    var frozen = snapshot
                    frozen.season.isPondFrozen = true
                    let frozenScene = SceneBuilder(snapshot: frozen, style: .realistic).build()
                    precondition(frozenScene.rootNode.childNode(withName: "decorativeParkDuck", recursively: true) != nil)
                    precondition(frozenScene.rootNode.childNode(withName: "parkDuckOrbit", recursively: true)?
                        .action(forKey: "parkDuckSwim") == nil)
                    let expected = parks.map { $0.name! }
                    for style in [VisualStyle.lowPoly, .cartoon] {
                        let other = SceneBuilder(snapshot: snapshot, style: style).build()
                        let otherParks = other.rootNode.childNodes.filter { $0.name?.hasPrefix("walkPark:") == true }
                        precondition(otherParks.map { $0.name! } == expected)
                        precondition(otherParks.map { $0.childNode(withName: "parkPond", recursively: false) != nil }
                            == parks.map { $0.childNode(withName: "parkPond", recursively: false) != nil })
                    }
                }
            }
        }
        print("Map scene checks passed")
    }
}
