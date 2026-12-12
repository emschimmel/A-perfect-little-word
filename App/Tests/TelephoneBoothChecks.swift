// Standalone checks; compile alongside TelephoneBoothLayout.swift and GameCore.
import Foundation
import GameCore

@main
struct TelephoneBoothChecks {
    static func main() {
        for seed in 0..<20 {
            let snapshot = GameEngine(seed: UInt64(seed)).snapshot
            let positions = TelephoneBoothLayout.positions(in: snapshot)
            precondition((3...5).contains(positions.count))
            precondition(positions == TelephoneBoothLayout.positions(in: snapshot))
            precondition(Set(positions.map(\.road)).count == positions.count)
            for position in positions {
                precondition(snapshot.roads.contains(position.road))
                precondition(!snapshot.squareCells.contains(position.road))
                var neighbor = position.road
                neighbor.x += position.offsetX
                neighbor.y += position.offsetY
                precondition(!snapshot.roads.contains(neighbor))
                precondition(!snapshot.houses.contains { $0.position == neighbor })
                precondition(!snapshot.buildings.contains { $0.position == neighbor })
                precondition(!snapshot.gatherables.contains { $0.position == neighbor })
            }
            let adults = TelephoneBoothLayout.callableAdults(in: snapshot)
            precondition(adults.allSatisfy { $0.kind == .adult && !$0.isDead })
            precondition(adults.map(\.id) == adults.map(\.id).sorted())
        }
        var snapshot = MockWorldSnapshot.make()
        snapshot.workers[0].isDead = true
        snapshot.workers[1].kind = .child
        let adults = TelephoneBoothLayout.callableAdults(in: snapshot)
        precondition(!adults.contains { $0.id == snapshot.workers[0].id || $0.id == snapshot.workers[1].id })
        print("Telephone booth checks passed")
    }
}
