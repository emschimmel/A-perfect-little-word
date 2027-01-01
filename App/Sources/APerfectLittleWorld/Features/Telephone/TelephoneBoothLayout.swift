import GameCore
import Foundation

enum TelephoneBoothLayout {
    final class Cache {
        private var generation: Int?
        private var scope: String?
        private var lastPositions: [TelephoneBoothPosition] = []

        func positions(in snapshot: WorldSnapshot, generation: Int,
                       scope: String? = nil) -> [TelephoneBoothPosition] {
            if self.generation != generation || self.scope != scope {
                self.generation = generation
                self.scope = scope
                lastPositions = []
            }
            lastPositions = TelephoneBoothLayout.positions(in: snapshot, keeping: lastPositions)
            return lastPositions
        }
    }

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
        position(named: name, among: positions(in: snapshot))
    }

    static func position(named name: String, among positions: [TelephoneBoothPosition]) -> TelephoneBoothPosition? {
        positions.first {
            name == "telephoneBooth:\($0.road.x):\($0.road.y)"
        }
    }

    static func positions(in snapshot: WorldSnapshot) -> [TelephoneBoothPosition] {
        positions(in: snapshot, keeping: [])
    }

    private static func positions(in snapshot: WorldSnapshot,
                                  keeping previous: [TelephoneBoothPosition]) -> [TelephoneBoothPosition] {
        let roads = Set(snapshot.roads)
        let squares = Set(snapshot.squareCells)
        let occupied = Set(snapshot.houses.map(\.position) + snapshot.buildings.map(\.position) +
                           snapshot.gatherables.map(\.position) +
                           snapshot.squareCells + snapshot.squareFootpaths +
                           snapshot.castleClearance +
                           [snapshot.castle.position]).union(BusStationLayout.footprint(in: snapshot))
        let lamps = Set(StreetLampLayout.positions(in: snapshot))
        let busStops = Set((snapshot.busService?.stops ?? []).map {
            SidewalkLocation(road: $0.road, offsetX: $0.offsetX, offsetY: $0.offsetY)
        })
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
                let location = TelephoneBoothPosition(road: road, offsetX: x, offsetY: y)
                if !roads.contains(adjacent) && !occupied.contains(adjacent) &&
                    !lamps.contains(location) && !busStops.contains(location) &&
                    !MeadowAccess.obstructs(location, in: snapshot) &&
                    avoidsFixedScenery(road: road, dx: x, dy: y, castle: snapshot.castle.position) {
                    return location
                }
            }
            return nil
        }
        let desired = min(5, 3 + (snapshot.houses.count + snapshot.buildings.count) / 10)
        var result = Array(previous.filter { candidates.contains($0) }.prefix(desired))
        while result.count < desired {
            let remaining = candidates.filter { !result.contains($0) }
            guard !remaining.isEmpty else { break }
            guard !result.isEmpty else {
                result.append(remaining[0])
                continue
            }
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
    let booth: TelephoneBoothPosition?
    let gameGeneration: Int
    let participantID: String?
    private let layoutCache: TelephoneBoothLayout.Cache?

    init(booth: TelephoneBoothPosition?, gameGeneration: Int,
         layoutCache: TelephoneBoothLayout.Cache? = nil, participantID: String? = nil) {
        self.booth = booth
        self.gameGeneration = gameGeneration
        self.layoutCache = layoutCache
        self.participantID = participantID
    }

    func isAvailable(in snapshot: WorldSnapshot, generation: Int) -> Bool {
        guard gameGeneration == generation, !snapshot.isGameOver else { return false }
        guard let booth else { return participantID == nil }
        let positions = layoutCache?.positions(in: snapshot, generation: generation, scope: participantID) ??
            TelephoneBoothLayout.positions(in: snapshot)
        return positions.contains(booth)
    }

    func canCall(_ id: ID, in snapshot: WorldSnapshot, generation: Int) -> Bool {
        isAvailable(in: snapshot, generation: generation) &&
            canContinue(id, in: snapshot, generation: generation)
    }

    func canContinue(_ id: ID, in snapshot: WorldSnapshot, generation: Int) -> Bool {
        guard gameGeneration == generation, !snapshot.isGameOver else { return false }
        return TelephoneBoothLayout.callableAdults(in: snapshot).contains { $0.id == id }
    }

    /// Only a successfully begun, still-current telephone conversation gets a pose.
    func activeResidentID(selectedID: ID?, begunID: ID?, in snapshot: WorldSnapshot,
                          generation: Int, walking: Bool) -> ID? {
        guard walking, let id = selectedID, id == begunID,
              canContinue(id, in: snapshot, generation: generation) else { return nil }
        return id
    }
}
