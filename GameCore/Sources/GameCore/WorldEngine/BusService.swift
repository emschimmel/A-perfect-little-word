import Foundation

extension World {
    var busStopTargets: [(id: ID, position: GridPoint)] {
        houses.map { ($0.id, $0.position) } +
            buildings.filter { [.school, .market, .farmPlants, .farmAnimals].contains($0.type) }
                .map { ($0.id, $0.position) } +
            (trainStation.map { [($0.id, $0.position)] } ?? [])
    }

    var liveBusStopIDs: Set<ID> {
        Set(busStopTargets.map(\.id))
    }

    struct BusService: Codable, Sendable {
        struct Stop: Codable, Equatable, Sendable {
            var buildingID: ID
            var road: GridPoint
            var offsetX: Int
            var offsetY: Int
        }

        enum Phase: String, Codable, Sendable { case parked, travelling, waiting }

        struct Vehicle: Codable, Sendable {
            var phase: Phase = .parked
            var legs: [BusRoute.Leg] = []
            var legIndex = 0
            var edgeIndex = 0
            var edgeElapsed = 0.0
            var waitRemaining = 0.0
            var roundStopWaitMinutes: Int? = nil
        }

        var station: GridPoint
        var stationRoad: GridPoint
        var stops: [Stop]
        var phase: Phase = .parked
        var legs: [BusRoute.Leg] = []
        var legIndex = 0
        var edgeIndex = 0
        var edgeElapsed = 0.0
        var waitRemaining = 0.0
        var roundStopWaitMinutes: Int? = nil
        var secondBus: Vehicle? = nil

        var vehicle: Vehicle {
            get {
                .init(phase: phase, legs: legs, legIndex: legIndex, edgeIndex: edgeIndex,
                      edgeElapsed: edgeElapsed, waitRemaining: waitRemaining,
                      roundStopWaitMinutes: roundStopWaitMinutes)
            }
            set {
                phase = newValue.phase
                legs = newValue.legs
                legIndex = newValue.legIndex
                edgeIndex = newValue.edgeIndex
                edgeElapsed = newValue.edgeElapsed
                waitRemaining = newValue.waitRemaining
                roundStopWaitMinutes = newValue.roundStopWaitMinutes
            }
        }

        func forVehicle(_ index: Int) -> BusService? {
            guard index == 0 || index == 1 else { return nil }
            guard index == 1 else { return self }
            guard let secondBus else { return nil }
            var result = self
            result.vehicle = secondBus
            return result
        }

        var activeStopWaitMinutes: Int {
            roundStopWaitMinutes ?? Balance.legacyBusStopWaitMinutes
        }

        var stationFootprint: Set<GridPoint> {
            let dx = station.x - stationRoad.x
            let dy = station.y - stationRoad.y
            return Set((-1...1).map {
                GridPoint(x: station.x - dy * $0, y: station.y + dx * $0)
            })
        }
    }

    func busServiceView() -> BusServiceView? {
        guard let service = busService else { return nil }
        var result = busServiceView(service: service, busIndex: 0)
        if let second = service.forVehicle(1) {
            let view = busServiceView(service: second, busIndex: 1)
            result.secondBus = .init(position: view.position, route: view.route,
                routeProgress: view.routeProgress, routeStepMinutes: view.routeStepMinutes,
                waitingMinutes: view.waitingMinutes, passengerIDs: view.passengerIDs ?? [])
        }
        return result
    }

    func busServiceView(service: BusService, busIndex: Int) -> BusServiceView {
        var stops = service.stops.map {
            BusStopView(buildingID: $0.buildingID, road: $0.road,
                        offsetX: $0.offsetX, offsetY: $0.offsetY)
        }
        // Bus station is also a stop/destination.
        let dx = service.station.x - service.stationRoad.x
        let dy = service.station.y - service.stationRoad.y
        stops.append(BusStopView(buildingID: 0, road: service.stationRoad, offsetX: dx, offsetY: dy, isStation: true))
        var position = service.station
        var route: [GridPoint] = []
        var steps: [Double] = []
        var progress = 0.0
        if service.legs.indices.contains(service.legIndex) {
            let leg = service.legs[service.legIndex]
            if leg.points.indices.contains(service.edgeIndex) {
                position = leg.points[service.edgeIndex]
                if service.phase == .travelling {
                    route = Array(leg.points[service.edgeIndex...])
                    steps = zip(route, route.dropFirst()).map { a, b in
                        let distance = a.x != b.x && a.y != b.y ? sqrt(2.0) : 1.0
                        return BusRoute.travelMinutes(on: leg, distance: distance)
                    }
                    if let first = steps.first {
                        progress = min(max(service.edgeElapsed / first, 0), 1)
                    }
                } else if service.phase == .waiting, service.edgeIndex > 0 {
                    route = Array(leg.points[(service.edgeIndex - 1)...service.edgeIndex])
                    steps = zip(route, route.dropFirst()).map { a, b in
                        let distance = a.x != b.x && a.y != b.y ? sqrt(2.0) : 1.0
                        return BusRoute.travelMinutes(on: leg, distance: distance)
                    }
                    progress = 1
                }
            }
        }
        return BusServiceView(station: service.station, stationRoad: service.stationRoad,
            stops: stops, position: position, route: route, routeProgress: progress,
            routeStepMinutes: steps, waitingMinutes: service.waitRemaining,
            passengerIDs: people.filter {
                !$0.isDead && $0.residentBusTrip?.phase == .riding &&
                    ($0.residentBusTrip?.busIndex ?? 0) == busIndex
            }
                .map(\.id).sorted())
    }
}

