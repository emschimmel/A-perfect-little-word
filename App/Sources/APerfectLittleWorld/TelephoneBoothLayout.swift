import GameCore
import Foundation

enum TelephoneBoothLayout {
    // Stable across processes (unlike Swift's randomized Hasher). This ranks
    // road cells independently of their position in the snapshot arrays.
    private static func priority(_ point: GridPoint) -> UInt64 {
        var value = UInt64(truncatingIfNeeded: point.x) &* 0x9e3779b97f4a7c15
        value ^= UInt64(truncatingIfNeeded: point.y) &* 0xbf58476d1ce4e5b9
        value ^= value >> 30
        value = value &* 0xbf58476d1ce4e5b9
        value ^= value >> 27
        value = value &* 0x94d049bb133111eb
        return value ^ (value >> 31)
    }

    /// SceneBuilder's fixed, presentation-only pond and winter vignette do not
    /// occupy snapshot cells. Reserve their full footprints in every season so
    /// a booth cannot appear inside them or jump when the weather changes.
    private static func avoidsFixedScenery(road: GridPoint, dx: Int, dy: Int,
                                           castle: GridPoint) -> Bool {
        let x = Double(road.x) + Double(dx) * PedestrianRouteProjection.sidewalkOffset - Double(castle.x)
        let y = Double(road.y) + Double(dy) * PedestrianRouteProjection.sidewalkOffset - Double(castle.y)
        let halfWidth = 0.065
        let intersectsPond = abs(x + 12) <= 3.2 + halfWidth &&
                             abs(y - 12) <= 1.9 + halfWidth
        let intersectsWinterScenery = abs(x - 10) <= 1.5 + halfWidth &&
                                      abs(y - 7) <= 1.3 + halfWidth
        return !intersectsPond && !intersectsWinterScenery
    }

    static func position(named name: String, in snapshot: WorldSnapshot) -> TelephoneBoothPosition? {
        positions(in: snapshot).first {
            name == "telephoneBooth:\($0.road.x):\($0.road.y)"
        }
    }

    static func positions(in snapshot: WorldSnapshot) -> [TelephoneBoothPosition] {
        let roads = Set(snapshot.roads)
        let squares = Set(snapshot.squareCells)
        let occupied = Set(snapshot.houses.map(\.position) + snapshot.buildings.map(\.position) +
                           snapshot.gatherables.map(\.position) +
                           [snapshot.castle.position])
        let lamps = Set(StreetLampLayout.positions(in: snapshot))
        let ordered = roads.sorted {
            let a = priority($0), b = priority($1)
            if a != b { return a < b }
            return $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y
        }
        let candidates = ordered.compactMap { road -> TelephoneBoothPosition? in
            let dx = abs(Double(road.x - snapshot.castle.position.x))
            let dz = abs(Double(road.y - snapshot.castle.position.y))
            guard !squares.contains(road), !occupied.contains(road),
                  hypot(max(0, dx - 0.5), max(0, dz - 0.5)) >= 0.85 else { return nil }
            for (x, y) in [(0, -1), (1, 0), (0, 1), (-1, 0)] {
                var adjacent = road
                adjacent.x += x
                adjacent.y += y
                if !roads.contains(adjacent) && !occupied.contains(adjacent) &&
                    !lamps.contains(.init(road: road, offsetX: x, offsetY: y)) &&
                    avoidsFixedScenery(road: road, dx: x, dy: y, castle: snapshot.castle.position) {
                    return TelephoneBoothPosition(road: road, offsetX: x, offsetY: y)
                }
            }
            return nil
        }
        let desired = min(5, 3 + (snapshot.houses.count + snapshot.buildings.count) / 10)
        // Farthest-first selection spreads sites across the road network.
        // Priority breaks ties and a larger count extends the same prefix.
        guard let first = candidates.first else { return [] }
        var result = [first]
        while result.count < desired {
            let remaining = candidates.filter { !result.contains($0) }
            guard let next = remaining.max(by: { a, b in
                func distance(_ candidate: TelephoneBoothPosition) -> Double {
                    result.map {
                        hypot(Double(candidate.road.x) - Double($0.road.x),
                              Double(candidate.road.y) - Double($0.road.y))
                    }.min() ?? 0
                }
                let left = distance(a), right = distance(b)
                if left != right { return left < right }
                return priority(a.road) > priority(b.road)
            }) else { break }
            result.append(next)
        }
        return result
    }

    static func callableAdults(in snapshot: WorldSnapshot) -> [WorkerView] {
        snapshot.workers.filter { !$0.isDead && $0.kind == .adult }.sorted { $0.id < $1.id }
    }
}

/// A selection is bound to the rendered booth and to the game that produced it.
struct TelephoneCallContext {
    let booth: TelephoneBoothPosition
    let gameGeneration: Int

    func isAvailable(in snapshot: WorldSnapshot, generation: Int) -> Bool {
        gameGeneration == generation && !snapshot.isGameOver &&
            TelephoneBoothLayout.positions(in: snapshot).contains(booth)
    }

    func canCall(_ id: ID, in snapshot: WorldSnapshot, generation: Int) -> Bool {
        isAvailable(in: snapshot, generation: generation) &&
            TelephoneBoothLayout.callableAdults(in: snapshot).contains { $0.id == id }
    }

    /// Only a successfully begun, still-current telephone conversation gets a pose.
    func activeResidentID(selectedID: ID?, begunID: ID?, in snapshot: WorldSnapshot,
                          generation: Int, walking: Bool) -> ID? {
        guard walking, let id = selectedID, id == begunID,
              canCall(id, in: snapshot, generation: generation) else { return nil }
        return id
    }
}
