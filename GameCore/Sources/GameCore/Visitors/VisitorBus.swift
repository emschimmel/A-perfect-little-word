import Foundation

public enum VisitorBusError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, actionAlreadyActive
    case serviceUnavailable, stopUnavailable, sameStop, invalidPosition
    case actionNotWaiting, actionNotFinished
}

public struct VisitorBusPreview: Sendable {
    public let stops: [BusStopView]
    public let route: [GridPoint]
    public let arrivalMinutes: Double
}

public struct RemoteVisitorBusAction: Codable, Equatable, Sendable {
    public let playerID: String
    public var action: VisitorBusAction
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
                action.originStopID != action.destinationStopID &&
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
            try BusRoute.plan(station: service.station,
                stops: stops.filter { $0.buildingID != 0 }.map { .init(buildingID: $0.buildingID, road: $0.road) },
            roads: Set(world.roads).union([service.station]), blocked: busRouteBlockedCells)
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
        func result(_ minutes: Double) -> Result<VisitorBusPreview, VisitorBusError> {
            .success(.init(stops: views, route: route, arrivalMinutes: minutes))
        }
        if originStopID == 0 && service.phase == .parked { return result(0) }
        var elapsed = 0.0
        if service.phase != .parked {
            guard service.legs.indices.contains(service.legIndex) else {
                return .failure(.serviceUnavailable)
            }
            if service.phase == .waiting {
                if service.legs[service.legIndex].destinationBuildingID == originStopID {
                    return result(0)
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
                    (originStopID == 0 && leg.destinationBuildingID == nil) { return result(elapsed) }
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
        for leg in nextRound {
            elapsed += leg.travelMinutes
            if leg.destinationBuildingID == originStopID { return result(elapsed) }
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

    public func removeRemoteVisitorBusAction(playerID: String) {
        world.remoteVisitorBusActions?.removeAll { $0.playerID == playerID }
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
