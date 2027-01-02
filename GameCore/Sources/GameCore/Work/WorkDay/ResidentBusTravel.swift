import Foundation

extension World {
    struct ResidentBusTrip: Codable, Sendable {
        enum Phase: String, Codable, Sendable { case approaching, waiting, riding, walking }
        enum PendingInstruction: Codable, Sendable {
            case work(ResidentWorkInstructionOption)
            case home
            case completedConstruction
        }
        var originStopID: ID
        var destinationStopID: ID
        var destination: GridPoint
        var phase: Phase
        var purpose: World.Journey.Purpose = .workplace
        var targetID: ID? = nil
        var pendingInstruction: PendingInstruction? = nil
        var pendingSkipStopID: ID? = nil
        var pendingRemoteRequestID: UUID? = nil
        var busIndex: Int? = nil
        var boardingDay: Int
        var boardingMinute: Double

        init(originStopID: ID, destinationStopID: ID, destination: GridPoint,
             phase: Phase, purpose: World.Journey.Purpose = .workplace, targetID: ID? = nil,
             pendingInstruction: PendingInstruction? = nil, pendingSkipStopID: ID? = nil,
             boardingDay: Int, boardingMinute: Double, busIndex: Int? = nil) {
            self.originStopID = originStopID
            self.destinationStopID = destinationStopID
            self.destination = destination
            self.phase = phase
            self.purpose = purpose
            self.targetID = targetID
            self.pendingInstruction = pendingInstruction
            self.pendingSkipStopID = pendingSkipStopID
            self.busIndex = busIndex
            self.boardingDay = boardingDay
            self.boardingMinute = boardingMinute
        }

        private enum CodingKeys: String, CodingKey {
            case originStopID, destinationStopID, destination, phase, purpose, targetID
            case pendingInstruction, pendingSkipStopID, pendingRemoteRequestID, boardingDay, boardingMinute, busIndex
        }

        init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: CodingKeys.self)
            originStopID = try values.decode(ID.self, forKey: .originStopID)
            destinationStopID = try values.decode(ID.self, forKey: .destinationStopID)
            destination = try values.decode(GridPoint.self, forKey: .destination)
            phase = try values.decode(Phase.self, forKey: .phase)
            purpose = try values.decodeIfPresent(World.Journey.Purpose.self, forKey: .purpose) ?? .workplace
            targetID = try values.decodeIfPresent(ID.self, forKey: .targetID)
            pendingInstruction = try values.decodeIfPresent(PendingInstruction.self, forKey: .pendingInstruction)
            pendingSkipStopID = try values.decodeIfPresent(ID.self, forKey: .pendingSkipStopID)
            pendingRemoteRequestID = try values.decodeIfPresent(UUID.self, forKey: .pendingRemoteRequestID)
            busIndex = try values.decodeIfPresent(Int.self, forKey: .busIndex)
            boardingDay = try values.decode(Int.self, forKey: .boardingDay)
            boardingMinute = try values.decode(Double.self, forKey: .boardingMinute)
        }
    }
}

extension GameEngine {
    /// Duration from the requested future departure, not from the current
    /// clock. When walking exists, the bus must be strictly faster (D-728).
    func residentTravelMinutes(from start: GridPoint, to destination: GridPoint,
                               startingAfter delay: Double = 0) -> Double? {
        let walking = route(start, destination)
        return residentBusPlan(from: start, to: destination, startingAfter: delay)?
            .totalMinutes ?? walking?.minutes
    }

    /// An already-passed clock time cannot be forecast using today's bus
    /// state (e.g. a next-day wage projection). Keep the walking-only result.
    func residentTravelMinutes(from start: GridPoint, to destination: GridPoint,
                               departingAt minute: Int) -> Double? {
        guard minute >= world.minute else { return route(start, destination)?.minutes }
        return residentTravelMinutes(from: start, to: destination,
                                     startingAfter: Double(minute - world.minute))
    }

