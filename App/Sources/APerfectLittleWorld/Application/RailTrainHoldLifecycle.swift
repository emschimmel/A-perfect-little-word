import Foundation

/// Recovery bookkeeping only. Membership and connection identities must come
/// from an authenticated transport, not from these values. Even complete
/// confirmations do not release the train hold or authorize a crossing.
struct RailTrainHoldLifecycle {
    struct Member: Equatable {
        let participantID: String
        let connectionID: UUID
        let isConnected: Bool
        let supportsRecovery: Bool
    }

    struct Recovery {
        let epoch: UUID
        let sessionID: UUID
        let hostID: String
        let members: [String: UUID]
        var confirmed: Set<String> = []
    }

    private(set) var isHeld = false
    private(set) var recovery: Recovery?
    private var usedEpochs: Set<UUID> = []

    mutating func hold() {
        isHeld = true
        recovery = nil
    }

    /// Begin only after all movements have actually been held and the caller
    /// has obtained the complete, current roster from the host transport.
    @discardableResult
    mutating func beginRecovery(epoch: UUID, sessionID: UUID, hostID: String, members: [Member]) -> Bool {
        recovery = nil
        guard isHeld, !usedEpochs.contains(epoch), !members.isEmpty,
              !hostID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              members.allSatisfy({
                  !$0.participantID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                      $0.isConnected && $0.supportsRecovery
              }),
              Set(members.map(\.participantID)).count == members.count,
              Set(members.map(\.connectionID)).count == members.count,
              members.contains(where: { $0.participantID == hostID }) else { return false }
        usedEpochs.insert(epoch)
        recovery = Recovery(epoch: epoch, sessionID: sessionID, hostID: hostID,
                            members: Dictionary(uniqueKeysWithValues: members.map {
                                ($0.participantID, $0.connectionID)
                            }))
        return true
    }

    /// The caller must authenticate this connection and its current status.
    @discardableResult
    mutating func confirmRecovery(epoch: UUID, sessionID: UUID,
                                  participantID: String, connectionID: UUID) -> Bool {
        guard isHeld, var current = recovery, current.epoch == epoch,
              current.sessionID == sessionID,
              current.members[participantID] == connectionID else { return false }
        current.confirmed.insert(participantID)
        recovery = current
        return true
    }

    func hasCompleteRecoveryEvidence(epoch: UUID, sessionID: UUID,
                                     hostID: String, members: [Member]) -> Bool {
        guard isHeld, let recovery, recovery.epoch == epoch,
              recovery.sessionID == sessionID, recovery.hostID == hostID,
              members.count == recovery.members.count,
              Set(members.map(\.participantID)).count == members.count,
              members.allSatisfy({
                  $0.isConnected && $0.supportsRecovery &&
                      recovery.members[$0.participantID] == $0.connectionID
              }) else { return false }
        return recovery.confirmed == Set(recovery.members.keys)
    }

    mutating func invalidateRecovery() {
        recovery = nil
    }
}