extension GameEngine {
    var busRouteBlockedCells: Set<GridPoint> {
        blockedCells.union(world.squareCells).union(world.squareFootpaths ?? [])
    }

    func plannedBusRound(service: World.BusService, stops: [World.BusService.Stop],
                         busIndex: Int) throws -> [BusRoute.Leg] {
        let routeStops = stops.map { BusRoute.Stop(buildingID: $0.buildingID, road: $0.road) }
        let roads = Set(world.roads).union([service.station])
        let blocked = busRouteBlockedCells
        let lastStopID = world.trainStation?.id
        if let cached = cachedBusRoute, cached.station == service.station,
           cached.stops == routeStops, cached.roads == roads,
           cached.blocked == blocked, cached.lastStopID == lastStopID {
            return busIndex == 1 ? cached.reversedLegs : cached.legs
        }
        let forward = try BusRoute.plan(station: service.station, stops: routeStops,
                                        roads: roads, blocked: blocked, lastStopID: lastStopID)
        let reverse = BusRoute.reversed(forward, stops: routeStops, firstStopID: lastStopID)
        cachedBusRoute = .init(station: service.station, stops: routeStops, roads: roads,
                               blocked: blocked, lastStopID: lastStopID,
                               legs: forward, reversedLegs: reverse)
        return busIndex == 1 ? reverse : forward
    }

    private func feastStop(for buildingID: ID?, service: World.BusService) -> World.BusService.Stop {
        if let buildingID, let stop = service.stops.first(where: { $0.buildingID == buildingID }) {
            return stop
        }
        return .init(buildingID: 0, road: service.stationRoad,
            offsetX: service.station.x - service.stationRoad.x,
            offsetY: service.station.y - service.stationRoad.y)
    }

    private func retargetBusPassengersForFeast(to stop: World.BusService.Stop, busIndex: Int) {
        for i in world.people.indices where world.people[i].residentBusTrip?.phase == .riding &&
            (world.people[i].residentBusTrip?.busIndex ?? 0) == busIndex {
            world.people[i].residentBusTrip?.destinationStopID = stop.buildingID
        }
        if case .bus(var action) = world.visitorAction, action.phase == .riding &&
            (action.busIndex ?? 0) == busIndex {
            action.destinationStopID = stop.buildingID
            world.visitorAction = .bus(action)
        } else if case .bus(let action) = world.visitorAction, action.phase == .waiting {
            world.visitorAction = nil
        }
        if var remote = world.remoteVisitorBusActions {
            for index in remote.indices where remote[index].action.phase == .riding &&
                (remote[index].action.busIndex ?? 0) == busIndex {
                remote[index].action.destinationStopID = stop.buildingID
            }
            remote.removeAll { $0.action.phase == .waiting }
            world.remoteVisitorBusActions = remote
        }
    }

    /// Persistent or placed obstacles shared by bus placement and fair-site checks.
    func busFixedOccupiedCells() -> Set<GridPoint> {
        var occupied = StarterLayout.waterCells
        occupied.formUnion([world.main.position] + world.houses.map(\.position) +
                           world.buildings.map(\.position) + world.gatherables.map(\.position))
        if let station = world.trainStation { occupied.insert(station.position) }
        occupied.formUnion((world.meadows ?? []).map(\.position))
        if let hotel = world.hotel { occupied.insert(hotel.position) }
        occupied.formUnion(world.squareCells)
        occupied.formUnion(world.squareFootpaths ?? [])
        if world.squareFootpaths != nil {
            occupied.formUnion(StarterLayout.castleBuffer(around: world.main.position))
        }
        if let hunt = world.scavengerHuntState {
            occupied.formUnion(hunt.searchItems.compactMap { $0.buildingID == nil ? $0.position : nil })
        }
        if let project = world.firstMarketProject { occupied.insert(project.building.position) }
        for project in world.allConstructionProjects where project.isNew { occupied.insert(project.building.position) }
        return occupied
    }