    func plannedBusCommuteDeparture(from start: GridPoint, to destination: GridPoint) -> Int? {
        guard world.minute < Balance.workStartMinute,
              residentBusPlan(from: start, to: destination) == nil,
              let walking = route(start, destination), walking.minutes.isFinite,
              walking.minutes >= 0, walking.minutes <= Double(Balance.workStartMinute - world.minute) else { return nil }
        let latest = Balance.workStartMinute - Int(ceil(walking.minutes))
        guard world.minute + 1 <= latest else { return nil }
        guard let service = world.busService else { return nil }
        let live = world.liveBusStopIDs
        let stops = service.stops.filter { live.contains($0.buildingID) }
        let stopByID = Dictionary(uniqueKeysWithValues: stops.map { ($0.buildingID, $0) })
        var best: Int?
        for busIndex in 0...1 {
            guard let vehicle = service.forVehicle(busIndex),
                  let visits = residentBusVisits(service: vehicle, stops: stops,
                    horizon: Double(Balance.workStartMinute - world.minute), busIndex: busIndex) else { continue }
            for visit in visits {
                guard let stop = stopByID[visit.id],
                      let point = residentBusAlightingPoint(stop),
                      let approach = route(start, point) else { continue }
                let departure = min(Double(latest),
                                    floor(Double(world.minute) + visit.departure - approach.minutes))
                guard departure.isFinite, departure > Double(world.minute) else { continue }
                let minute = Int(departure)
                guard best == nil || minute < best!,
                      let plan = residentBusPlan(from: start, to: destination,
                                                 startingAfter: Double(minute - world.minute)),
                      Double(minute) + plan.totalMinutes <= Double(Balance.workStartMinute) else { continue }
                best = minute
            }
        }
        return best
    }

    struct ResidentBusPlan {
        let busIndex: Int
        let originStopID: ID
        let destinationStopID: ID
        let approach: GridRoute.Route
        let totalMinutes: Double
        let boardingDeadline: Double
    }

    struct ResidentBusStopWindow {
        let busIndex: Int
        let stop: World.BusService.Stop
        let start: Double
        let end: Double
        let laterStops: Set<ID>
    }

    private func residentBusAlightingPoint(_ stop: World.BusService.Stop) -> GridPoint? {
        let (x, overflowX) = stop.road.x.addingReportingOverflow(stop.offsetX)
        let (y, overflowY) = stop.road.y.addingReportingOverflow(stop.offsetY)
        guard !overflowX, !overflowY else { return nil }
        return GridPoint(x: x, y: y)
    }

    private struct ResidentBusVisit {
        let id: ID
        let arrival: Double
        let departure: Double
    }

    /// Simulate only the remaining current-day service, never an unbounded
    /// number of future rounds or a speculative next-day/feast schedule.
    private func residentBusVisits(service: World.BusService,
                                   stops: [World.BusService.Stop],
                                   horizon: Double, busIndex: Int) -> [ResidentBusVisit]? {
        var visits: [ResidentBusVisit] = []
        var elapsed = 0.0
        if service.phase != .parked {
            guard service.legs.indices.contains(service.legIndex) else { return nil }
            if service.phase == .waiting,
               let id = service.legs[service.legIndex].destinationBuildingID {
                visits.append(.init(id: id, arrival: 0, departure: service.waitRemaining))
                elapsed = service.waitRemaining
            }
            for index in service.legIndex..<service.legs.count {
                if elapsed >= horizon { break }
                let leg = service.legs[index]
                if index == service.legIndex {
                    if service.phase == .waiting { continue }
                    guard leg.points.indices.contains(service.edgeIndex) else { return nil }
                    let remaining = Array(leg.points[service.edgeIndex...])
                    elapsed += max(0, BusRoute.travelMinutes(on: leg,
                        distance: GridRoute.roadDistance(of: remaining)) - service.edgeElapsed)
                } else {
                    elapsed += leg.travelMinutes
                }
                if let id = leg.destinationBuildingID {
                    let end = elapsed + Double(service.activeStopWaitMinutes)
                    visits.append(.init(id: id, arrival: elapsed, departure: end))
                    elapsed = end
                }
            }
        }
        let nextRound = try? BusRoute.plan(
            station: service.station,
            stops: stops.map { .init(buildingID: $0.buildingID, road: $0.road) },
            roads: Set(world.roads).union([service.station]), blocked: busRouteBlockedCells
        )
        while elapsed < horizon, let nextRound {
            elapsed = ceil(elapsed)
            let absolute = Double(world.minute) + elapsed
            let offset = Double(busIndex * 30)
            elapsed += max(0, ceil((absolute - offset) / 60) * 60 + offset - absolute)
            guard elapsed < horizon else { break }
            let before = elapsed
            for leg in nextRound {
                if elapsed >= horizon { break }
                elapsed += leg.travelMinutes
                if let id = leg.destinationBuildingID {
                    let end = elapsed + Double(Balance.busStopWaitMinutes)
                    visits.append(.init(id: id, arrival: elapsed, departure: end))
                    elapsed = end
                }
            }
            guard elapsed > before else { break }
        }
        return visits
    }

