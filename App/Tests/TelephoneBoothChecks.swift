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
        let castle = snapshot.castle.position
        func point(_ x: Int, _ y: Int) -> GridPoint {
            var p = castle
            p.x += x
            p.y += y
            return p
        }
        snapshot.houses = []
        snapshot.buildings = []
        snapshot.gatherables = []
        snapshot.squareCells = []
        snapshot.roads = (0..<30).map { point($0 - 15, 20) }
        let distributed = TelephoneBoothLayout.positions(in: snapshot)
        precondition(distributed.count == 3)
        for (index, booth) in distributed.enumerated() {
            precondition(distributed.dropFirst(index + 1).allSatisfy {
                hypot(Double(booth.road.x - $0.road.x), Double(booth.road.y - $0.road.y)) >= 3
            })
        }
        snapshot.roads.reverse()
        precondition(TelephoneBoothLayout.positions(in: snapshot) == distributed)
        let unused = snapshot.roads.first { road in !distributed.contains { $0.road == road } }!
        snapshot.roads.removeAll { $0 == unused }
        precondition(TelephoneBoothLayout.positions(in: snapshot) == distributed)
        snapshot.roads = [point(0, 20), point(1, 20), point(2, 20)]
        precondition(TelephoneBoothLayout.positions(in: snapshot).count == 3)
        snapshot.roads = [point(0, 20)]
        snapshot.gatherables = Array(GameEngine(seed: 12).snapshot.gatherables.prefix(4))
        precondition(snapshot.gatherables.count == 4)
        for (index, direction) in [(0, -1), (1, 0), (0, 1), (-1, 0)].enumerated() {
            snapshot.gatherables[index].position = point(direction.0, 20 + direction.1)
        }
        precondition(TelephoneBoothLayout.positions(in: snapshot).isEmpty)
        snapshot.gatherables = []
        snapshot.roads = (-16 ... -8).map { point($0, 12) } +
                         (8...12).map { point($0, 7) } +
                         (0...6).map { point($0, 20) }
        snapshot.squareCells = [point(0, 20)]
        let fixedScenery = TelephoneBoothLayout.positions(in: snapshot)
        precondition(!fixedScenery.isEmpty)
        for booth in fixedScenery {
            let x = Double(booth.road.x - castle.x) + Double(booth.offsetX) * PedestrianRouteProjection.sidewalkOffset
            let y = Double(booth.road.y - castle.y) + Double(booth.offsetY) * PedestrianRouteProjection.sidewalkOffset
            precondition(abs(x + 12) > 3.265 || abs(y - 12) > 1.965)
            precondition(abs(x - 10) > 1.565 || abs(y - 7) > 1.365)
            precondition(!snapshot.squareCells.contains(booth.road))
        }
        snapshot.season.hasSnowCover.toggle()
        precondition(TelephoneBoothLayout.positions(in: snapshot) == fixedScenery)
        print("Telephone booth checks passed")
    }
}