    func busOccupiedCells() -> Set<GridPoint> {
        var occupied = busFixedOccupiedCells()
        occupied.formUnion(world.people.compactMap(\.position))
        for journey in world.people.compactMap(\.journey) { occupied.formUnion(journey.points) }
        occupied.formUnion(world.cats.map(\.position))
        occupied.formUnion(world.mice.map(\.position))
        let animalJourneys = world.cats.compactMap(\.journey) + world.mice.compactMap(\.journey) +
            world.coops.flatMap { ($0.foragingGroups ?? []).compactMap(\.nestJourney) }
        for journey in animalJourneys { occupied.formUnion(journey.points) }
        for coop in world.coops {
            occupied.formUnion((coop.foragingGroups ?? []).map(\.position))
            occupied.formUnion((coop.insideLayingGroups ?? []).map(\.position))
        }
        for trip in [world.queenMarketTrip?.journey, world.queenVisitTrip?.journey].compactMap({ $0 }) {
            occupied.formUnion(trip.points)
        }
        if let journey = world.queenVisitTrip?.returnJourney { occupied.formUnion(journey.points) }
        if let position = world.queenMarketTrip?.position { occupied.insert(position) }
        if let position = world.queenVisitTrip?.position { occupied.insert(position) }
        return occupied
    }

    private func busOffset(_ point: GridPoint, _ dx: Int, _ dy: Int) -> GridPoint? {
        let (x, ox) = point.x.addingReportingOverflow(dx)
        let (y, oy) = point.y.addingReportingOverflow(dy)
        return ox || oy ? nil : GridPoint(x: x, y: y)
    }

    private func busStationCandidate(roads: Set<GridPoint>, occupied: Set<GridPoint>)
        -> (station: GridPoint, road: GridPoint)? {
        let sorted = roads.sorted {
            let a = hypot(Double($0.x) - Double(world.main.position.x),
                          Double($0.y) - Double(world.main.position.y))
            let b = hypot(Double($1.x) - Double(world.main.position.x),
                          Double($1.y) - Double(world.main.position.y))
            if a != b { return a > b }
            return $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y
        }
        for road in sorted {
            for (dx, dy) in [(0, -1), (1, 0), (0, 1), (-1, 0)] {
                guard let station = busOffset(road, dx, dy),
                      let left = busOffset(station, -dy, dx),
                      let right = busOffset(station, dy, -dx),
                      let behind = busOffset(road, -dx, -dy),
                      roads.contains(behind) else { continue }
                let hasParallelLane = [-1, 1].contains { side in
                    guard let parallel = busOffset(road, -dy * side, dx * side),
                          let parallelBehind = busOffset(behind, -dy * side, dx * side) else { return false }
                    return roads.contains(parallel) && roads.contains(parallelBehind)
                }
                guard hasParallelLane else { continue }
                let footprint: Set<GridPoint> = [station, left, right]
                guard footprint.isDisjoint(with: roads), footprint.isDisjoint(with: occupied) else { continue }
                let overlapsScenery = footprint.contains {
                    let x = Double($0.x) - Double(world.main.position.x)
                    let y = Double($0.y) - Double(world.main.position.y)
                    return (abs(x + 12) <= 3.7 && abs(y - 12) <= 2.4) ||
                        (abs(x - 10) <= 2.0 && abs(y - 7) <= 1.8)
                }
                guard !overlapsScenery else { continue }
                return (station, road)
            }
        }
        return nil
    }

    private func safeBusStopCandidates(buildingID: ID, position: GridPoint,
                                       service: World.BusService, roads: Set<GridPoint>,
                                       reachable: Set<GridPoint>) -> [World.BusService.Stop] {
        var candidates: [World.BusService.Stop] = []
        let occupied = busOccupiedCells()
        for road in roads where reachable.contains(road) && !world.squareCells.contains(road) {
            let sceneryX = Double(road.x) - Double(world.main.position.x)
            let sceneryY = Double(road.y) - Double(world.main.position.y)
            guard !((abs(sceneryX + 12) <= 3.7 && abs(sceneryY - 12) <= 2.4) ||
                    (abs(sceneryX - 10) <= 2.0 && abs(sceneryY - 7) <= 1.8)) else { continue }
            for (dx, dy) in [(0, -1), (1, 0), (0, 1), (-1, 0)] {
                guard let adjacent = busOffset(road, dx, dy), !roads.contains(adjacent),
                      !StarterLayout.waterCells.contains(adjacent),
                      !service.stationFootprint.contains(adjacent),
                      !occupied.contains(adjacent) else { continue }
                let stop = World.BusService.Stop(buildingID: buildingID, road: road,
                                                 offsetX: dx, offsetY: dy)
                guard !service.stops.contains(where: {
                    $0.road == road && $0.offsetX == dx && $0.offsetY == dy
                }) else { continue }
                candidates.append(stop)
            }
        }
        candidates.sort {
            let a = hypot(Double($0.road.x) - Double(position.x),
                          Double($0.road.y) - Double(position.y))
            let b = hypot(Double($1.road.x) - Double(position.x),
                          Double($1.road.y) - Double(position.y))
            if a != b { return a < b }
            if $0.road.y != $1.road.y { return $0.road.y < $1.road.y }
            if $0.road.x != $1.road.x { return $0.road.x < $1.road.x }
            if $0.offsetY != $1.offsetY { return $0.offsetY < $1.offsetY }
            return $0.offsetX < $1.offsetX
        }
        return candidates
    }

