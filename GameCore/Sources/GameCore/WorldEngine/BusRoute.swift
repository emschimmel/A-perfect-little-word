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
                     blocked: Set<GridPoint>) throws -> [Leg] {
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

        var remaining = ordered
        var current = station
        var legs: [Leg] = []
        while !remaining.isEmpty {
            var best: (index: Int, points: [GridPoint], distance: Double)?
            for (index, stop) in remaining.enumerated() {
                guard let points = GridRoute.roadCells(from: current, to: stop.road,
                                                       roads: roads, blocked: blocked) else { continue }
                let distance = GridRoute.roadDistance(of: points)
                // Equal distances keep the coordinate/ID order established above.
                if let currentBest = best, distance >= currentBest.distance { continue }
                best = (index, points, distance)
            }
            guard let best else {
                throw PlanningError.unreachableStop(remaining[0].buildingID)
            }
            let stop = remaining.remove(at: best.index)
            legs.append(Leg(destinationBuildingID: stop.buildingID, points: best.points,
                            travelMinutes: travelMinutes(distance: best.distance)))
            current = stop.road
        }
        guard let home = GridRoute.roadCells(from: current, to: station, roads: roads, blocked: blocked) else {
            throw PlanningError.unreachableStation
        }
        legs.append(Leg(destinationBuildingID: nil, points: home,
                        travelMinutes: travelMinutes(distance: GridRoute.roadDistance(of: home))))
        return legs
    }

    private static func travelMinutes(distance: Double) -> Double {
        distance * Balance.walkingMinutesPerHouseWidth * Balance.roadTravelMultiplier /
            Balance.busSpeedRelativeToWalking
    }
}
