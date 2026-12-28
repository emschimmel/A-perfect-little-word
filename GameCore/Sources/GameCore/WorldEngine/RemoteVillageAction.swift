import Foundation

public enum RemoteVillageAction: Codable, Equatable, Sendable {
    case openCastleBridge
    case renameMeadowHorse(id: ID, name: String)
    case greetResident(id: ID)
}

public struct RemoteVillageActionRequest: Codable, Equatable, Sendable {
    public let requestID: UUID
    public let sourceID: String
    public let destinationID: String
    public let action: RemoteVillageAction

    public var isValid: Bool {
        !sourceID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            !destinationID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            sourceID != destinationID
    }

    public init(requestID: UUID, sourceID: String, destinationID: String, action: RemoteVillageAction) {
        self.requestID = requestID
        self.sourceID = sourceID
        self.destinationID = destinationID
        self.action = action
    }
}

public struct RemoteVillageActionReply: Codable, Equatable, Sendable {
    public let request: RemoteVillageActionRequest
    public let succeeded: Bool
}

struct ReceivedRemoteVillageAction: Codable, Equatable, Sendable {
    let request: RemoteVillageActionRequest
    let reply: RemoteVillageActionReply
}

public enum RemoteVillageActionError: Error, Equatable, Sendable {
    case invalidRequest
    case requestConflict
    case gameOver
    case simulationFailed
}

extension GameEngine {
    public var pendingRemoteVillageActions: [RemoteVillageActionRequest] {
        world.pendingRemoteVillageActions ?? []
    }

    public func queueRemoteVillageAction(
        _ request: RemoteVillageActionRequest
    ) -> Result<RemoteVillageActionRequest, RemoteVillageActionError> {
        guard request.isValid else { return .failure(.invalidRequest) }
        let matches = pendingRemoteVillageActions.filter { $0.requestID == request.requestID }
        guard matches.count <= 1 else { return .failure(.requestConflict) }
        if let existing = matches.first {
            return existing == request ? .success(existing) : .failure(.requestConflict)
        }
        guard !(world.completedRemoteVillageActions ?? []).contains(where: {
            $0.request.requestID == request.requestID
        }), !pendingRemoteVillageActions.contains(where: {
            $0.destinationID == request.destinationID && $0.action == request.action
        }) else { return .failure(.requestConflict) }
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        world.pendingRemoteVillageActions = pendingRemoteVillageActions + [request]
        return .success(request)
    }

    public func cancelRemoteVillageAction(requestID: UUID) -> Result<Void, RemoteVillageActionError> {
        guard pendingRemoteVillageActions.filter({ $0.requestID == requestID }).count == 1 else {
            return .failure(.invalidRequest)
        }
        world.pendingRemoteVillageActions?.removeAll { $0.requestID == requestID }
        return .success(())
    }

    public func applyRemoteVillageAction(
        _ request: RemoteVillageActionRequest, sourceID: String
    ) -> Result<RemoteVillageActionReply, RemoteVillageActionError> {
        guard request.isValid, request.sourceID == sourceID else { return .failure(.invalidRequest) }
        let matches = (world.receivedRemoteVillageActions ?? []).filter {
            $0.request.sourceID == sourceID && $0.request.requestID == request.requestID
        }
        guard matches.count <= 1 else { return .failure(.requestConflict) }
        if let existing = matches.first {
            return existing.request == request ? .success(existing.reply) : .failure(.requestConflict)
        }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        if world.gameOver {
            let reply = RemoteVillageActionReply(request: request, succeeded: false)
            world.receivedRemoteVillageActions = (world.receivedRemoteVillageActions ?? []) +
                [.init(request: request, reply: reply)]
            return .success(reply)
        }
        let succeeded: Bool
        switch request.action {
        case .openCastleBridge:
            succeeded = openCastleBridge()
        case .renameMeadowHorse(let id, let name):
            succeeded = renameMeadowHorse(id: id, name: name)
        case .greetResident(let id):
            succeeded = world.people.contains { $0.id == id && !$0.isDead }
            if succeeded { registerMoodBoost(personID: id) }
        }
        let reply = RemoteVillageActionReply(request: request, succeeded: succeeded)
        world.receivedRemoteVillageActions = (world.receivedRemoteVillageActions ?? []) +
            [.init(request: request, reply: reply)]
        return .success(reply)
    }

    public func receiveRemoteVillageActionReply(
        _ reply: RemoteVillageActionReply, sourceID: String
    ) -> Result<Void, RemoteVillageActionError> {
        guard reply.request.isValid, reply.request.destinationID == sourceID else {
            return .failure(.invalidRequest)
        }
        let completed = (world.completedRemoteVillageActions ?? []).filter {
            $0.request.requestID == reply.request.requestID
        }
        guard completed.count <= 1 else { return .failure(.requestConflict) }
        if let existing = completed.first {
            return existing == reply ? .success(()) : .failure(.requestConflict)
        }
        let matches = pendingRemoteVillageActions.filter { $0.requestID == reply.request.requestID }
        guard matches.count == 1, matches.first == reply.request else {
            return .failure(.invalidRequest)
        }
        world.pendingRemoteVillageActions?.removeAll { $0.requestID == reply.request.requestID }
        world.completedRemoteVillageActions = (world.completedRemoteVillageActions ?? []) + [reply]
        return .success(())
    }
}