    private func busStopRoadExtension(to position: GridPoint, service: World.BusService,
                                      roads: Set<GridPoint>, reachable: Set<GridPoint>,
                                      occupied: Set<GridPoint>) -> Set<GridPoint>? {
        var reserved = occupied
        // D-745: preserve existing boarding locations, including stops staged
        // earlier in this synchronization but not yet committed to the world.
        for stop in service.stops {
            guard let point = busOffset(stop.road, stop.offsetX, stop.offsetY) else { return nil }
            reserved.insert(point)
        }
        var protected = StarterLayout.waterCells.union([world.main.position])
        protected.formUnion((world.meadows ?? []).map(\.position))
        protected.formUnion(world.squareCells)
        protected.formUnion(world.squareFootpaths ?? [])
        if world.squareFootpaths != nil {
            protected.formUnion(StarterLayout.castleBuffer(around: world.main.position))
        }
        protected.formUnion(service.stationFootprint)
        let visitLimit = min(20_000, max(512, (roads.count + occupied.count) * 8))
        let directions = [(0, -1), (1, 0), (0, 1), (-1, 0)]

        for (towardX, towardY) in directions {
            guard let targetRoad = busOffset(position, towardX, towardY),
                  !roads.contains(targetRoad), !reserved.contains(targetRoad),
                  !protected.contains(targetRoad) else { continue }
            let hasStopSpace = directions.contains { dx, dy in
                guard (dx, dy) != (-towardX, -towardY),
                      let stopCell = busOffset(targetRoad, dx, dy) else { return false }
                return !roads.contains(stopCell) && !reserved.contains(stopCell) &&
                    !protected.contains(stopCell)
            }
            guard hasStopSpace else { continue }

            var queue = [targetRoad]
            var cursor = 0
            var parents: [GridPoint: GridPoint] = [:]
            var visited: Set<GridPoint> = [targetRoad]
            var connectedRoad: GridPoint?
            while cursor < queue.count && visited.count <= visitLimit {
                let point = queue[cursor]
                cursor += 1
                if reachable.contains(point) {
                    connectedRoad = point
                    break
                }
                for (dx, dy) in directions {
                    guard let next = busOffset(point, dx, dy), !visited.contains(next),
                          !protected.contains(next),
                          roads.contains(next) || !reserved.contains(next) else { continue }
                    visited.insert(next)
                    parents[next] = point
                    queue.append(next)
                }
            }
            guard var cursorRoad = connectedRoad else { continue }
            var addedRoads: Set<GridPoint> = []
            while cursorRoad != targetRoad {
                if !roads.contains(cursorRoad) { addedRoads.insert(cursorRoad) }
                guard let parent = parents[cursorRoad] else { break }
                cursorRoad = parent
            }
            if !roads.contains(targetRoad) { addedRoads.insert(targetRoad) }
            guard !RoadWideningLayout.addsPavedBlock(roads: roads, added: addedRoads) else {
                continue
            }
            if !addedRoads.isEmpty { return addedRoads }
        }
        return nil
    }

