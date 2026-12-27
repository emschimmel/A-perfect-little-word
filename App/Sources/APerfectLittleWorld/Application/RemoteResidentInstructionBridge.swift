import Combine
import Foundation
import GameCore

@MainActor
final class RemoteResidentInstructionBridge: ObservableObject {
    struct Context: Equatable {
        let residentID: ID
        let participantID: String
        let generation: Int
    }

    private struct PendingPreview {
        let requestID: UUID
        let context: Context
        let carrying: Set<VisitorGiftRequest>
    }

    private struct PendingAction {
        let context: Context
    }

    @Published private(set) var preview: RemoteResidentInstructionPreview?
    @Published private(set) var previewContext: Context?
    @Published private(set) var giftRequests: [VisitorGiftRequest]?
    @Published private(set) var giftError: VisitorCommerceError?
    @Published private(set) var isLoadingPreview = false
    @Published private(set) var latestReply: RemoteResidentInstructionReply?
    private var pendingPreview: PendingPreview?
    private var pendingActions: [UUID: PendingAction] = [:]
    private var previewTimeout: Task<Void, Never>?
    private(set) var previewCarrying: Set<VisitorGiftRequest>?

    func requestPreview(
        context: Context, carrying: [VisitorGiftRequest],
        send: (UUID, ID, String, [VisitorGiftRequest]) -> Bool
    ) -> RemoteResidentInstructionPreview? {
        let carried = Set(carrying)
        if previewContext == context, previewCarrying == carried, let preview { return preview }
        if let pendingPreview, pendingPreview.context == context, pendingPreview.carrying == carried { return nil }
        previewTimeout?.cancel()
        preview = nil
        giftRequests = nil
        giftError = nil
        previewCarrying = nil
        previewContext = context
        let requestID = UUID()
        pendingPreview = PendingPreview(requestID: requestID, context: context, carrying: carried)
        isLoadingPreview = send(requestID, context.residentID, context.participantID, carrying)
        guard isLoadingPreview else {
            pendingPreview = nil
            previewContext = nil
            return nil
        }
        previewTimeout = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: 10_000_000_000)
            } catch {
                return
            }
            guard let self, self.pendingPreview?.requestID == requestID else { return }
            self.pendingPreview = nil
            self.isLoadingPreview = false
        }
        return nil
    }

    @discardableResult
    func receivePreview(requestID: UUID, residentID: ID, sourceID: String,
                        value: RemoteResidentInstructionPreview,
                        giftRequests: [VisitorGiftRequest]?, giftError: VisitorCommerceError?) -> Bool {
        guard let pendingPreview, pendingPreview.requestID == requestID,
              pendingPreview.context.residentID == residentID,
              pendingPreview.context.participantID == sourceID,
              value.isValid, (giftRequests == nil) != (giftError == nil),
              giftRequests.map({ Set($0).isSubset(of: pendingPreview.carrying) }) ?? true else { return false }
        previewTimeout?.cancel()
        self.pendingPreview = nil
        preview = value
        self.giftRequests = giftRequests
        self.giftError = giftError
        previewCarrying = pendingPreview.carrying
        isLoadingPreview = false
        return true
    }

    @discardableResult
    func failPreview(requestID: UUID, sourceID: String) -> Bool {
        guard let pendingPreview, pendingPreview.requestID == requestID,
              pendingPreview.context.participantID == sourceID else { return false }
        previewTimeout?.cancel()
        previewTimeout = nil
        self.pendingPreview = nil
        isLoadingPreview = false
        return true
    }

    func expectAction(_ request: RemoteResidentInstructionRequest, generation: Int) {
        latestReply = nil
        pendingActions[request.requestID] = PendingAction(context: Context(
            residentID: request.residentID, participantID: request.destinationID,
            generation: generation
        ))
    }

    @discardableResult
    func receiveReply(_ reply: RemoteResidentInstructionReply, generation: Int) -> Bool {
        guard let pending = pendingActions[reply.requestID],
              pending.context.generation == generation,
              pending.context.residentID == reply.residentID,
              pending.context.participantID == reply.destinationID else { return false }
        pendingActions.removeValue(forKey: reply.requestID)
        latestReply = reply
        return true
    }

    func clear() {
        clearPreview()
        pendingActions.removeAll()
        latestReply = nil
    }

    func clearPreview() {
        previewTimeout?.cancel()
        previewTimeout = nil
        pendingPreview = nil
        preview = nil
        giftRequests = nil
        giftError = nil
        previewCarrying = nil
        previewContext = nil
        isLoadingPreview = false
    }
}
