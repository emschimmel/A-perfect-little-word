import Foundation

public enum VisitorBusError: Error, Codable, Equatable, Sendable {
    case gameOver, simulationFailed, actionAlreadyActive
    case serviceUnavailable, stopUnavailable, sameStop, invalidPosition
    case actionNotWaiting, actionNotFinished
}

public struct VisitorBusPreview: Codable, Equatable, Sendable {
    public let stops: [BusStopView]
    public let route: [GridPoint]
    public let arrivalMinutes: Double
    public var timetable: [VisitorBusArrival]? = nil
    public var timetableDay: Int? = nil
    public var timetableMinute: Int? = nil
    public var timetableComplete: Bool? = nil
}

public struct VisitorBusArrival: Codable, Equatable, Sendable {
    public let buildingID: ID
    public let minutes: Double
}

public struct RemoteVisitorBusAction: Codable, Equatable, Sendable {
    public let playerID: String
    public var action: VisitorBusAction
    public var requestID: UUID? = nil
}

public enum RemoteVisitorBusCommand: Codable, Equatable, Sendable {
    case begin(origin: ID, destination: ID, x: Double, z: Double)
    case cancel(rideID: UUID)
    case finish(rideID: UUID)
}

public struct RemoteVisitorBusRequest: Codable, Equatable, Sendable {
    public let requestID: UUID
    public let sourceID: String
    public let destinationID: String
    public let command: RemoteVisitorBusCommand

    public init(requestID: UUID, sourceID: String, destinationID: String, command: RemoteVisitorBusCommand) {
        self.requestID = requestID
        self.sourceID = sourceID
        self.destinationID = destinationID
        self.command = command
    }

    public var isValid: Bool {
        guard !sourceID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !destinationID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              sourceID.count <= 128, destinationID.count <= 128, sourceID != destinationID else { return false }
        if case .begin(let origin, let destination, let x, let z) = command {
            return origin >= 0 && destination >= 0 && origin != destination && x.isFinite && z.isFinite
        }
        return true
    }
}

public enum RemoteVisitorBusOutcome: Codable, Equatable, Sendable {
    case started(VisitorBusAction)
    case cancelled
    case finished(VisitorBusAction)
    case rejected(VisitorBusError)
}

public struct RemoteVisitorBusReply: Codable, Equatable, Sendable {
    public let request: RemoteVisitorBusRequest
    public let outcome: RemoteVisitorBusOutcome

    public var isValid: Bool {
        guard request.isValid else { return false }
        switch (request.command, outcome) {
        case let (.begin(origin, destination, x, z), .started(action)):
            return action.isValidRemotePresentation &&
                action.originStopID == origin && action.destinationStopID == destination &&
                action.originX == x && action.originZ == z &&
                (action.phase == .waiting || action.phase == .riding)
        case (.cancel, .cancelled):
            return true
        case (.finish, .finished(let action)):
            return action.isValidRemotePresentation &&
                (action.phase == .arrived || action.phase == .destinationRemoved || action.phase == .originRemoved)
        case (_, .rejected):
            return true
        default:
            return false
        }
    }
}

struct ReceivedRemoteVisitorBusCommand: Codable, Equatable, Sendable {
    let reply: RemoteVisitorBusReply
}

public enum RemoteVisitorBusCommandError: Error, Equatable, Sendable {
    case invalidRequest, requestConflict, gameOver, simulationFailed
}

extension GameEngine {
    public var remoteVisitorBusActions: [RemoteVisitorBusAction] {
        world.remoteVisitorBusActions ?? []
    }

    private func liveBusStopIDs() -> Set<ID> {
        world.liveBusStopIDs
    }

