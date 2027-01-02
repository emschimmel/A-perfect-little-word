import Foundation

/// Plans the bus-stop proposal's deterministic road loop. It does not mutate
/// the world; the service must persist a chosen route once a round starts.
enum BusRoute {
    struct Stop: Codable, Equatable, Sendable {
        let buildingID: ID
        let road: GridPoint
    }

    struct Leg: Codable, Sendable {
        /// Nil identifies the return to the station.
        let destinationBuildingID: ID?
        let points: [GridPoint]
        let travelMinutes: Double
    }

    struct Cache {
        let station: GridPoint
        let stops: [Stop]
        let roads: Set<GridPoint>
        let blocked: Set<GridPoint>
        let lastStopID: ID?
        let legs: [Leg]
        let reversedLegs: [Leg]
    }

    static func travelMinutes(on leg: Leg, distance: Double) -> Double {
        let totalDistance = GridRoute.roadDistance(of: leg.points)
        return totalDistance > 0 ? leg.travelMinutes * distance / totalDistance : 0
    }

    enum PlanningError: Error, Equatable {
        case invalidStation
        case duplicateBuildingID(ID)
        case unreachableStop(ID)
        case unreachableStation
    }

    /// The station's road component, using the same D-560 diagonal flank
    /// checks as GridRoute. Stop placement must not select a blocked or
    /// disconnected road and later claim that the bus can visit it.
    static func reachableRoads(from station: GridPoint, roads: Set<GridPoint>,
                               blocked: Set<GridPoint>) -> Set<GridPoint> {
        guard roads.contains(station), !blocked.contains(station) else { return [] }
        let directions = [(-1, -1), (0, -1), (1, -1), (-1, 0),
                          (1, 0), (-1, 1), (0, 1), (1, 1)]
        var reached: Set<GridPoint> = [station]
        var queue = [station]
        var index = 0
        while index < queue.count {
            let current = queue[index]
            index += 1
            for (dx, dy) in directions {
                let (x, ox) = current.x.addingReportingOverflow(dx)
                let (y, oy) = current.y.addingReportingOverflow(dy)
                guard !ox, !oy else { continue }
                let next = GridPoint(x: x, y: y)
                guard roads.contains(next), !blocked.contains(next), !reached.contains(next) else { continue }
                if dx != 0 && dy != 0 {
                    let horizontal = GridPoint(x: x, y: current.y)
                    let vertical = GridPoint(x: current.x, y: y)
                    guard roads.contains(horizontal), roads.contains(vertical),
                          !blocked.contains(horizontal), !blocked.contains(vertical) else { continue }
                }
                reached.insert(next)
                queue.append(next)
            }
        }
        return reached
    }

