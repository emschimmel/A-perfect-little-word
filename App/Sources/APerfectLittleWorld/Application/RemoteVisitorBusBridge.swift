import Foundation
import GameCore

@MainActor
final class RemoteVisitorBusBridge: ObservableObject {
    struct Pending {
        let request: RemoteVisitorBusRequest
        let generation: Int
        var sentAt: Date
    }

    struct PreviewRequest {
        let requestID: UUID
        let destinationID: String
        let origin: ID
        let generation: Int
        let sentAt: Date
        let rideID: UUID?
    }

    @Published private(set) var pending: Pending?
    @Published private(set) var preview: VisitorBusPreview?
    @Published private(set) var previewRequest: PreviewRequest?
    @Published private(set) var action: VisitorBusAction?
    @Published private(set) var destinationID: String?
    @Published private(set) var rideID: UUID?
    private(set) var rideDestinationStopID: ID?
    private var statusRequestID: UUID?
    private var statusSentAt: Date?
    private var waitPreviewSentAt: Date?

    func begin(_ request: RemoteVisitorBusRequest, generation: Int) -> Bool {
        guard pending == nil else { return false }
        switch request.command {
        case .begin:
            guard action == nil, rideID == nil else { return false }
        case .cancel(let id), .finish(let id):
            guard rideID == id, destinationID == request.destinationID else { return false }
        }
        pending = Pending(request: request, generation: generation, sentAt: Date())
        return true
    }

    func discardUnsent(_ requestID: UUID) {
        guard pending?.request.requestID == requestID else { return }
        pending = nil
    }

    func beginPreview(destinationID: String, origin: ID, generation: Int) -> UUID? {
        guard previewRequest == nil, pending == nil, action == nil else { return nil }
        let id = UUID()
        preview = nil
        previewRequest = PreviewRequest(requestID: id, destinationID: destinationID, origin: origin,
                                        generation: generation, sentAt: Date(), rideID: nil)
        return id
    }

    func beginWaitPreview(generation: Int) -> UUID? {
        guard let action, action.phase == .waiting, let destinationID, let rideID,
              pending == nil, previewRequest == nil,
              waitPreviewSentAt.map({ Date().timeIntervalSince($0) >= 5 }) ?? true else { return nil }
        let now = Date()
        let id = UUID()
        previewRequest = PreviewRequest(requestID: id, destinationID: destinationID,
                                        origin: action.originStopID, generation: generation,
                                        sentAt: now, rideID: rideID)
        waitPreviewSentAt = now
        return id
    }

    @discardableResult
    func receivePreview(requestID: UUID, origin: ID, value: VisitorBusPreview?,
                        from sourceID: String, generation: Int) -> Bool {
        guard let request = previewRequest, request.requestID == requestID, request.origin == origin,
              request.destinationID == sourceID, request.generation == generation else { return false }
        previewRequest = nil
        if let rideID = request.rideID {
            guard self.rideID == rideID, action?.phase == .waiting else { return false }
        }
        preview = value
        return true
    }

    func retryPendingIfNeeded() -> RemoteVisitorBusRequest? {
        guard var pending, Date().timeIntervalSince(pending.sentAt) >= 5 else { return nil }
        pending.sentAt = Date()
        self.pending = pending
        return pending.request
    }

    func expirePreviewIfNeeded() -> Bool {
        guard let request = previewRequest, Date().timeIntervalSince(request.sentAt) >= 5 else { return false }
        previewRequest = nil
        preview = nil
        return true
    }

    func clearPreview() {
        preview = nil
        previewRequest = nil
    }

    @discardableResult
    func receive(_ reply: RemoteVisitorBusReply, from sourceID: String, generation: Int) -> Bool {
        guard let pending, pending.generation == generation, pending.request == reply.request,
              reply.request.destinationID == sourceID else { return false }
        self.pending = nil
        switch reply.outcome {
        case .started(let action):
            self.action = action
            destinationID = sourceID
            rideID = reply.request.requestID
            rideDestinationStopID = action.destinationStopID
        case .cancelled, .finished:
            clear()
        case .rejected:
            break
        }
        return true
    }

    func beginStatus() -> UUID? {
        if let sent = statusSentAt, Date().timeIntervalSince(sent) >= 5 {
            statusRequestID = nil
            statusSentAt = nil
        }
        guard statusRequestID == nil, pending == nil, rideID != nil, destinationID != nil else { return nil }
        let id = UUID()
        statusRequestID = id
        statusSentAt = Date()
        return id
    }

    @discardableResult
    func receiveStatus(requestID: UUID, rideID: UUID, action: VisitorBusAction?,
                       from sourceID: String) -> Bool {
        guard statusRequestID == requestID, self.rideID == rideID, destinationID == sourceID else { return false }
        statusRequestID = nil
        statusSentAt = nil
        self.action = action
        if action == nil {
            clear()
        } else if action?.phase != .waiting {
            if previewRequest?.rideID != nil { previewRequest = nil }
            preview = nil
            waitPreviewSentAt = nil
        }
        return true
    }

    @discardableResult
    func fail(_ requestID: UUID, from sourceID: String) -> Bool {
        if let previewRequest, previewRequest.requestID == requestID,
           previewRequest.destinationID == sourceID {
            self.previewRequest = nil
            preview = nil
            return true
        }
        if statusRequestID == requestID, destinationID == sourceID {
            statusRequestID = nil
            statusSentAt = nil
            return true
        }
        guard let pending, pending.request.requestID == requestID,
              pending.request.destinationID == sourceID else { return false }
        return true
    }

    func clear() {
        pending = nil
        preview = nil
        previewRequest = nil
        action = nil
        destinationID = nil
        rideID = nil
        rideDestinationStopID = nil
        statusRequestID = nil
        statusSentAt = nil
        waitPreviewSentAt = nil
    }
}
