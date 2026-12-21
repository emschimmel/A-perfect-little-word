import Foundation

extension World {
    struct ResidentBusTrip: Codable, Sendable {
        enum Phase: String, Codable, Sendable { case approaching, waiting, riding, walking }
        enum PendingInstruction: Codable, Sendable {
            case work(ResidentWorkInstructionOption)
            case home
        }
        var originStopID: ID
        var destinationStopID: ID
        var destination: GridPoint
        var phase: Phase
        var purpose: World.Journey.Purpose = .workplace
        var pendingInstruction: PendingInstruction? = nil
        var pendingSkipStopID: ID? = nil
        var boardingDay: Int
        var boardingMinute: Double
    }
}

extension GameEngine {
    struct ResidentBusPlan {
        let originStopID: ID
        let destinationStopID: ID
        let approach: GridRoute.Route
        let totalMinutes: Double
        let boardingDeadline: Double
    }

    struct ResidentBusStopWindow {
        let stop: World.BusService.Stop
        let start: Double
        let end: Double
        let laterStops: Set<ID>
    }

    /// Find a complete bus trip strictly faster than walking. Forecasting only
    /// reads the saved active round; subsequent rounds use the same route
    /// planner and hourly departure rule as the service.
    func residentBusPlan(from start: GridPoint, to destination: GridPoint,
                         startingAfter delay: Double = 0) -> ResidentBusPlan? {
        guard delay.isFinite, delay >= 0, let service = world.busService,
              !WorldCalendar.isFeastDay(day: world.day),
              let walking = route(start, destination), walking.minutes > 0 else { return nil }
        let live = Set(world.houses.map(\.id) +
            world.buildings.filter { $0.type == .school }.map(\.id))
        let stops = service.stops.filter { live.contains($0.buildingID) }
        guard stops.count >= 3 else { return nil }
        let stopByID = Dictionary(uniqueKeysWithValues: stops.map { ($0.buildingID, $0) })
        let horizon = delay + walking.minutes
        var visits: [(id: ID, arrival: Double, departure: Double)] = []
        var elapsed = 0.0
        if service.phase != .parked {
            guard service.legs.indices.contains(service.legIndex) else { return nil }
            if service.phase == .waiting,
               let id = service.legs[service.legIndex].destinationBuildingID {
                visits.append((id, 0, service.waitRemaining))
                elapsed = service.waitRemaining
            }
            for index in service.legIndex..<service.legs.count {
                let leg = service.legs[index]
                if index == service.legIndex {
                    if service.phase == .waiting { continue }
                    guard leg.points.indices.contains(service.edgeIndex) else { return nil }
                    let remaining = Array(leg.points[service.edgeIndex...])
                    elapsed += max(0, GridRoute.roadDistance(of: remaining) *
                        Balance.walkingMinutesPerHouseWidth * Balance.roadTravelMultiplier /
                        Balance.busSpeedRelativeToWalking - service.edgeElapsed)
                } else {
                    elapsed += leg.travelMinutes
                }
                if let id = leg.destinationBuildingID {
                    let end = elapsed + Double(Balance.busStopWaitMinutes)
                    visits.append((id, elapsed, end))
                    elapsed = end
                }
            }
        }
        let roads = Set(world.roads).union([service.station])
        guard let nextRound = try? BusRoute.plan(
            station: service.station,
            stops: stops.map { .init(buildingID: $0.buildingID, road: $0.road) },
            roads: roads, blocked: blockedCells
        ) else { return nil }
        while elapsed < horizon {
            elapsed = ceil(elapsed)
            let absolute = Double(world.minute) + elapsed
            var departure = ceil(absolute / 60) * 60
            let maxDeparture = Double(world.minute) + 60
            if departure - Double(world.minute) > 60 { departure = max(absolute, maxDeparture) }
            elapsed += max(0, departure - absolute)
            guard elapsed < horizon else { break }
            let before = elapsed
            for leg in nextRound {
                elapsed += leg.travelMinutes
                if let id = leg.destinationBuildingID {
                    let end = elapsed + Double(Balance.busStopWaitMinutes)
                    visits.append((id, elapsed, end))
                    elapsed = end
                }
            }
            guard elapsed > before else { break }
        }

        var best: ResidentBusPlan?
        for (originIndex, origin) in visits.enumerated() {
            guard let stop = stopByID[origin.id], let approach = route(start, stop.road) else { continue }
            let ready = delay + approach.minutes
            guard ready <= origin.departure else { continue }
            let boarding = max(origin.arrival, ready)
            guard boarding < horizon, originIndex + 2 < visits.count else { continue }
            for destinationIndex in (originIndex + 2)..<visits.count {
                let visit = visits[destinationIndex]
                guard visit.arrival >= boarding, let endStop = stopByID[visit.id],
                      let lastWalk = route(endStop.road, destination) else { continue }
                let total = visit.arrival + lastWalk.minutes - delay
                guard total < walking.minutes else { continue }
                if let current = best, total >= current.totalMinutes { continue }
                best = .init(originStopID: origin.id, destinationStopID: visit.id,
                             approach: approach, totalMinutes: total,
                             boardingDeadline: origin.departure)
            }
        }
        return best
    }