    /// Find a complete bus trip, strictly faster than walking when a walking
    /// route exists. Forecasting is confined to the current day; subsequent
    /// rounds use the service's route planner and hourly departure rule.
    func residentBusPlan(from start: GridPoint, to destination: GridPoint,
                         startingAfter delay: Double = 0) -> ResidentBusPlan? {
        guard delay.isFinite, delay >= 0, let service = world.busService,
              !WorldCalendar.isFeastDay(day: world.day),
              Double(world.minute) + delay < Double(Balance.minutesPerDay) else { return nil }
        let walking = route(start, destination)
        let live = world.liveBusStopIDs
        let stops = service.stops.filter { live.contains($0.buildingID) }
        guard stops.count >= 2 else { return nil }
        let stopByID = Dictionary(uniqueKeysWithValues: stops.map { ($0.buildingID, $0) })
        let dayHorizon = Double(Balance.minutesPerDay) - Double(world.minute)
        let horizon = min(dayHorizon, walking.map { delay + $0.minutes } ?? dayHorizon)
        var best: ResidentBusPlan?
        for busIndex in 0...1 {
        guard let vehicle = service.forVehicle(busIndex),
              let visits = residentBusVisits(service: vehicle, stops: stops,
                                             horizon: horizon, busIndex: busIndex) else { continue }
        for (originIndex, origin) in visits.enumerated() {
            guard let stop = stopByID[origin.id],
                  let boardingPoint = residentBusAlightingPoint(stop),
                  let approach = route(start, boardingPoint) else { continue }
            let ready = delay + approach.minutes
            guard ready <= origin.departure else { continue }
            let boarding = max(origin.arrival, ready)
            guard boarding < horizon, originIndex + 1 < visits.count else { continue }
            var seen: Set<ID> = []
            for destinationIndex in (originIndex + 1)..<visits.count {
                let visit = visits[destinationIndex]
                guard stopByID[visit.id] != nil, seen.insert(visit.id).inserted else { continue }
                guard visit.id != origin.id, visit.arrival >= boarding, let endStop = stopByID[visit.id],
                      let alightingPoint = residentBusAlightingPoint(endStop),
                      let lastWalk = route(alightingPoint, destination) else { continue }
                // Do not forecast a later day's service from today's stop list:
                // a feast or changes to the route can invalidate that round.
                guard Double(world.minute) + visit.arrival + lastWalk.minutes <
                    Double(Balance.minutesPerDay) else { continue }
                let total = visit.arrival + lastWalk.minutes - delay
                if let walking, total >= walking.minutes { continue }
                if let current = best, total >= current.totalMinutes { continue }
                best = .init(busIndex: busIndex, originStopID: origin.id, destinationStopID: visit.id,
                             approach: approach, totalMinutes: total,
                             boardingDeadline: origin.departure)
            }
        }
        }
        return best
    }