    /// Stage a widened spur and relocate affected objects using the existing
    /// saved-journey migration; the caller commits only the successful copy.
    func busRoadExtension(roads: Set<GridPoint>, occupied: Set<GridPoint>)
        -> (world: World, station: GridPoint, road: GridPoint)? {
        let ordered = StarterLayout.sorted(roads)
        let limit = occupied.count + roads.count + 3
        var protected = StarterLayout.waterCells.union([world.main.position])
            .union((world.meadows ?? []).map(\.position))
        if let paths = world.squareFootpaths {
            protected.formUnion(world.squareCells)
            protected.formUnion(paths)
            protected.formUnion(StarterLayout.castleBuffer(around: world.main.position).subtracting(roads))
        }
        for origin in ordered {
            for (dx, dy) in [(0, -1), (1, 0), (0, 1), (-1, 0)] {
                for side in [-1, 1] {
                    var extended = roads
                    for distance in 1...limit {
                        guard let center = busOffset(origin, dx * distance, dy * distance),
                              let parallel = busOffset(center, -dy * side, dx * side) else { break }
                        let added: Set<GridPoint> = [center, parallel]
                        guard added.isDisjoint(with: protected), added.isDisjoint(with: occupied),
                              !RoadWideningLayout.addsPavedBlock(roads: extended, added: added) else { break }
                        extended.formUnion(added)
                        if let site = busStationCandidate(roads: extended, occupied: occupied) {
                            var migrated = world
                            migrated.roads = StarterLayout.sorted(extended)
                            return (migrated, site.station, site.road)
                        }
                    }
                }
            }
        }
        return nil
    }

    func migrateBusService() {
        guard world.failure == nil else { return }
        if var saved = world.busService {
            let original = world
            guard validBusService(saved) else {
                world.simulationError = "Bus service save state is invalid."
                return
            }
            if let second = saved.secondBus {
                var secondService = saved
                secondService.vehicle = second
                guard validBusService(secondService) else {
                    world.simulationError = "Second bus save state is invalid."
                    return
                }
            } else {
                saved.secondBus = .init()
                world.busService = saved
            }
            synchronizeBusStops()
            if let error = world.failure {
                // D-745: do not leave a partially migrated service or roads.
                world = original
                world.simulationError = error
            }
            return
        }
        createMissingBusService()
    }

    /// Stack budget: the one-time legacy migration keeps its `World` backup and
    /// temporaries out of the frame used for every engine initialization.
    @inline(never)
    private func createMissingBusService() {
        let original = world
        let occupied = busOccupiedCells().union(world.fairSiteClearance)
        var roads = Set(world.roads)
        let site: (station: GridPoint, road: GridPoint)
        if let existing = busStationCandidate(roads: roads, occupied: occupied) {
            site = existing
        } else if let extended = busRoadExtension(roads: roads, occupied: occupied) {
            world = extended.world
            roads = Set(world.roads)
            site = (extended.station, extended.road)
        } else {
            world.simulationError = "Bus station migration could not find a safe connected site."
            return
        }
        world.roads = StarterLayout.sorted(roads)
        world.busService = .init(station: site.station, stationRoad: site.road, stops: [], secondBus: .init())
        synchronizeBusStops()
        if let error = world.failure {
            world = original
            world.simulationError = error
            return
        }
        guard let service = world.busService else {
            world = original
            world.simulationError = "Bus station migration did not produce a service."
            return
        }
        do {
            _ = try BusRoute.plan(station: service.station,
                stops: service.stops.map { .init(buildingID: $0.buildingID, road: $0.road) },
                roads: Set(world.roads).union([service.station]), blocked: busRouteBlockedCells,
                lastStopID: world.trainStation?.id)
        } catch {
            world = original
            world.simulationError = "Bus station migration could not connect all stops: \(error)"
        }
    }