    /// Returns the fraction of this minute available for the ordinary
    /// workplace journey after disembarking, or nil while using the bus.
    func advanceResidentBusTravel(_ i: Int) -> Double? {
        guard var trip = world.people[i].residentBusTrip else { return 1 }
        if trip.phase == .walking { return 1 }
        let live = Set(world.houses.map(\.id) +
            world.buildings.filter { $0.type == .school }.map(\.id))
        if trip.phase != .riding &&
            (!live.contains(trip.originStopID) || !live.contains(trip.destinationStopID)) {
            guard resumeResidentBusJourneyOnFoot(i, destination: trip.destination) else { return nil }
            return 1
        }
        if trip.phase == .approaching {
            guard !delayedBySlip(world.people[i]) else { return nil }
            guard var journey = world.people[i].journey,
                  journey.purpose == .workplace, journey.next > 0,
                  journey.next <= journey.points.count else {
                world.simulationError = "Invalid resident bus approach journey."
                return nil
            }
            var budget = 1.0
            while journey.next < journey.points.count && budget > 0 {
                if journey.remainingOnEdge == 0 {
                    journey.remainingOnEdge = world.journeyStepMinutes(journey, at: journey.next - 1)
                }
                let spent = min(budget, journey.remainingOnEdge)
                budget -= spent
                journey.remainingOnEdge -= spent
                if journey.remainingOnEdge < 1e-10 {
                    journey.remainingOnEdge = 0
                    world.people[i].position = journey.points[journey.next]
                    journey.next += 1
                    discover(i)
                }
            }
            guard journey.next == journey.points.count else {
                world.people[i].journey = journey
                if missedResidentBus(trip) {
                    _ = resumeResidentBusJourneyOnFoot(i, destination: trip.destination)
                }
                return nil
            }
            world.people[i].journey = nil
            trip.phase = .waiting
            world.people[i].residentBusTrip = trip
            let arrival = 1 - budget
            if residentBusStopWindows.contains(where: {
                $0.stop.buildingID == trip.originStopID &&
                    max(arrival, $0.start) <= $0.end
            }) {
                trip.phase = .riding
                world.people[i].residentBusTrip = trip
            } else if missedResidentBus(trip) {
                guard resumeResidentBusJourneyOnFoot(i, destination: trip.destination) else { return nil }
                return budget
            }
            return nil
        }
        if trip.phase == .waiting {
            if residentBusStopWindows.contains(where: { $0.stop.buildingID == trip.originStopID }) {
                trip.phase = .riding
                world.people[i].residentBusTrip = trip
            } else if missedResidentBus(trip) {
                guard resumeResidentBusJourneyOnFoot(i, destination: trip.destination) else { return nil }
                return 0
            }
            return nil
        }
        guard let stop = residentBusStopWindows.first(where: {
            if trip.pendingInstruction != nil && $0.stop.buildingID != trip.pendingSkipStopID {
                return true
            }
            return $0.stop.buildingID == trip.destinationStopID ||
                (!live.contains(trip.destinationStopID) && !$0.laterStops.contains(trip.destinationStopID))
        }) else {
            if let position = world.busServiceView()?.position { world.people[i].position = position }
            return nil
        }
        world.people[i].position = stop.stop.road
        if let instruction = trip.pendingInstruction, stop.stop.buildingID != trip.pendingSkipStopID {
            let staged = GameEngine(projecting: world)
            staged.world.people[i].residentBusTrip = nil
            let applied: Bool
            switch instruction {
            case .work(let option):
                switch staged.issueScavengerResidentWorkInstruction(residentID: world.people[i].id, option: option) {
                case .success(let result):
                    applied = result.outcome == .ordered || result.outcome == .residentDied
                case .failure:
                    applied = false
                }
            case .home:
                if case .success = staged.visitorSendResidentHome(residentID: world.people[i].id) {
                    applied = true
                } else {
                    applied = false
                }
            }
            if applied && staged.world.failure == nil {
                world = staged.world
                return nil
            }
            if let error = staged.world.failure {
                world.simulationError = error
                return nil
            }
            emit(.busInstructionFailed, severity: .normal, person: world.people[i])
        }
        guard resumeResidentBusJourneyOnFoot(i, destination: trip.destination) else { return nil }
        world.people[i].residentBusTrip?.pendingInstruction = nil
        world.people[i].residentBusTrip?.pendingSkipStopID = nil
        return max(0, 1 - stop.start)
    }