    /// Latest whole-minute departure that reaches a known deadline. Walking
    /// remains a safe baseline; the bus is considered at the actual departure
    /// time, not at the earlier assignment time.
    func residentLatestDeparture(from start: GridPoint, to destination: GridPoint,
                                 earliest: Int, by deadline: Int,
                                 notAfter latest: Int? = nil) -> Int? {
        let upper = min(latest ?? deadline, deadline)
        guard earliest <= upper else { return nil }
        let earliestDeparture = world.minute <= deadline ? max(earliest, world.minute) : earliest
        let walking = route(start, destination)
        var best: Int?
        if let walking, walking.minutes.isFinite, walking.minutes >= 0,
           walking.minutes <= Double(deadline - earliestDeparture) {
            let departure = min(upper, deadline - Int(ceil(walking.minutes)))
            if departure >= earliestDeparture { best = departure }
        }
        if best == upper { return best }
        guard world.minute <= deadline, deadline < Balance.minutesPerDay,
              !WorldCalendar.isFeastDay(day: world.day),
              let service = world.busService else { return best }
        let live = world.liveBusStopIDs
        let stops = service.stops.filter { live.contains($0.buildingID) }
        guard stops.count >= 2 else { return best }
        let stopByID = Dictionary(uniqueKeysWithValues: stops.map { ($0.buildingID, $0) })
        for busIndex in 0...1 {
        guard let vehicle = service.forVehicle(busIndex),
              let visits = residentBusVisits(service: vehicle, stops: stops,
                    horizon: Double(deadline - world.minute), busIndex: busIndex) else { continue }
        for (originIndex, origin) in visits.enumerated() where originIndex + 1 < visits.count {
            guard let stop = stopByID[origin.id],
                  let boardingPoint = residentBusAlightingPoint(stop),
                  let approach = route(start, boardingPoint) else { continue }
            let lastDeparture = min(Double(upper),
                floor(origin.departure - approach.minutes) + Double(world.minute))
            guard lastDeparture.isFinite, lastDeparture >= Double(max(earliest, world.minute)),
                  lastDeparture <= Double(deadline) else { continue }
            let departure = Int(lastDeparture)
            var seen: Set<ID> = []
            for destinationIndex in (originIndex + 1)..<visits.count {
                let visit = visits[destinationIndex]
                guard seen.insert(visit.id).inserted, visit.id != origin.id, let endStop = stopByID[visit.id],
                      let alightingPoint = residentBusAlightingPoint(endStop),
                      let lastWalk = route(alightingPoint, destination),
                      Double(world.minute) + visit.arrival + lastWalk.minutes <= Double(deadline)
                else { continue }
                let total = Double(world.minute) + visit.arrival + lastWalk.minutes - Double(departure)
                if let walking, total >= walking.minutes { continue }
                if best == nil || departure > best! { best = departure }
            }
        }
        }
        return best
    }