    func validBusService(_ service: World.BusService) -> Bool {
        let (dx, ox) = service.station.x.subtractingReportingOverflow(service.stationRoad.x)
        let (dy, oy) = service.station.y.subtractingReportingOverflow(service.stationRoad.y)
        guard !ox, !oy, [(0, -1), (1, 0), (0, 1), (-1, 0)].contains(where: { $0 == (dx, dy) }),
              busOffset(service.station, -dy, dx) != nil,
              busOffset(service.station, dy, -dx) != nil,
              world.roads.contains(service.stationRoad), !world.roads.contains(service.station),
              service.edgeElapsed.isFinite, service.edgeElapsed >= 0,
              service.waitRemaining.isFinite, service.waitRemaining >= 0,
              (service.roundStopWaitMinutes == nil ||
               service.roundStopWaitMinutes == Balance.busStopWaitMinutes ||
               service.roundStopWaitMinutes == Balance.legacyBusStopWaitMinutes),
              service.waitRemaining <= Double(service.activeStopWaitMinutes),
              Set(service.stops.map(\.buildingID)).count == service.stops.count else { return false }
        for stop in service.stops {
            let (_, overflowX) = stop.road.x.addingReportingOverflow(stop.offsetX)
            let (_, overflowY) = stop.road.y.addingReportingOverflow(stop.offsetY)
            guard world.roads.contains(stop.road),
                  !overflowX, !overflowY,
                  [(0, -1), (1, 0), (0, 1), (-1, 0)].contains(where: {
                      $0 == (stop.offsetX, stop.offsetY)
                  }) else { return false }
        }
        if service.phase == .parked {
            return service.legs.isEmpty && service.waitRemaining == 0
        }
        guard service.legs.indices.contains(service.legIndex),
              service.legs.first?.points.first == service.station,
              service.legs.last?.points.last == service.station,
              service.legs.last?.destinationBuildingID == nil else { return false }
        for (index, leg) in service.legs.enumerated() {
            guard !leg.points.isEmpty, leg.travelMinutes.isFinite, leg.travelMinutes >= 0,
                  (index == service.legs.count - 1) == (leg.destinationBuildingID == nil) else { return false }
            if GridRoute.roadDistance(of: leg.points) > 0 && leg.travelMinutes <= 0 { return false }
            if index > 0 && service.legs[index - 1].points.last != leg.points.first { return false }
            for (a, b) in zip(leg.points, leg.points.dropFirst()) {
                let (x, xOverflow) = b.x.subtractingReportingOverflow(a.x)
                let (y, yOverflow) = b.y.subtractingReportingOverflow(a.y)
                guard !xOverflow, !yOverflow, (-1...1).contains(x), (-1...1).contains(y),
                      x != 0 || y != 0 else { return false }
            }
        }
        let points = service.legs[service.legIndex].points
        guard points.indices.contains(service.edgeIndex) else { return false }
        if service.phase == .waiting {
            // A feast can end a stop wait without advancing the bus until later.
            return service.edgeIndex == points.count - 1 &&
                service.edgeElapsed == 0
        }
        guard service.waitRemaining == 0 else { return false }
        if service.edgeIndex == points.count - 1 { return service.edgeElapsed == 0 }
        let a = points[service.edgeIndex], b = points[service.edgeIndex + 1]
        let distance = a.x != b.x && a.y != b.y ? sqrt(2.0) : 1.0
        let step = BusRoute.travelMinutes(on: service.legs[service.legIndex], distance: distance)
        return service.edgeElapsed < step
    }

    private func synchronizeBusStops() {
        guard var service = world.busService else { return }
        let originalRoads = world.roads
        let targets = world.busStopTargets
        let ids = Set(targets.map(\.id))
        var activeIDs = service.phase == .parked ? Set<ID>() :
            Set(service.legs.compactMap(\.destinationBuildingID))
        if let second = service.secondBus, second.phase != .parked {
            activeIDs.formUnion(second.legs.compactMap(\.destinationBuildingID))
        }
        service.stops.removeAll { !ids.contains($0.buildingID) && !activeIDs.contains($0.buildingID) }
        let existing = Set(service.stops.map(\.buildingID))
        var roads = Set(world.roads)
        var occupied = busOccupiedCells()
        var reachable = BusRoute.reachableRoads(from: service.station,
            roads: roads.union([service.station]), blocked: busRouteBlockedCells)
        for (id, position) in targets.sorted(by: { $0.id < $1.id }) where !existing.contains(id) {
            var candidates = safeBusStopCandidates(buildingID: id, position: position,
                service: service, roads: roads, reachable: reachable)
            if candidates.isEmpty,
               let addedRoads = busStopRoadExtension(to: position, service: service,
                    roads: roads, reachable: reachable, occupied: occupied) {
                roads.formUnion(addedRoads)
                world.roads = StarterLayout.sorted(roads)
                occupied = busOccupiedCells()
                reachable = BusRoute.reachableRoads(from: service.station,
                    roads: roads.union([service.station]), blocked: busRouteBlockedCells)
                candidates = safeBusStopCandidates(buildingID: id, position: position,
                    service: service, roads: roads, reachable: reachable)
            }
            guard let stop = candidates.first else {
                // Earlier targets may already have required road extensions.
                world.roads = originalRoads
                world.simulationError = "Bus stop placement failed for building \(id)."
                return
            }
            service.stops.append(stop)
        }
        world.roads = StarterLayout.sorted(roads)
        service.stops.sort { $0.buildingID < $1.buildingID }
        world.busService = service
    }