    func currentBusStopID() -> ID? {
        guard let service = world.busService, service.phase == .waiting,
              service.legs.indices.contains(service.legIndex) else { return nil }
        return service.legs[service.legIndex].destinationBuildingID
    }

    private func missedResidentBus(_ trip: World.ResidentBusTrip) -> Bool {
        world.day > trip.boardingDay ||
            (world.day == trip.boardingDay && Double(world.minute) >= trip.boardingMinute)
    }

    func nextResidentBusStop() -> (point: GridPoint, minutes: Double)? {
        guard let service = world.busService, service.phase != .parked,
              service.legs.indices.contains(service.legIndex) else { return nil }
        var elapsed = service.phase == .waiting ? service.waitRemaining : 0
        let start = service.legIndex + (service.phase == .waiting ? 1 : 0)
        if start < service.legs.count {
            for index in start..<service.legs.count {
                let leg = service.legs[index]
                if index == service.legIndex && service.phase == .travelling {
                    guard leg.points.indices.contains(service.edgeIndex) else { return nil }
                    elapsed += max(0, GridRoute.roadDistance(of: Array(leg.points[service.edgeIndex...])) *
                        Balance.walkingMinutesPerHouseWidth * Balance.roadTravelMultiplier /
                        Balance.busSpeedRelativeToWalking - service.edgeElapsed)
                } else {
                    elapsed += leg.travelMinutes
                }
                if leg.destinationBuildingID != nil, let point = leg.points.last {
                    return (point, elapsed)
                }
            }
        }
        let live = Set(world.houses.map(\.id) +
            world.buildings.filter { $0.type == .school }.map(\.id))
        let stops = service.stops.filter { live.contains($0.buildingID) }
        guard !stops.isEmpty,
              let legs = try? BusRoute.plan(station: service.station,
                  stops: stops.map { .init(buildingID: $0.buildingID, road: $0.road) },
                  roads: Set(world.roads).union([service.station]), blocked: blockedCells),
              let first = legs.first, first.destinationBuildingID != nil,
              let point = first.points.last else { return nil }
        elapsed = ceil(elapsed)
        let absolute = Double(world.minute) + elapsed
        elapsed += ceil(absolute / 60) * 60 - absolute
        return (point, elapsed + first.travelMinutes)
    }

    private func resumeResidentBusJourneyOnFoot(_ i: Int, destination: GridPoint) -> Bool {
        guard let position = world.people[i].position else {
            world.simulationError = "Bus passenger has no position."
            return false
        }
        let old = world.people[i].journey
        let next = old.flatMap { journey -> GridPoint? in
            guard journey.remainingOnEdge > 0, journey.points.indices.contains(journey.next) else { return nil }
            return journey.points[journey.next]
        }
        guard let path = route(next ?? position, destination) else {
            world.simulationError = "Bus passenger cannot continue to the destination on foot."
            return false
        }
        var points = path.points
        if next != nil { points.insert(position, at: 0) }
        let purpose = world.people[i].residentBusTrip?.purpose ?? old?.purpose ?? .workplace
        var journey = World.Journey(purpose: purpose, points: points)
        if next != nil { journey.remainingOnEdge = old?.remainingOnEdge ?? 0 }
        world.people[i].journey = journey
        world.people[i].residentBusTrip?.phase = .walking
        return true
    }
}
