import Foundation

public enum RemoteFairAction: Codable, Equatable, Sendable {
    case admission
    case food(FairFoodStallSide)
    case ride(FairWalkAttraction)
}

public struct RemoteFairActionRequest: Codable, Equatable, Sendable {
    public let requestID: UUID
    public let sourceID: String
    public let destinationID: String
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
        return validID(sourceID) && validID(destinationID) && sourceID != destinationID && day > 0
    }
}

public enum RemoteFairActionOutcome: Codable, Equatable, Sendable {
    public enum Rejection: String, Codable, Equatable, Sendable {
        case closed, unavailable, admissionRequired, busy, invalidRequest, overflow
    }

    case admitted(FairVisitorAdmissionResult)
    case foodServed
    case rideStarted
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
        case (.admission, .admitted), (.food, .foodServed), (.ride, .rideStarted), (_, .rejected):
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

    /// Only replays a previously settled action. New actions require physical
    /// access and ride-exclusivity checks that this lookup does not provide.
    public func replayRemoteFairAction(_ request: RemoteFairActionRequest)
        -> Result<RemoteFairActionReply?, RemoteFairActionError> {
        guard request.isValid else { return .failure(.invalidRequest) }
        guard let fair = world.fairState else { return .success(nil) }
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
        }
        return .success(RemoteFairActionReply(request: request, outcome: outcome))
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
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard request.day == world.day else { return .failure(.staleRequest) }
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
            return existing == reply ? .success(()) : .failure(.requestConflict)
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
