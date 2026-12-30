import Foundation

/// Host-side topology registration and exclusive reservation queue.
/// A reservation is not movement authorization: the integrated protocol must
/// authenticate peers, validate complete topology and routes, and enforce
/// every movement boundary, including occupant clearance and recovery.
struct RailCrossingInterlock {
    enum Kind: Equatable {
        case pedestrian
        case train
    }

    struct Claim: Equatable {
        let id: UUID
        let participantID: String
        let kind: Kind
        var crossings: Set<String>
    }

    enum ClaimResult: Equatable {
        case waiting
    }

    enum InterlockError: Error, Equatable {
        case invalidMembership
        case unknownParticipant
        case invalidClaim
        case duplicateClaim
        case participantBusy
        case unknownClaim
        case wrongOwner
        case unknownCrossing
        case staleEpoch
        case staleClearRound
    }

    private(set) var epoch = UUID()
    private(set) var clearRound = UUID()
    private(set) var members: Set<String> = []
    private(set) var crossings: Set<String> = []
    private(set) var confirmedMembers: Set<String> = []
    private(set) var active: [Claim] = []
    private(set) var waiting: [Claim] = []
    private var usedClaimIDs: Set<UUID> = []

    var isSynchronized: Bool {
        !members.isEmpty && !crossings.isEmpty && confirmedMembers == members &&
            active.allSatisfy { members.contains($0.participantID) }
    }

    /// The caller must validate that this is the complete, canonical topology.
    /// Active claims from the previous topology remain held until released.
    @discardableResult
    mutating func setCrossings(_ next: Set<String>) throws -> [Claim] {
        guard next.allSatisfy(Self.validID) else { throw InterlockError.unknownCrossing }
        guard next != crossings else { return [] }
        crossings = next
        return invalidateSynchronization()
    }

    /// Active claims remain reserved, including those of a disconnected peer.
    /// The caller must notify participants of the new epoch and cancellations.
    @discardableResult
    mutating func setMembers(_ next: Set<String>) throws -> [Claim] {
        guard next.allSatisfy(Self.validID) else { throw InterlockError.invalidMembership }
        guard next != members else { return [] }
        members = next
        return invalidateSynchronization()
    }

    /// Also call on a reconnect or other uncertainty even if the set of IDs
    /// is unchanged. Earlier queued requests cannot survive an epoch change.
    @discardableResult
    mutating func invalidateSynchronization() -> [Claim] {
        epoch = UUID()
        clearRound = UUID()
        confirmedMembers.removeAll()
        let cancelled = waiting
        waiting.removeAll()
        return cancelled
    }

    /// Records a peer's clear report for this epoch; this does not authorize
    /// entry or change queued claims.
    mutating func confirmClear(participantID: String, epoch: UUID, clearRound: UUID) throws {
        guard epoch == self.epoch else { throw InterlockError.staleEpoch }
        guard clearRound == self.clearRound else { throw InterlockError.staleClearRound }
        guard members.contains(participantID) else { throw InterlockError.unknownParticipant }
        guard !active.contains(where: { $0.participantID == participantID }) else {
            throw InterlockError.participantBusy
        }
        confirmedMembers.insert(participantID)
    }

    mutating func request(_ claim: Claim, epoch: UUID) throws -> ClaimResult {
        guard epoch == self.epoch else { throw InterlockError.staleEpoch }
        guard members.contains(claim.participantID) else { throw InterlockError.unknownParticipant }
        guard !claim.crossings.isEmpty, claim.crossings.allSatisfy(Self.validID),
              claim.kind != .pedestrian || claim.crossings.count == 1 else {
            throw InterlockError.invalidClaim
        }
        guard claim.crossings.isSubset(of: crossings) else { throw InterlockError.unknownCrossing }
        guard !usedClaimIDs.contains(claim.id) else {
            throw InterlockError.duplicateClaim
        }
        guard !active.contains(where: { $0.participantID == claim.participantID }),
              !waiting.contains(where: { $0.participantID == claim.participantID }) else {
            throw InterlockError.participantBusy
        }
        usedClaimIDs.insert(claim.id)
        waiting.append(claim)
        clearRound = UUID()
        confirmedMembers.removeAll()
        return .waiting
    }

    /// Reserve the oldest request only after every member has confirmed clear.
    /// Callers must independently establish and maintain that evidence.
    mutating func reserveNext(epoch: UUID) throws -> Claim? {
        guard epoch == self.epoch else { throw InterlockError.staleEpoch }
        guard isSynchronized, active.isEmpty, !waiting.isEmpty else { return nil }
        let claim = waiting.removeFirst()
        active.append(claim)
        clearRound = UUID()
        confirmedMembers.removeAll()
        return claim
    }

    /// Release only when the entire occupant has left and cannot re-enter,
    /// including during train recovery or reversal.
    mutating func release(id: UUID, participantID: String, crossing: String, epoch: UUID) throws {
        guard epoch == self.epoch else { throw InterlockError.staleEpoch }
        guard members.contains(participantID) else { throw InterlockError.unknownParticipant }
        guard let index = active.firstIndex(where: { $0.id == id }) else {
            throw InterlockError.unknownClaim
        }
        guard active[index].participantID == participantID else { throw InterlockError.wrongOwner }
        guard active[index].crossings.contains(crossing) else { throw InterlockError.unknownCrossing }
        active[index].crossings.remove(crossing)
        if active[index].crossings.isEmpty {
            active.remove(at: index)
            clearRound = UUID()
            confirmedMembers.removeAll()
        }
    }

    mutating func cancelWaiting(id: UUID, participantID: String, epoch: UUID) throws {
        guard epoch == self.epoch else { throw InterlockError.staleEpoch }
        guard members.contains(participantID) else { throw InterlockError.unknownParticipant }
        guard let index = waiting.firstIndex(where: { $0.id == id }) else {
            throw InterlockError.unknownClaim
        }
        guard waiting[index].participantID == participantID else { throw InterlockError.wrongOwner }
        waiting.remove(at: index)
        clearRound = UUID()
        confirmedMembers.removeAll()
    }

    private static func validID(_ value: String) -> Bool {
        !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && value.count <= 128
    }
}