    /// Returns the fraction of this minute available for the ordinary
    /// workplace journey after disembarking, or nil while using the bus.
    func advanceResidentBusTravel(_ i: Int) -> Double? {
        guard var trip = world.people[i].residentBusTrip else { return 1 }
        if trip.phase == .walking { return 1 }
        var boardingOffset: Double?
        let live = world.liveBusStopIDs
        if trip.phase != .riding &&
            (!live.contains(trip.originStopID) || !live.contains(trip.destinationStopID)) {
            if resumeResidentBusJourneyOnFoot(i, destination: trip.destination) { return 1 }
            if trip.phase == .waiting {
                replanMissedResidentBus(i)
                return nil
            }
            // Finish the physical approach before replanning; never jump off
            // an edge merely because a stop disappeared.
        }
        if trip.phase == .approaching {
            guard !delayedBySlip(world.people[i]) else { return nil }
            guard var journey = world.people[i].journey,
                  journey.purpose == trip.purpose, journey.next > 0,
                  journey.next <= journey.points.count else {
                world.simulationError = "Invalid resident bus approach journey."
                return nil
            }
            var budget = 1.0
            while journey.next < journey.points.count && budget > 0 {
                if world.fairResidentMovementBoundary?.stops(journey, position: world.people[i].position, in: world) == true { break }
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
            // D-730/D-732/D-738: an approaching passenger must not board
            // a removed stop retained solely for the current bus round.
            if !live.contains(trip.originStopID) || !live.contains(trip.destinationStopID) {
                if resumeResidentBusJourneyOnFoot(i, destination: trip.destination) { return budget }
                replanMissedResidentBus(i)
                return nil
            }
            let arrival = 1 - budget
            if let window = residentBusStopWindows.first(where: {
                isPlannedResidentBoardingWindow($0, trip: trip) &&
                    max(arrival, $0.start) <= $0.end
            }) {
                trip.phase = .riding
                world.people[i].residentBusTrip = trip
                boardingOffset = max(arrival, window.start)
            } else if missedResidentBus(trip) {
                if resumeResidentBusJourneyOnFoot(i, destination: trip.destination) { return budget }
                replanMissedResidentBus(i)
                return nil
            } else {
                return nil
            }
        }
        if trip.phase == .waiting {
            if let window = residentBusStopWindows.first(where: { isPlannedResidentBoardingWindow($0, trip: trip) }) {
                trip.phase = .riding
                world.people[i].residentBusTrip = trip
                boardingOffset = window.start
            } else if missedResidentBus(trip) {
                if resumeResidentBusJourneyOnFoot(i, destination: trip.destination) { return 0 }
                replanMissedResidentBus(i)
                return nil
            } else {
                return nil
            }
        }
        guard let stop = residentBusStopWindows.first(where: {
            guard $0.busIndex == (trip.busIndex ?? 0) else { return false }
            if let boardingOffset, $0.start < boardingOffset { return false }
            if trip.pendingInstruction != nil && $0.stop.buildingID != trip.pendingSkipStopID {
                return true
            }
            return $0.stop.buildingID == trip.destinationStopID ||
                (!live.contains(trip.destinationStopID) && !$0.laterStops.contains(trip.destinationStopID))
        }) else {
            if let position = world.busService?.forVehicle(trip.busIndex ?? 0).flatMap({
                world.busServiceView(service: $0, busIndex: trip.busIndex ?? 0)
            })?.position { world.people[i].position = position }
            return nil
        }
        guard let alightingPoint = residentBusAlightingPoint(stop.stop) else {
            world.simulationError = "Resident bus stop position overflow."
            return nil
        }
        world.people[i].position = alightingPoint
        if let instruction = trip.pendingInstruction, stop.stop.buildingID != trip.pendingSkipStopID {
            if case .completedConstruction = instruction {
                world.people[i].residentBusTrip = nil
                world.people[i].journey = nil
                finishDivineConstructionOrder(i, shortage: false)
                return nil
            }
            let staged = GameEngine(projecting: world)
            staged.world.people[i].residentBusTrip = nil
            if trip.pendingRemoteRequestID != nil, staged.world.visitorInventory == nil {
                staged.world.visitorInventory = []
            }
            let pendingRewards = staged.world.scavengerHuntPendingRewards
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
            case .completedConstruction:
                applied = false
            }
            if applied && staged.world.failure == nil {
                if let requestID = trip.pendingRemoteRequestID,
                   !staged.completeDeferredRemoteResidentInstruction(
                    requestID: requestID, residentID: world.people[i].id, previousRewards: pendingRewards
                   ) {
                    world.simulationError = "Deferred remote resident reward could not be recorded."
                    return nil
                }
                if trip.pendingRemoteRequestID != nil {
                    staged.world.visitorInventory = world.visitorInventory
                }
                world = staged.world
                return nil
            }
            if let error = staged.world.failure {
                world.simulationError = error
                return nil
            }
            emit(.busInstructionFailed, severity: .normal, person: world.people[i])
            trip.pendingInstruction = nil
            trip.pendingSkipStopID = nil
            trip.pendingRemoteRequestID = nil
            world.people[i].residentBusTrip = trip
        }
        guard resumeResidentBusJourneyOnFoot(i, destination: trip.destination) else {
            abandonResidentBusJourney(i)
            return nil
        }
        world.people[i].residentBusTrip?.pendingInstruction = nil
        world.people[i].residentBusTrip?.pendingSkipStopID = nil
        world.people[i].residentBusTrip?.pendingRemoteRequestID = nil
        return max(0, 1 - stop.start)
    }

    func currentBusStopID(busIndex: Int = 0) -> ID? {
        guard let service = world.busService?.forVehicle(busIndex), service.phase == .waiting,
              service.legs.indices.contains(service.legIndex) else { return nil }
        return service.legs[service.legIndex].destinationBuildingID
    }

    private func missedResidentBus(_ trip: World.ResidentBusTrip) -> Bool {
        world.day > trip.boardingDay ||
            (world.day == trip.boardingDay && Double(world.minute) >= trip.boardingMinute)
    }

    /// Retry after a missed round; if neither walking nor a future bus trip
    /// works, abandon at this safe stop under D-746.
    private func replanMissedResidentBus(_ i: Int) {
        guard var trip = world.people[i].residentBusTrip,
              trip.phase == .waiting, let position = world.people[i].position else { return }
        if resumeResidentBusJourneyOnFoot(i, destination: trip.destination) { return }
        guard !WorldCalendar.isFeastDay(day: world.day),
              let plan = residentBusPlan(from: position, to: trip.destination) else {
            abandonResidentBusJourney(i)
            return
        }
        let deadline = Double(world.minute) + plan.boardingDeadline
        trip.originStopID = plan.originStopID
        trip.destinationStopID = plan.destinationStopID
        trip.busIndex = plan.busIndex
        trip.boardingDay = world.day + Int(deadline / Double(Balance.minutesPerDay))
        trip.boardingMinute = deadline.truncatingRemainder(dividingBy: Double(Balance.minutesPerDay))
        if plan.approach.points.count <= 1 {
            trip.phase = .waiting
            world.people[i].journey = nil
        } else {
            trip.phase = .approaching
            world.people[i].journey = .init(purpose: trip.purpose, points: plan.approach.points)
        }
        world.people[i].residentBusTrip = trip
    }

