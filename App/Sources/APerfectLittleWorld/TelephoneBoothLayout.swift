import GameCore
import Foundation

struct TelephoneBoothPosition: Equatable {
    let road: GridPoint
    let offsetX: Int
    let offsetY: Int
}

enum TelephoneBoothLayout {
    static func positions(in snapshot: WorldSnapshot) -> [TelephoneBoothPosition] {
        let roads = Set(snapshot.roads)
        let squares = Set(snapshot.squareCells)
        let occupied = Set(snapshot.houses.map(\.position) + snapshot.buildings.map(\.position) +
                           snapshot.gatherables.map(\.position) + [snapshot.castle.position])
        let ordered = snapshot.roads.sorted { $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y }
        let candidates = ordered.compactMap { road -> TelephoneBoothPosition? in
            let dx = abs(Double(road.x - snapshot.castle.position.x))
            let dz = abs(Double(road.y - snapshot.castle.position.y))
            guard !squares.contains(road), !occupied.contains(road),
                  hypot(max(0, dx - 0.5), max(0, dz - 0.5)) >= 0.85 else { return nil }
            for (x, y) in [(0, -1), (1, 0), (0, 1), (-1, 0)] {
                var adjacent = road
                adjacent.x += x
                adjacent.y += y
                if !roads.contains(adjacent) && !occupied.contains(adjacent) {
                    return TelephoneBoothPosition(road: road, offsetX: x, offsetY: y)
                }
            }
            return nil
        }
        let desired = min(5, 3 + (snapshot.houses.count + snapshot.buildings.count) / 10)
        let count = min(desired, candidates.count)
        guard count > 1 else { return Array(candidates.prefix(count)) }
        return (0..<count).map { candidates[$0 * (candidates.count - 1) / (count - 1)] }
    }

    static func callableAdults(in snapshot: WorldSnapshot) -> [WorkerView] {
        snapshot.workers.filter { !$0.isDead && $0.kind == .adult }.sorted { $0.id < $1.id }
    }
}
