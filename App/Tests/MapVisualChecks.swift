// Standalone SceneKit checks; compile with SceneBuilder, Palette, FarmVisuals and GameCore.
import AppKit
import GameCore
import SceneKit

enum MapSceneView {
    static let initialZoom = 7.5
}

@main
struct MapVisualChecks {
    @MainActor static func main() {
        _ = NSApplication.shared
        for seed in 0..<20 {
            let snapshot = GameEngine(seed: UInt64(seed)).snapshot
            let scene = SceneBuilder(snapshot: snapshot, style: .realistic).build()
            let root = scene.rootNode
            let roads = root.childNodes.filter { $0.name == "road" && $0.geometry is SCNPlane }
            precondition(!roads.isEmpty)
            precondition(root.childNodes.contains { $0.name == "sidewalk" })
            precondition(root.childNodes.contains { $0.name == "sidewalkJoint" })
            let parks = root.childNodes.filter { $0.name?.hasPrefix("walkPark:") == true }
            precondition(!parks.isEmpty, "no park for seed \(seed)")
            let occupied = Set(snapshot.roads + snapshot.houses.map(\.position) +
                               snapshot.buildings.map(\.position) + snapshot.gatherables.map(\.position) +
                               [snapshot.castle.position])
            for park in parks {
                let benches = park.childNodes.filter { $0.name?.hasPrefix("walkParkBench:") == true }
                precondition(benches.count == 2)
                for dx in -1...1 {
                    for dz in -1...1 {
                        precondition(!occupied.contains {
                            $0.x == Int(park.position.x) + dx && $0.y == Int(park.position.z) + dz
                        })
                    }
                }
            }
        }
        print("Map scene checks passed")
    }
}