    private func widenTrainStationApproachWhenIdle() {
        guard let station = world.trainStation, let service = world.busService,
              service.phase == .parked, service.secondBus?.phase == .parked,
              let southEdge = world.squareCells.map(\.y).max() else { return }
        let (distance, overflow) = station.position.y.subtractingReportingOverflow(southEdge)
        let roads = Set(world.roads)
        guard !overflow, distance > 1, distance - 1 <= roads.count else { return }
        let rows = (southEdge + 1)..<station.position.y
        let column = station.position.x
        guard world.people.allSatisfy({ $0.residentBusTrip == nil && $0.plannedBusDeparture == nil }),
              (world.remoteVisitorBusActions ?? []).isEmpty else { return }
        if case .bus = world.visitorAction { return }

        let occupied = busOccupiedCells().union(service.stationFootprint).union(world.fairSiteClearance)
        var candidates: [Set<GridPoint>] = []
        if rows.allSatisfy({ roads.contains(GridPoint(x: column, y: $0)) }) {
            for offset in [-1, 1] {
                let (adjacent, overflow) = column.addingReportingOverflow(offset)
                guard !overflow else { continue }
                if rows.allSatisfy({ roads.contains(GridPoint(x: adjacent, y: $0)) }) { return }
                candidates.append(Set(rows.map { GridPoint(x: adjacent, y: $0) }).subtracting(roads))
            }
        } else if let added = RoadWideningLayout.stationApproach(
            station: station.position, square: Set(world.squareCells), roads: roads, occupied: occupied
        ) {
            candidates.append(added)
        }
        for added in candidates {
            guard !added.isEmpty, added.isDisjoint(with: occupied),
                  !RoadWideningLayout.addsPavedBlock(roads: roads, added: added),
                  let widened = RoadWideningMigration.prepare(
                    world, expandedRoads: roads.union(added), reserved: service.stationFootprint
                  ) else { continue }
            let staged = GameEngine(projecting: widened)
            staged.world.busService?.stops.removeAll { stop in
                guard let location = staged.busOffset(stop.road, stop.offsetX, stop.offsetY) else { return false }
                return added.contains(location)
            }
            staged.synchronizeBusStops()
            guard staged.world.failure == nil, Set(staged.world.roads) == roads.union(added),
                  let updated = staged.world.busService,
                  staged.validBusService(updated),
                  let second = updated.forVehicle(1), staged.validBusService(second) else { continue }
            world = staged.world
            return
        }
    }

    func advanceBusMinute() {
        residentBusStopWindows = []
        guard world.busService != nil else { return }
        widenTrainStationApproachWhenIdle()
        reconcileVisitorBusDestination()
        synchronizeBusStops()
        guard world.failure == nil else { return }
        advanceBusVehicle(busIndex: 0)
        guard world.failure == nil, var primary = world.busService,
              let second = primary.forVehicle(1) else { return }
        world.busService = second
        advanceBusVehicle(busIndex: 1)
        if let updated = world.busService { primary.secondBus = updated.vehicle }
        world.busService = primary
    }