    func validateVisitorBusAction() {
        let remote = remoteVisitorBusActions
        let playerIDs = remote.map(\.playerID)
        guard Set(playerIDs).count == playerIDs.count,
              playerIDs.allSatisfy({
                  !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && $0.count <= 128
              }) else {
            world.simulationError = "Saved remote visitor bus actions are invalid."
            return
        }
        let receipts = world.receivedRemoteVisitorBusCommands ?? []
        guard Set(receipts.map(\.reply.request.requestID)).count == receipts.count,
              receipts.allSatisfy({ $0.reply.isValid }),
              remote.allSatisfy({ action in
                  guard let requestID = action.requestID else { return true }
                  return receipts.contains { receipt in
                      guard receipt.reply.request.requestID == requestID,
                            receipt.reply.request.sourceID == action.playerID else { return false }
                      if case .started = receipt.reply.outcome { return true }
                      return false
                  }
              }) else {
            world.simulationError = "Saved remote visitor bus receipts are invalid."
            return
        }
        let local: [VisitorBusAction]
        if case .bus(let action) = world.visitorAction { local = [action] } else { local = [] }
        guard !(local + remote.map(\.action)).isEmpty else { return }
        let isStationStop = { (id: ID) in id == 0 && self.world.busService != nil }
        let validID = { (id: ID) in (id > 0 && id < self.world.nextID) || isStationStop(id) }
        guard world.busService != nil, (local + remote.map(\.action)).allSatisfy({ action in
            let validArrival: Bool
            if action.phase == .arrived, let id = action.arrivalStopID,
               let dx = action.arrivalOffsetX, let dy = action.arrivalOffsetY {
                validArrival = action.arrivalRoad != nil && validID(id) &&
                    [(0, -1), (1, 0), (0, 1), (-1, 0)].contains { $0 == (dx, dy) }
            } else {
                validArrival = action.phase != .arrived && action.arrivalStopID == nil &&
                    action.arrivalRoad == nil && action.arrivalOffsetX == nil && action.arrivalOffsetY == nil
            }
            return validID(action.originStopID) && validID(action.destinationStopID) &&
                (action.phase != .waiting || action.originStopID != action.destinationStopID) &&
                action.originX.isFinite && action.originZ.isFinite &&
                (0...1).contains(action.busIndex ?? 0) && validArrival
        }) else {
            world.simulationError = "Saved visitor bus action is invalid."
            return
        }
    }

