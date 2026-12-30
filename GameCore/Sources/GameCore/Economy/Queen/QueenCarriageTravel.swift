import Foundation

extension GameEngine {
    func prepareQueenReturnBridge(next: GridPoint, usesCarriage: Bool,
                                  requested: inout Bool) -> Bool {
        let castle = world.main.position
        let (offset, overflow) = next.y.subtractingReportingOverflow(castle.y)
        let carriageApproach = usesCarriage && next.x == castle.x &&
            !overflow && (1...2).contains(offset)
        guard next == castle || carriageApproach else { return true }
        if !requested || (usesCarriage && (world.castleBridge.state == .closed ||
                                           world.castleBridge.state == .closing ||
                                           (next == castle && world.castleBridge.state == .open))) {
            triggerCastleBridge()
            requested = true
        }
        return world.castleBridge.state == .open
    }

    func carriageJourney(from source: GridPoint, to destination: GridPoint,
                         purpose: World.Journey.Purpose) -> World.Journey? {
        guard let formerRoute = route(source, destination) else { return nil }
        return carriageJourney(from: source, to: destination,
                               formerTravelMinutes: formerRoute.minutes, purpose: purpose)
    }

    func carriageJourney(from source: GridPoint, to destination: GridPoint,
                         formerTravelMinutes: Double,
                         purpose: World.Journey.Purpose) -> World.Journey? {
        guard source != destination else { return nil }
        let roadCells = Set(world.roads).union([world.main.position])
        let blocked = StarterLayout.waterCells
            .union(world.houses.map(\.position))
            .union(world.buildings.map(\.position))
            .union(world.trainStation.map { [$0.position] } ?? [])
            .subtracting([world.main.position])
        let castle = world.main.position
        let usesBridge = source == castle || destination == castle
        var bridgeApproach: [GridPoint] = []
        if usesBridge {
            // D-551: keep the complete carriage straight until it has cleared
            // the drawbridge and bank. Existing saved legs are not replanned.
            for offset in 0...3 {
                let (y, overflow) = castle.y.addingReportingOverflow(offset)
                guard !overflow else { return nil }
                let point = GridPoint(x: castle.x, y: y)
                guard roadCells.contains(point), !blocked.contains(point) else { return nil }
                bridgeApproach.append(point)
            }
        }
        let roadNetwork = usesBridge ? roadCells.subtracting(bridgeApproach.dropLast()) : roadCells
        let starts = source == castle ? [bridgeApproach[3]] :
            carriageAccessPoints(for: source, roads: roadNetwork, blocked: blocked)
        let ends = destination == castle ? [bridgeApproach[3]] :
            carriageAccessPoints(for: destination, roads: roadNetwork, blocked: blocked)
        var busStopRoads = Set(world.busService?.stops.map(\.road) ?? [])
        if let service = world.busService { busStopRoads.insert(service.stationRoad) }
        var best: [GridPoint]?
        for start in starts {
            for end in ends {
                guard let roadPath = GridRoute.roadCells(from: start, to: end,
                                                         roads: roadNetwork, blocked: blocked) else { continue }
                let points = (source == castle ? Array(bridgeApproach.dropLast()) : []) +
                    roadPath +
                    (destination == castle ? Array(bridgeApproach.dropLast().reversed()) : [])
                guard points.count > 1 else { continue }
                if let current = best {
                    let candidateAtStop = points.last.map { busStopRoads.contains($0) } ?? false
                    let currentAtStop = current.last.map { busStopRoads.contains($0) } ?? false
                    if candidateAtStop != currentAtStop {
                        if candidateAtStop { continue }
                        best = points
                        continue
                    }
                    let candidateDistance = GridRoute.roadDistance(of: points)
                    let currentDistance = GridRoute.roadDistance(of: current)
                    if candidateDistance > currentDistance + 1e-9 {
                        continue
                    }
                    if abs(candidateDistance - currentDistance) <= 1e-9 &&
                        !roadPathPrecedes(points, current) {
                        continue
                    }
                }
                best = points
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