    private func isPlannedResidentBoardingWindow(_ window: ResidentBusStopWindow,
                                                  trip: World.ResidentBusTrip) -> Bool {
        guard window.busIndex == (trip.busIndex ?? 0),
              window.stop.buildingID == trip.originStopID else { return false }
        let dayOffset = Double(trip.boardingDay) - Double(world.day)
        let deadline = dayOffset * Double(Balance.minutesPerDay) + trip.boardingMinute
        let minuteStart = Double(world.minute) - 1
        // A stop can be visited in an earlier round before the selected one.
        // Boarding then could turn a planned multi-stop ride into a one-stop
        // ride, contrary to D-728.
        let waitMinutes = max(Balance.busStopWaitMinutes,
                              world.busService?.forVehicle(trip.busIndex ?? 0)?.activeStopWaitMinutes ?? Balance.busStopWaitMinutes)
        return minuteStart + window.end > deadline - Double(waitMinutes) &&
            minuteStart + window.start <= deadline
    }

    func nextResidentBusStop(busIndex: Int = 0) -> (point: GridPoint, minutes: Double)? {
        guard let service = world.busService?.forVehicle(busIndex), service.phase != .parked,
              service.legs.indices.contains(service.legIndex) else { return nil }
        var elapsed = service.phase == .waiting ? service.waitRemaining : 0
        let start = service.legIndex + (service.phase == .waiting ? 1 : 0)
        if start < service.legs.count {
            for index in start..<service.legs.count {
                let leg = service.legs[index]
                if index == service.legIndex && service.phase == .travelling {
                    guard leg.points.indices.contains(service.edgeIndex) else { return nil }
                    elapsed += max(0, BusRoute.travelMinutes(on: leg,
                        distance: GridRoute.roadDistance(of: Array(leg.points[service.edgeIndex...]))) -
                        service.edgeElapsed)
                } else {
                    elapsed += leg.travelMinutes
                }
                if leg.destinationBuildingID != nil, let point = leg.points.last {
                    return (point, elapsed)
                }
            }
        }
        let live = world.liveBusStopIDs
        let stops = service.stops.filter { live.contains($0.buildingID) }
        guard !stops.isEmpty,
              let legs = try? BusRoute.plan(station: service.station,
                  stops: stops.map { .init(buildingID: $0.buildingID, road: $0.road) },
                  roads: Set(world.roads).union([service.station]), blocked: busRouteBlockedCells),
              let first = legs.first, first.destinationBuildingID != nil,
              let point = first.points.last else { return nil }
        elapsed = ceil(elapsed)
        let absolute = Double(world.minute) + elapsed
        let offset = Double(busIndex * 30)
        elapsed += ceil((absolute - offset) / 60) * 60 + offset - absolute
        return (point, elapsed + first.travelMinutes)
    }

    func abandonResidentBusJourney(_ i: Int) {
        guard world.people.indices.contains(i), let trip = world.people[i].residentBusTrip else { return }
        if case .failure(let error) = recoverRestaurantFoodForCarrier(world.people[i].id) {
            world.simulationError = "Cannot recover restaurant food after an abandoned bus trip: \(error)."
            return
        }
        world.people[i].residentBusTrip = nil
        world.people[i].journey = nil
        if world.people[i].newspaperFoodTrip == nil {
            world.people[i].job = nil
        }
        emit(.busJourneyFailed, severity: .normal, person: world.people[i],
             details: [EventFact(key: "destination", text: nil, number: nil,
                                 entityID: trip.destinationStopID)])
    }

    func resumeResidentBusJourneyOnFoot(_ i: Int, destination: GridPoint) -> Bool {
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
            return false
        }
        var points = path.points
        if next != nil { points.insert(position, at: 0) }
        let purpose = world.people[i].residentBusTrip?.purpose ?? old?.purpose ?? .workplace
        var journey = World.Journey(purpose: purpose, points: points,
                                    targetID: world.people[i].residentBusTrip?.targetID ?? old?.targetID)
        if next != nil { journey.remainingOnEdge = old?.remainingOnEdge ?? 0 }
        world.people[i].journey = journey
        world.people[i].residentBusTrip?.phase = .walking
        return true
    }
}
