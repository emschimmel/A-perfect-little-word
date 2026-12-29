import Foundation

extension GameEngine {
    func carriageJourney(from source: GridPoint, to destination: GridPoint,
                         purpose: World.Journey.Purpose) -> World.Journey? {
        guard let formerRoute = route(source, destination) else { return nil }
        return carriageJourney(from: source, to: destination,
                               formerTravelMinutes: formerRoute.minutes, purpose: purpose)
    }

    func carriageJourney(from source: GridPoint, to destination: GridPoint,
                         formerTravelMinutes: Double,
                         purpose: World.Journey.Purpose) -> World.Journey? {
        let roadCells = Set(world.roads).union([world.main.position])
        let blocked = StarterLayout.waterCells
            .union(world.houses.map(\.position))
            .union(world.buildings.map(\.position))
            .union(world.trainStation.map { [$0.position] } ?? [])
            .subtracting([world.main.position])
        let starts = carriageAccessPoints(for: source, roads: roadCells, blocked: blocked)
        let ends = carriageAccessPoints(for: destination, roads: roadCells, blocked: blocked)
        var busStopRoads = Set(world.busService?.stops.map(\.road) ?? [])
        if let service = world.busService { busStopRoads.insert(service.stationRoad) }
        var best: [GridPoint]?
        for start in starts {
            for end in ends where start != end {
                guard let plan = GridRoute.CarriageRoadPlan.make(
                    from: start, to: end, roads: roadCells, blocked: blocked,
                    formerTravelMinutes: formerTravelMinutes
                ) else { continue }
                if let current = best {
                    let candidateAtStop = busStopRoads.contains(end)
                    let currentAtStop = current.last.map { busStopRoads.contains($0) } ?? false
                    if candidateAtStop != currentAtStop {
                        if candidateAtStop { continue }
                        best = plan.points
                        continue
                    }
                    let candidateDistance = GridRoute.roadDistance(of: plan.points)
                    let currentDistance = GridRoute.roadDistance(of: current)
                    if candidateDistance > currentDistance + 1e-9 {
                        continue
                    }
                    if abs(candidateDistance - currentDistance) <= 1e-9 &&
                        !roadPathPrecedes(plan.points, current) {
                        continue
                    }
                }
                best = plan.points
            }
        }
        guard let points = best, points.count > 1, formerTravelMinutes.isFinite,
              formerTravelMinutes > 0 else { return nil }
        let edgeCount = points.count - 1
        let stepMinutes = Array(repeating: formerTravelMinutes / Double(edgeCount), count: edgeCount)
        return World.Journey(purpose: purpose, points: points, stepMinutes: stepMinutes)
    }

    /// D-595: a carriage return leg saved before D-595 but not yet started is
    /// a subsequent route. Keep its saved route (D-552) and scale its saved
    /// step times to the current pace when it starts; an already started leg
    /// or a leg planned under D-595 is returned unchanged.
    func currentPaceLeg(_ journey: World.Journey?) -> World.Journey? {
        guard var leg = journey, leg.walkingMinutesPerHouseWidth == nil,
              leg.next == 1, leg.remainingOnEdge == 0 else { return journey }
        let factor = Balance.walkingMinutesPerHouseWidth / Balance.legacyWalkingMinutesPerHouseWidth
        leg.stepMinutes = leg.stepMinutes?.map { $0 * factor }
        leg.walkingMinutesPerHouseWidth = Balance.walkingMinutesPerHouseWidth
        return leg
    }

    private func carriageAccessPoints(for position: GridPoint, roads: Set<GridPoint>,
                                      blocked: Set<GridPoint>) -> [GridPoint] {
        if roads.contains(position), !blocked.contains(position) { return [position] }
        let directions = [(0, -1), (-1, 0), (1, 0), (0, 1)]
        return directions.compactMap { dx, dy -> GridPoint? in
            let (x, xOverflow) = position.x.addingReportingOverflow(dx)
            let (y, yOverflow) = position.y.addingReportingOverflow(dy)
            guard !xOverflow, !yOverflow else { return nil }
            let point = GridPoint(x: x, y: y)
            return roads.contains(point) && !blocked.contains(point) ? point : nil
        }.sorted { $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y }
    }

    private func roadPathPrecedes(_ lhs: [GridPoint], _ rhs: [GridPoint]) -> Bool {
        for (a, b) in zip(lhs, rhs) {
            if a.y != b.y { return a.y < b.y }
            if a.x != b.x { return a.x < b.x }
        }
        return false
    }
}