    static func plan(station: GridPoint, stops: [Stop], roads: Set<GridPoint>,
                     blocked: Set<GridPoint>, lastStopID: ID? = nil) throws -> [Leg] {
        guard roads.contains(station), !blocked.contains(station) else {
            throw PlanningError.invalidStation
        }
        let ordered = stops.sorted {
            if $0.road.y != $1.road.y { return $0.road.y < $1.road.y }
            if $0.road.x != $1.road.x { return $0.road.x < $1.road.x }
            return $0.buildingID < $1.buildingID
        }
        var ids: Set<ID> = []
        for stop in ordered {
            guard ids.insert(stop.buildingID).inserted else {
                throw PlanningError.duplicateBuildingID(stop.buildingID)
            }
        }

        let last = ordered.first { $0.buildingID == lastStopID }
        let regular = ordered.filter { $0.buildingID != lastStopID }
        let vertices = [station] + regular.map(\.road) + (last.map { [$0.road] } ?? [])
        let targetRoads = Set(vertices)
        var paths = Array(repeating: Array(repeating: [GridPoint](), count: vertices.count),
                          count: vertices.count)
        var distances = Array(repeating: Array(repeating: 0.0, count: vertices.count),
                              count: vertices.count)
        for i in vertices.indices {
            let found = GridRoute.roadPaths(from: vertices[i], to: targetRoads,
                                            roads: roads, blocked: blocked)
            for j in vertices.indices where j >= i {
                guard let path = found[vertices[j]] else {
                    if j == 0 { throw PlanningError.unreachableStation }
                    let stop = j <= regular.count ? regular[j - 1] : last!
                    throw PlanningError.unreachableStop(stop.buildingID)
                }
                paths[i][j] = path
                paths[j][i] = Array(path.reversed())
                distances[i][j] = GridRoute.roadDistance(of: path)
                distances[j][i] = distances[i][j]
            }
        }

        let count = regular.count
        let finish = last == nil ? 0 : count + 1
        var order: [Int] = []
        if count <= 9 {
            let full = (1 << count) - 1
            var memo: [Int: Double] = [:]
            var choice: [Int: Int] = [:]
            func shortest(from current: Int, visited: Int) -> Double {
                if visited == full { return distances[current][finish] + distances[finish][0] }
                let key = visited * (count + 1) + current
                if let value = memo[key] { return value }
                var best = Double.infinity
                for next in 1...count where visited & (1 << (next - 1)) == 0 {
                    let candidate = distances[current][next] +
                        shortest(from: next, visited: visited | (1 << (next - 1)))
                    if candidate < best {
                        best = candidate
                        choice[key] = next
                    }
                }
                memo[key] = best
                return best
            }
            _ = shortest(from: 0, visited: 0)
            var current = 0, visited = 0
            while visited != full {
                let key = visited * (count + 1) + current
                guard let next = choice[key] else { throw PlanningError.unreachableStation }
                order.append(next)
                visited |= 1 << (next - 1)
                current = next
            }
        } else {
            var remaining = Array(1...count)
            var current = 0
            while !remaining.isEmpty {
                let index = remaining.indices.min {
                    distances[current][remaining[$0]] < distances[current][remaining[$1]]
                }!
                current = remaining.remove(at: index)
                order.append(current)
            }
            // Bounded 2-opt improves the greedy loop without exponential work.
            for _ in 0..<3 {
                var improved = false
                for i in order.indices {
                    for j in (i + 1)..<order.count {
                        let before = i == 0 ? 0 : order[i - 1]
                        let after = j + 1 == order.count ? finish : order[j + 1]
                        if distances[before][order[j]] + distances[order[i]][after] <
                            distances[before][order[i]] + distances[order[j]][after] {
                            let segment = Array(order[i...j].reversed())
                            order.replaceSubrange(i...j, with: segment)
                            improved = true
                        }
                    }
                }
                if !improved { break }
            }
        }
        if last != nil { order.append(finish) }
        order.append(0)

        var legs: [Leg] = []
        var visited: Set<ID> = []
        var current = 0
        var pending = [station]
        for destination in order {
            let path = paths[current][destination]
            for (pointIndex, point) in path.enumerated() {
                if pointIndex > 0 { pending.append(point) }
                for stop in ordered where stop.road == point && !visited.contains(stop.buildingID) {
                    if stop.buildingID == lastStopID && destination != finish { continue }
                    visited.insert(stop.buildingID)
                    legs.append(Leg(destinationBuildingID: stop.buildingID, points: pending,
                                    travelMinutes: travelMinutes(distance: GridRoute.roadDistance(of: pending))))
                    pending = [point]
                }
            }
            current = destination
        }
        legs.append(Leg(destinationBuildingID: nil, points: pending,
                        travelMinutes: travelMinutes(distance: GridRoute.roadDistance(of: pending))))
        return legs
    }

    static func reversed(_ legs: [Leg], stops: [Stop], firstStopID: ID?) -> [Leg] {
        let reversedLegs = legs.indices.reversed().map { index in
            Leg(destinationBuildingID: index == 0 ? nil : legs[index - 1].destinationBuildingID,
                points: Array(legs[index].points.reversed()), travelMinutes: legs[index].travelMinutes)
        }
        guard let start = reversedLegs.first?.points.first else { return reversedLegs }
        var path = [start]
        for leg in reversedLegs { path.append(contentsOf: leg.points.dropFirst()) }
        let first = firstStopID.flatMap { id in stops.contains { $0.buildingID == id } ? id : nil }
        let ordered = stops.sorted {
            if ($0.buildingID == first) != ($1.buildingID == first) {
                return $0.buildingID == first
            }
            return $0.buildingID < $1.buildingID
        }
        var visited: Set<ID> = []
        var result: [Leg] = []
        var pending = [start]
        for (index, point) in path.enumerated() {
            if index > 0 { pending.append(point) }
            for stop in ordered where stop.road == point && !visited.contains(stop.buildingID) {
                if let first, !visited.contains(first), stop.buildingID != first { continue }
                visited.insert(stop.buildingID)
                result.append(Leg(destinationBuildingID: stop.buildingID, points: pending,
                                  travelMinutes: travelMinutes(distance: GridRoute.roadDistance(of: pending))))
                pending = [point]
            }
        }
        result.append(Leg(destinationBuildingID: nil, points: pending,
                          travelMinutes: travelMinutes(distance: GridRoute.roadDistance(of: pending))))
        return result
    }

    static func travelMinutes(distance: Double) -> Double {
        distance * Balance.walkingMinutesPerHouseWidth * Balance.roadTravelMultiplier /
            Balance.busSpeedRelativeToWalking
    }
}
