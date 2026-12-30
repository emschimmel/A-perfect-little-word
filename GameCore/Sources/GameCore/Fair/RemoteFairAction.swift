import Foundation

public enum RemoteFairAction: Codable, Equatable, Sendable {
    case admission
    case food(FairFoodStallSide)
    case ride(FairWalkAttraction)
    case rideFinish(UUID)
}

public struct RemoteFairActionRequest: Codable, Equatable, Sendable {
    public let requestID: UUID
    public let sourceID: String
    public let destinationID: String
    /// Day in the destination village; multiplayer villages can have different days.
    public let day: Int
    public let action: RemoteFairAction

    public init(requestID: UUID, sourceID: String, destinationID: String, day: Int,
                action: RemoteFairAction) {
        self.requestID = requestID
        self.sourceID = sourceID
        self.destinationID = destinationID
        self.day = day
        self.action = action
    }

    public var isValid: Bool {
        func validID(_ value: String) -> Bool {
            !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && value.count <= 128
        }
        guard validID(sourceID), validID(destinationID), sourceID != destinationID, day > 0 else {
            return false
        }
        if case .rideFinish(let startID) = action { return startID != requestID }
        return true
    }
}

public enum RemoteFairActionOutcome: Codable, Equatable, Sendable {
    public enum Rejection: String, Codable, Equatable, Sendable {
        case closed, unavailable, admissionRequired, busy, invalidRequest, overflow
    }

    case admitted(FairVisitorAdmissionResult)
    case foodServed
    case rideStarted
    case rideFinished
    case rejected(Rejection)
}

public struct RemoteFairActionReply: Codable, Equatable, Sendable {
    public let request: RemoteFairActionRequest
    public let outcome: RemoteFairActionOutcome

    public init(request: RemoteFairActionRequest, outcome: RemoteFairActionOutcome) {
        self.request = request
        self.outcome = outcome
    }

    public var isValid: Bool {
        guard request.isValid else { return false }
        switch (request.action, outcome) {
        case (.admission, .admitted), (.food, .foodServed), (.ride, .rideStarted),
             (.rideFinish, .rideFinished), (_, .rejected):
            return true
        default:
            return false
        }
    }
}

public enum RemoteFairActionError: Error, Equatable, Sendable {
    case invalidRequest, requestConflict, staleRequest, gameOver, simulationFailed
}

extension GameEngine {
    public var pendingRemoteFairActions: [RemoteFairActionRequest] {
        world.pendingRemoteFairActions ?? []
    }

    /// Starts acknowledged by this world without a queued or completed finish.
    /// The caller excludes a ride that is still active in the current scene.
    public var remoteFairRidesNeedingFinish: [RemoteFairActionRequest] {
        let completed = world.completedRemoteFairActions ?? []
        let finishes = pendingRemoteFairActions + completed.compactMap { reply in
            guard case .rideFinished = reply.outcome else { return nil }
            return reply.request
        }
        return completed.compactMap { reply in
            guard case .ride = reply.request.action, case .rideStarted = reply.outcome else { return nil }
            let start = reply.request
            guard !finishes.contains(where: {
                guard $0.sourceID == start.sourceID, $0.destinationID == start.destinationID,
                      case .rideFinish(let startID) = $0.action else { return false }
                return startID == start.requestID
            }) else { return nil }
            return start
        }
    }

    /// Only replays a previously settled action. New actions require physical
    /// access and ride-exclusivity checks that this lookup does not provide.
    public func replayRemoteFairAction(_ request: RemoteFairActionRequest)
        -> Result<RemoteFairActionReply?, RemoteFairActionError> {
        guard request.isValid else { return .failure(.invalidRequest) }
        guard let fair = world.fairState else { return .success(nil) }
        if let result = fair.replayedRejection(request) {
            switch result {
            case .success(let reply): return .success(reply)
            case .failure(let error): return .failure(error)
            }
        }
        let outcome: RemoteFairActionOutcome
        switch request.action {
        case .admission:
            guard let result = fair.replayedAdmission(.remote(
                playerID: request.sourceID, requestID: request.requestID, day: request.day
            )) else { return .success(nil) }
            switch result {
            case .success(let admission): outcome = .admitted(admission)
            case .failure: return .failure(.requestConflict)
            }
        case .food(let side):
            guard let result = fair.replayedFoodPortion(
                playerID: request.sourceID, requestID: request.requestID, day: request.day, side: side
            ) else { return .success(nil) }
            switch result {
            case .success: outcome = .foodServed
            case .failure: return .failure(.requestConflict)
            }
        case .ride(let attraction):
            guard let result = fair.replayedRideStart(
                playerID: request.sourceID, requestID: request.requestID, day: request.day,
                attraction: attraction
            ) else { return .success(nil) }
            switch result {
            case .success: outcome = .rideStarted
            case .failure: return .failure(.requestConflict)
            }
        case .rideFinish(let startID):
            guard let result = fair.replayedRideFinish(
                playerID: request.sourceID, requestID: request.requestID, day: request.day, startID: startID
            ) else { return .success(nil) }
            switch result {
            case .success: outcome = .rideFinished
            case .failure: return .failure(.requestConflict)
            }
        }
        return .success(RemoteFairActionReply(request: request, outcome: outcome))
    }