    /// Preview uses a copy of the active round and, if necessary, the next
    /// complete round. It does not change the bus or consume random state.
    public func visitorBusPreview(originStopID: ID) -> Result<VisitorBusPreview, VisitorBusError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let service = world.busService else { return .failure(.serviceUnavailable) }
        let first = visitorBusPreview(originStopID: originStopID, service: service, busIndex: 0)
        guard let second = service.forVehicle(1) else { return first }
        let other = visitorBusPreview(originStopID: originStopID, service: second, busIndex: 1)
        switch (first, other) {
        case let (.success(a), .success(b)):
            return .success(a.arrivalMinutes <= b.arrivalMinutes ? a : b)
        case (.success, .failure): return first
        case (.failure, .success): return other
        case (.failure, .failure): return first
        }
    }

    private func visitorBusPreview(originStopID: ID, service: World.BusService,
                                   busIndex: Int) -> Result<VisitorBusPreview, VisitorBusError> {
        let live = liveBusStopIDs()
        var stops = service.stops.filter { live.contains($0.buildingID) }
        // Station is also a stop/destination.
        let stationStop = World.BusService.Stop(buildingID: 0, road: service.stationRoad,
            offsetX: service.station.x - service.stationRoad.x,
            offsetY: service.station.y - service.stationRoad.y)
        stops.append(stationStop)
        guard stops.contains(where: { $0.buildingID == originStopID }) else {
            return .failure(.stopUnavailable)
        }
        func planNextRound() throws -> [BusRoute.Leg] {
            try plannedBusRound(service: service,
                stops: stops.filter { $0.buildingID != 0 }, busIndex: busIndex)
        }
        let parkedRound: [BusRoute.Leg]?
        if service.phase == .parked {
            do { parkedRound = try planNextRound() }
            catch { return .failure(.serviceUnavailable) }
        } else {
            parkedRound = nil
        }
        let displayedLegs = parkedRound ?? service.legs
        var route = displayedLegs.reduce(into: [GridPoint]()) { points, leg in
            points.append(contentsOf: points.last == leg.points.first ? leg.points.dropFirst() : leg.points[...])
        }
        let views = stops.map {
            BusStopView(buildingID: $0.buildingID, road: $0.road,
                        offsetX: $0.offsetX, offsetY: $0.offsetY,
                        isStation: $0.buildingID == 0)
        }
        func result(_ minutes: Double, remaining: ArraySlice<BusRoute.Leg>,
                    wait: Double, atStation: Bool = false,
                    newRound: Bool = false) -> Result<VisitorBusPreview, VisitorBusError> {
            var preview = VisitorBusPreview(stops: views, route: route, arrivalMinutes: minutes)
            var arrivals = [VisitorBusArrival(buildingID: originStopID, minutes: minutes)]
            var elapsed = minutes + wait
            var legs = Array(remaining)
            var needsDeparture = atStation
            var stopWait = newRound ? Balance.busStopWaitMinutes : service.activeStopWaitMinutes
            var completed = false
            var completedRound = false
            func day(at time: Double) -> Int? {
                guard time.isFinite, time >= 0,
                      let offset = Int(exactly: floor((Double(world.minute) + time) /
                                                      Double(Balance.minutesPerDay))) else { return nil }
                let (day, overflow) = world.day.addingReportingOverflow(offset)
                return overflow ? nil : day
            }
            guard let arrivalDay = day(at: minutes) else { return .success(preview) }
            if WorldCalendar.isFeastDay(day: arrivalDay) {
                if minutes > 0 && (arrivalDay != world.day || service.phase != .travelling ||
                    !service.legs.indices.contains(service.legIndex) ||
                    (service.legs[service.legIndex].destinationBuildingID ?? 0) != originStopID) {
                    return .success(preview)
                }
                completed = true
            }
            while !completed {
                if needsDeparture {
                    guard let departureDay = day(at: elapsed),
                          !WorldCalendar.isFeastDay(day: departureDay) else { break }
                    let next: [BusRoute.Leg]
                    do { next = try planNextRound() }
                    catch { return .success(preview) }
                    if world.fairResidentMovementBoundary?.stopsBusDeparture(legs: next) == true { break }
                    let atStationMinute = Double(world.minute) + ceil(elapsed)
                    let offset = Double(busIndex * 30)
                    let departure = ceil((atStationMinute - offset) / 60) * 60 + offset
                    elapsed = ceil(elapsed) + max(0, departure - atStationMinute)
                    guard let day = day(at: elapsed), !WorldCalendar.isFeastDay(day: day) else { break }
                    legs = next
                    needsDeparture = false
                    stopWait = Balance.busStopWaitMinutes
                }
                guard !legs.isEmpty else { break }
                for leg in legs {
                    elapsed += leg.travelMinutes
                    let id = leg.destinationBuildingID ?? 0
                    if id == originStopID {
                        completedRound = true
                        completed = true
                        break
                    }
                    guard let arrivalDay = day(at: elapsed) else { return .success(preview) }
                    arrivals.append(.init(buildingID: id, minutes: elapsed))
                    if WorldCalendar.isFeastDay(day: arrivalDay) { completed = true; break }
                    if leg.destinationBuildingID == nil {
                        needsDeparture = true
                        break
                    }
                    elapsed += Double(stopWait)
                }
                if !needsDeparture { completed = true }
            }
            preview.timetable = arrivals
            preview.timetableDay = world.day
            preview.timetableMinute = world.minute
            preview.timetableComplete = completedRound
            return .success(preview)
        }
        if originStopID == 0 && service.phase == .parked {
            return result(0, remaining: [], wait: 0, atStation: true)
        }
        var elapsed = 0.0
        if service.phase != .parked {
            guard service.legs.indices.contains(service.legIndex) else {
                return .failure(.serviceUnavailable)
            }
            if service.phase == .waiting {
                if service.legs[service.legIndex].destinationBuildingID == originStopID {
                    return result(0, remaining: service.legs.dropFirst(service.legIndex + 1),
                                  wait: service.waitRemaining)
                }
                elapsed = service.waitRemaining
            }
            for index in service.legIndex..<service.legs.count {
                let leg = service.legs[index]
                if index == service.legIndex {
                    if service.phase == .waiting { continue }
                    guard leg.points.indices.contains(service.edgeIndex) else {
                        return .failure(.serviceUnavailable)
                    }
                    let remainingPoints = leg.points[service.edgeIndex...]
                    let remaining = BusRoute.travelMinutes(on: leg,
                        distance: GridRoute.roadDistance(of: Array(remainingPoints)))
                    elapsed += max(0, remaining - service.edgeElapsed)
                } else {
                    elapsed += leg.travelMinutes
                }
                if leg.destinationBuildingID == originStopID ||
                    (originStopID == 0 && leg.destinationBuildingID == nil) {
                    return result(elapsed, remaining: service.legs.dropFirst(index + 1),
                                  wait: leg.destinationBuildingID == nil ? 0 : Double(service.activeStopWaitMinutes),
                                  atStation: leg.destinationBuildingID == nil)
                }
                if leg.destinationBuildingID != nil { elapsed += Double(service.activeStopWaitMinutes) }
            }
        }
        elapsed = ceil(elapsed)
        let atStationMinute = Double(world.minute) + elapsed
        let offset = Double(busIndex * 30)
        let departure = ceil((atStationMinute - offset) / 60) * 60 + offset
        elapsed += max(0, departure - atStationMinute)
        let nextRound: [BusRoute.Leg]
        if let parkedRound { nextRound = parkedRound }
        else {
            do { nextRound = try planNextRound() }
            catch { return .failure(.serviceUnavailable) }
            for leg in nextRound {
                route.append(contentsOf: route.last == leg.points.first ? leg.points.dropFirst() : leg.points[...])
            }
        }
        for (index, leg) in nextRound.enumerated() {
            elapsed += leg.travelMinutes
            if leg.destinationBuildingID == originStopID {
                return result(elapsed, remaining: nextRound.dropFirst(index + 1),
                              wait: Double(Balance.busStopWaitMinutes), newRound: true)
            }
            if leg.destinationBuildingID != nil { elapsed += Double(Balance.busStopWaitMinutes) }
        }
        return .failure(.stopUnavailable)
    }

    /// Begin waiting at a stop. The caller supplies the visitor's outdoor
    /// position so a saved wait can restore the same location.
    public func beginVisitorBusWait(originStopID: ID, destinationStopID: ID,
                                    originX: Double, originZ: Double)
        -> Result<Void, VisitorBusError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard world.visitorAction == nil else { return .failure(.actionAlreadyActive) }
        return makeVisitorBusWait(originStopID: originStopID, destinationStopID: destinationStopID,
                                  originX: originX, originZ: originZ).map {
            world.visitorAction = .bus($0)
        }
    }

    private func makeVisitorBusWait(originStopID: ID, destinationStopID: ID,
                                    originX: Double, originZ: Double)
        -> Result<VisitorBusAction, VisitorBusError> {
        guard originX.isFinite, originZ.isFinite else { return .failure(.invalidPosition) }
        guard let service = world.busService else { return .failure(.serviceUnavailable) }
        guard originStopID != destinationStopID else { return .failure(.sameStop) }
        let live = liveBusStopIDs().union([0]) // 0 = bus station
        let stopExists = { (id: ID) -> Bool in
            id == 0 || service.stops.contains(where: { $0.buildingID == id })
        }
        guard live.contains(originStopID), live.contains(destinationStopID),
              stopExists(originStopID), stopExists(destinationStopID) else {
            return .failure(.stopUnavailable)
        }
        let atOrigin = (0...1).first { index in
            guard let bus = service.forVehicle(index) else { return false }
            return (originStopID == 0 && bus.phase == .parked) ||
                (bus.phase == .waiting && bus.legs.indices.contains(bus.legIndex) &&
                 bus.legs[bus.legIndex].destinationBuildingID == originStopID)
        }
        return .success(.init(originStopID: originStopID,
            destinationStopID: destinationStopID, originX: originX, originZ: originZ,
            phase: atOrigin == nil ? .waiting : .riding, busIndex: atOrigin))
    }

    public func beginRemoteVisitorBusWait(playerID: String, originStopID: ID, destinationStopID: ID,
                                          originX: Double, originZ: Double)
        -> Result<VisitorBusAction, VisitorBusError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard !playerID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              playerID.count <= 128 else { return .failure(.invalidPosition) }
        guard !remoteVisitorBusActions.contains(where: { $0.playerID == playerID }) else {
            return .failure(.actionAlreadyActive)
        }
        return makeVisitorBusWait(originStopID: originStopID, destinationStopID: destinationStopID,
                                  originX: originX, originZ: originZ).map { action in
            world.remoteVisitorBusActions = (remoteVisitorBusActions +
                [RemoteVisitorBusAction(playerID: playerID, action: action)])
                .sorted { $0.playerID < $1.playerID }
            return action
        }
    }

    public func applyRemoteVisitorBusCommand(_ request: RemoteVisitorBusRequest, sourceID: String)
        -> Result<RemoteVisitorBusReply, RemoteVisitorBusCommandError> {
        guard request.isValid, request.sourceID == sourceID else { return .failure(.invalidRequest) }
        let matches = (world.receivedRemoteVisitorBusCommands ?? []).filter {
            $0.reply.request.requestID == request.requestID
        }
        guard matches.count <= 1 else { return .failure(.requestConflict) }
        if let receipt = matches.first {
            return receipt.reply.request == request ? .success(receipt.reply) : .failure(.requestConflict)
        }
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }

        let outcome: RemoteVisitorBusOutcome
        switch request.command {
        case .begin(let origin, let destination, let x, let z):
            switch beginRemoteVisitorBusWait(playerID: sourceID, originStopID: origin,
                                             destinationStopID: destination, originX: x, originZ: z) {
            case .success(let action):
                guard let index = world.remoteVisitorBusActions?.firstIndex(where: {
                    $0.playerID == sourceID
                }) else {
                    world.simulationError = "Remote visitor bus action could not be recorded."
                    return .failure(.simulationFailed)
                }
                world.remoteVisitorBusActions?[index].requestID = request.requestID
                outcome = .started(action)
            case .failure(let error):
                outcome = .rejected(error)
            }
        case .cancel(let rideID):
            guard remoteVisitorBusActions.first(where: { $0.playerID == sourceID })?.requestID == rideID else {
                return recordRemoteVisitorBusReply(request, outcome: .rejected(.actionNotWaiting))
            }
            switch cancelRemoteVisitorBusWait(playerID: sourceID) {
            case .success: outcome = .cancelled
            case .failure(let error): outcome = .rejected(error)
            }
        case .finish(let rideID):
            guard remoteVisitorBusActions.first(where: { $0.playerID == sourceID })?.requestID == rideID else {
                return recordRemoteVisitorBusReply(request, outcome: .rejected(.actionNotFinished))
            }
            switch acknowledgeRemoteVisitorBusEnd(playerID: sourceID) {
            case .success(let action): outcome = .finished(action)
            case .failure(let error): outcome = .rejected(error)
            }
        }
        return recordRemoteVisitorBusReply(request, outcome: outcome)
    }

    private func recordRemoteVisitorBusReply(_ request: RemoteVisitorBusRequest, outcome: RemoteVisitorBusOutcome)
        -> Result<RemoteVisitorBusReply, RemoteVisitorBusCommandError> {
        let reply = RemoteVisitorBusReply(request: request, outcome: outcome)
        world.receivedRemoteVisitorBusCommands = (world.receivedRemoteVisitorBusCommands ?? []) +
            [ReceivedRemoteVisitorBusCommand(reply: reply)]
        return .success(reply)
    }

    @discardableResult
    public func removeDisconnectedRemoteVisitorBusAction(playerID: String) -> Bool {
        guard remoteVisitorBusActions.contains(where: { $0.playerID == playerID }) else { return false }
        world.remoteVisitorBusActions?.removeAll { $0.playerID == playerID }
        return true
    }

    @discardableResult
    public func cancelRemoteVisitorBusWait(playerID: String) -> Result<Void, VisitorBusError> {
        guard let action = remoteVisitorBusActions.first(where: { $0.playerID == playerID })?.action,
              action.phase == .waiting else { return .failure(.actionNotWaiting) }
        world.remoteVisitorBusActions?.removeAll { $0.playerID == playerID }
        return .success(())
    }

    @discardableResult
    public func acknowledgeRemoteVisitorBusEnd(playerID: String) -> Result<VisitorBusAction, VisitorBusError> {
        guard let action = remoteVisitorBusActions.first(where: { $0.playerID == playerID })?.action,
              action.phase == .arrived || action.phase == .destinationRemoved ||
                action.phase == .originRemoved else { return .failure(.actionNotFinished) }
        world.remoteVisitorBusActions?.removeAll { $0.playerID == playerID }
        return .success(action)
    }

    @discardableResult
    public func cancelVisitorBusWait() -> Result<Void, VisitorBusError> {
        guard case .bus(let action) = world.visitorAction,
              action.phase == .waiting else { return .failure(.actionNotWaiting) }
        world.visitorAction = nil
        return .success(())
    }

    @discardableResult
    public func acknowledgeVisitorBusEnd() -> Result<VisitorBusAction, VisitorBusError> {
        guard case .bus(let action) = world.visitorAction,
              action.phase == .arrived || action.phase == .destinationRemoved ||
                action.phase == .originRemoved else {
            return .failure(.actionNotFinished)
        }
        world.visitorAction = nil
        return .success(action)
    }

    func reconcileVisitorBusDestination() {
        let live = liveBusStopIDs().union([0])
        func reconcile(_ action: inout VisitorBusAction) {
            guard action.phase == .waiting else { return }
            if !live.contains(action.destinationStopID) {
                action.phase = .destinationRemoved
            } else if !live.contains(action.originStopID) {
                action.phase = .originRemoved
            }
        }
        if case .bus(var action) = world.visitorAction {
            reconcile(&action)
            world.visitorAction = .bus(action)
        }
        if var remote = world.remoteVisitorBusActions {
            for index in remote.indices { reconcile(&remote[index].action) }
            world.remoteVisitorBusActions = remote
        }
    }

    func visitorBusArrived(at stop: World.BusService.Stop, laterStops: Set<ID>, busIndex: Int) {
        let stopID = stop.buildingID
        let live = liveBusStopIDs()
        func advance(_ action: inout VisitorBusAction) {
            switch action.phase {
            case .waiting where action.originStopID == stopID:
                action.phase = .riding
                action.busIndex = busIndex
            case .riding where (action.busIndex ?? 0) == busIndex && action.destinationStopID == stopID:
                action.phase = .arrived
                action.arrivalStopID = stopID
            case .riding where (action.busIndex ?? 0) == busIndex && action.destinationStopID != 0 &&
                !live.contains(action.destinationStopID) &&
                !laterStops.contains(action.destinationStopID):
                action.phase = .arrived
                action.arrivalStopID = stopID
            default:
                return
            }
            if action.phase == .arrived {
                action.arrivalRoad = stop.road
                action.arrivalOffsetX = stop.offsetX
                action.arrivalOffsetY = stop.offsetY
            }
        }
        if case .bus(var action) = world.visitorAction {
            advance(&action)
            world.visitorAction = .bus(action)
        }
        if var remote = world.remoteVisitorBusActions {
            for index in remote.indices { advance(&remote[index].action) }
            world.remoteVisitorBusActions = remote
        }
    }
}