    private func advanceBusVehicle(busIndex: Int) {
        guard var service = world.busService else { return }
        if WorldCalendar.isFeastDay(day: world.day) {
            for i in world.people.indices {
                guard let trip = world.people[i].residentBusTrip,
                      trip.phase == .approaching || trip.phase == .waiting else { continue }
                if !resumeResidentBusJourneyOnFoot(i, destination: trip.destination) {
                    abandonResidentBusJourney(i)
                }
            }
            guard world.failure == nil else { return }
            if service.phase == .parked {
                let station = feastStop(for: nil, service: service)
                retargetBusPassengersForFeast(to: station, busIndex: busIndex)
                visitorBusArrived(at: station, laterStops: [], busIndex: busIndex)
                world.busService = service
                return
            }
            guard service.phase != .parked,
                  service.legs.indices.contains(service.legIndex) else {
                world.busService = service
                return
            }
            if service.phase == .waiting {
                let stop = feastStop(for: service.legs[service.legIndex].destinationBuildingID,
                                     service: service)
                retargetBusPassengersForFeast(to: stop, busIndex: busIndex)
                visitorBusArrived(at: stop, laterStops: [], busIndex: busIndex)
                residentBusStopWindows.append(.init(busIndex: busIndex, stop: stop, start: 0, end: 1, laterStops: []))
                service.waitRemaining = 0
                if stop.buildingID == 0 {
                    service.phase = .parked
                    service.legs = []
                    service.legIndex = 0
                    service.edgeIndex = 0
                    service.edgeElapsed = 0
                }
                world.busService = service
                return
            }
            let stop = feastStop(for: service.legs[service.legIndex].destinationBuildingID,
                                 service: service)
            retargetBusPassengersForFeast(to: stop, busIndex: busIndex)
        }
        if service.phase == .parked {
            guard world.minute % 60 == busIndex * 30 else { world.busService = service; return }
            let planned: [BusRoute.Leg]
            do {
                let live = world.liveBusStopIDs
                planned = try plannedBusRound(service: service,
                    stops: service.stops.filter { live.contains($0.buildingID) }, busIndex: busIndex)
            } catch {
                world.simulationError = "Bus route planning failed: \(error)"
                return
            }
            // Opt-in fair boundary: stay parked rather than start a round into it.
            if world.fairResidentMovementBoundary?.stopsBusDeparture(legs: planned) == true {
                world.busService = service
                return
            }
            service.legs = planned
            service.phase = .travelling
            service.legIndex = 0
            service.edgeIndex = 0
            service.edgeElapsed = 0
            service.roundStopWaitMinutes = Balance.busStopWaitMinutes
        }

        var budget = 1.0
        while service.phase != .parked {
            guard service.legs.indices.contains(service.legIndex) else {
                world.simulationError = "Invalid saved bus route."
                return
            }
            if service.phase == .waiting {
                guard budget > 0 else { break }
                guard let id = service.legs[service.legIndex].destinationBuildingID,
                      let stop = service.stops.first(where: { $0.buildingID == id }) else {
                    world.simulationError = "Waiting bus has no valid stop."
                    return
                }
                let start = 1 - budget
                let spent = min(budget, service.waitRemaining)
                budget -= spent
                service.waitRemaining -= spent
                residentBusStopWindows.append(.init(
                    busIndex: busIndex, stop: stop, start: start, end: 1 - budget,
                    laterStops: Set(service.legs.dropFirst(service.legIndex + 1)
                        .compactMap(\.destinationBuildingID))))
                if service.waitRemaining <= 0 {
                    service.legIndex += 1
                    service.edgeIndex = 0
                    service.edgeElapsed = 0
                    service.phase = .travelling
                }
                continue
            }
            let leg = service.legs[service.legIndex]
            guard !leg.points.isEmpty, service.edgeIndex >= 0,
                  service.edgeIndex < leg.points.count else {
                world.simulationError = "Invalid saved bus route position."
                return
            }
            if service.edgeIndex == leg.points.count - 1 {
                if leg.destinationBuildingID == nil {
                    // Drop off visitors/passengers destined for station.
                    let stationStop = World.BusService.Stop(buildingID: 0, road: service.stationRoad,
                        offsetX: service.station.x - service.stationRoad.x,
                        offsetY: service.station.y - service.stationRoad.y)
                    visitorBusArrived(at: stationStop, laterStops: [], busIndex: busIndex)
                    if WorldCalendar.isFeastDay(day: world.day) {
                        retargetBusPassengersForFeast(to: stationStop, busIndex: busIndex)
                        visitorBusArrived(at: stationStop, laterStops: [], busIndex: busIndex)
                        residentBusStopWindows.append(.init(busIndex: busIndex, stop: stationStop, start: 0, end: 1, laterStops: []))
                        service.phase = .parked
                        service.legs = []
                        service.legIndex = 0
                        service.edgeIndex = 0
                        service.edgeElapsed = 0
                        world.busService = service
                        return
                    }
                    service.phase = .parked
                    service.legs = []
                    service.legIndex = 0
                } else {
                    if let stopID = leg.destinationBuildingID {
                        guard let stop = service.stops.first(where: { $0.buildingID == stopID }) else {
                            world.simulationError = "Active bus route references a missing stop."
                            return
                        }
                        let later = Set(service.legs.dropFirst(service.legIndex + 1)
                            .compactMap(\.destinationBuildingID))
                        visitorBusArrived(at: stop, laterStops: later, busIndex: busIndex)
                    }
                    service.phase = .waiting
                    service.waitRemaining = Double(service.activeStopWaitMinutes)
                    if WorldCalendar.isFeastDay(day: world.day) {
                        let stop = feastStop(for: leg.destinationBuildingID, service: service)
                        retargetBusPassengersForFeast(to: stop, busIndex: busIndex)
                        visitorBusArrived(at: stop, laterStops: [], busIndex: busIndex)
                        residentBusStopWindows.append(.init(busIndex: busIndex, stop: stop, start: 0, end: 1, laterStops: []))
                        service.waitRemaining = 0
                        if stop.buildingID == 0 {
                            service.phase = .parked
                            service.legs = []
                            service.legIndex = 0
                            service.edgeIndex = 0
                            service.edgeElapsed = 0
                        }
                        world.busService = service
                        return
                    }
                }
                continue
            }
            guard budget > 0 else { break }
            let a = leg.points[service.edgeIndex]
            let b = leg.points[service.edgeIndex + 1]
            let distance = a.x != b.x && a.y != b.y ? sqrt(2.0) : 1.0
            let step = BusRoute.travelMinutes(on: leg, distance: distance)
            let spent = min(budget, step - service.edgeElapsed)
            budget -= spent
            service.edgeElapsed += spent
            if service.edgeElapsed >= step {
                service.edgeIndex += 1
                service.edgeElapsed = 0
            }
        }
        world.busService = service
    }
}