    /// Persists an idempotent rejection along with the fair state. The caller
    /// must save the resulting world before sending the reply.
    public func rejectRemoteFairAction(
        _ request: RemoteFairActionRequest, reason: RemoteFairActionOutcome.Rejection
    ) -> Result<RemoteFairActionReply, RemoteFairActionError> {
        switch replayRemoteFairAction(request) {
        case .failure(let error): return .failure(error)
        case .success(let reply?): return .success(reply)
        case .success(nil): break
        }
        if world.gameOver {
            guard case .rideFinish = request.action else { return .failure(.gameOver) }
        }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        var fair = world.fairState ?? FairState()
        let reply = RemoteFairActionReply(request: request, outcome: .rejected(reason))
        fair.recordRejection(reply)
        world.fairState = fair
        return .success(reply)
    }

    /// Commits an authenticated owner's finish and its replay receipt together.
    /// The caller verifies the rider has left and saves before replying.
    public func recordRemoteFairRideFinish(_ request: RemoteFairActionRequest)
        -> Result<RemoteFairActionReply, RemoteFairActionError> {
        guard request.isValid, case .rideFinish(let startID) = request.action else {
            return .failure(.invalidRequest)
        }
        switch replayRemoteFairAction(request) {
        case .failure(let error): return .failure(error)
        case .success(let reply?): return .success(reply)
        case .success(nil): break
        }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard request.day <= world.day else { return .failure(.staleRequest) }
        guard var fair = world.fairState else { return .failure(.invalidRequest) }
        switch fair.releaseRemoteRide(playerID: request.sourceID, requestID: startID) {
        case .failure: return .failure(.invalidRequest)
        case .success: break
        }
        fair.recordRideFinish(playerID: request.sourceID, requestID: request.requestID,
                              day: request.day, startID: startID)
        world.fairState = fair
        return .success(RemoteFairActionReply(request: request, outcome: .rideFinished))
    }

    /// A queued request must be saved before it is sent. It grants no access.
    public func queueRemoteFairAction(_ request: RemoteFairActionRequest)
        -> Result<RemoteFairActionRequest, RemoteFairActionError> {
        guard request.isValid else { return .failure(.invalidRequest) }
        let matches = pendingRemoteFairActions.filter { $0.requestID == request.requestID }
        guard matches.count <= 1 else { return .failure(.requestConflict) }
        if let existing = matches.first {
            return existing == request ? .success(existing) : .failure(.requestConflict)
        }
        guard !(world.completedRemoteFairActions ?? []).contains(where: {
            $0.request.requestID == request.requestID
        }), !pendingRemoteFairActions.contains(where: {
            $0.sourceID == request.sourceID && $0.destinationID == request.destinationID &&
                $0.day == request.day && $0.action == request.action
        }) else { return .failure(.requestConflict) }
        if world.gameOver {
            guard case .rideFinish = request.action else { return .failure(.gameOver) }
        }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        world.pendingRemoteFairActions = pendingRemoteFairActions + [request]
        return .success(request)
    }

    /// The caller authenticates the destination and saves before acknowledging.
    public func receiveRemoteFairActionReply(_ reply: RemoteFairActionReply, sourceID: String)
        -> Result<Void, RemoteFairActionError> {
        guard reply.isValid, reply.request.destinationID == sourceID else {
            return .failure(.invalidRequest)
        }
        let completed = (world.completedRemoteFairActions ?? []).filter {
            $0.request.requestID == reply.request.requestID
        }
        guard completed.count <= 1 else { return .failure(.requestConflict) }
        if let existing = completed.first {
            if existing == reply { return .success(()) }
            if existing.request == reply.request, case .ride = reply.request.action,
               case .rideStarted = existing.outcome, case .rejected(.unavailable) = reply.outcome {
                return .success(())
            }
            return .failure(.requestConflict)
        }
        let matches = pendingRemoteFairActions.filter { $0.requestID == reply.request.requestID }
        guard matches.count == 1, matches.first == reply.request else {
            return .failure(.invalidRequest)
        }
        world.pendingRemoteFairActions?.removeAll { $0.requestID == reply.request.requestID }
        world.completedRemoteFairActions = (world.completedRemoteFairActions ?? []) + [reply]
        return .success(())
    }
}
