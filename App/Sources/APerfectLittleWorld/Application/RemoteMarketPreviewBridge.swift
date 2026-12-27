import Foundation
import GameCore

@MainActor
final class RemoteMarketPreviewBridge: ObservableObject {
    struct Pending {
        let requestID: UUID
        let participantID: String
        let marketID: ID
        let generation: Int
        let started: Date
    }

    @Published private(set) var pending: Pending?
    @Published private(set) var preview: LANMarketPreview?

    func begin(participantID: String, marketID: ID, generation: Int) -> UUID? {
        if let pending, Date().timeIntervalSince(pending.started) < 5 { return nil }
        if pending != nil { preview = nil }
        let id = UUID()
        pending = Pending(requestID: id, participantID: participantID, marketID: marketID,
                          generation: generation, started: Date())
        return id
    }

    func apply(_ value: LANMarketPreview, from participantID: String, generation: Int) {
        guard let pending, pending.requestID == value.requestID, pending.marketID == value.marketID,
              pending.participantID == participantID, pending.generation == generation else { return }
        self.pending = nil
        preview = value
    }

    func fail(_ requestID: UUID) {
        guard pending?.requestID == requestID else { return }
        pending = nil
        preview = nil
    }

    @discardableResult
    func fail(_ requestID: UUID, from participantID: String, generation: Int) -> Bool {
        guard let pending, pending.requestID == requestID,
              pending.participantID == participantID, pending.generation == generation else { return false }
        fail(requestID)
        return true
    }

    func clear() {
        pending = nil
        preview = nil
    }
}
