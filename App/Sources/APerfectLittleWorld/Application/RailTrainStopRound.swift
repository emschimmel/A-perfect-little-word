import Foundation

/// A stopped-train report is not evidence that the crossing is clear.
struct RailTrainStoppedReport: Codable, Equatable {
    enum Kind: String, Codable {
        case idle
        case held
    }

    let kind: Kind
    let route: [String]
    let x: Double?
    let z: Double?
    let recoveryStationID: String?

    static var idle: Self {
        Self(kind: .idle, route: [], x: nil, z: nil, recoveryStationID: nil)
    }

    func isValid(members: Set<String>) -> Bool {
        switch kind {
        case .idle:
            return route.isEmpty && x == nil && z == nil && recoveryStationID == nil
        case .held:
            guard route.count >= 2, route.count <= members.count,
                  Set(route).count == route.count, Set(route).isSubset(of: members),
                  let x, let z, x.isFinite, z.isFinite,
                  abs(x) <= 3_000_000, abs(z) <= 3_000_000 else { return false }
            return recoveryStationID.map { members.contains($0) } ?? true
        }
    }
}

/// Bound to the host session and the exact live connections at request time.
/// Completion is diagnostic only and never authorizes entry or movement.
struct RailTrainStopRound {
    let epoch: UUID
    let sessionID: UUID
    let members: [String: UUID]
    private(set) var reports: [String: RailTrainStoppedReport] = [:]
    private(set) var receivedAt: [String: TimeInterval] = [:]
    private(set) var isInvalidated = false

    init?(epoch: UUID, sessionID: UUID, members: [String: UUID]) {
        guard members.count >= 2,
              members.keys.allSatisfy({
                  !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && $0.count <= 128
              }), Set(members.values).count == members.count else { return nil }
        self.epoch = epoch
        self.sessionID = sessionID
        self.members = members
    }

    @discardableResult
    mutating func confirm(epoch: UUID, sessionID: UUID, participantID: String,
                          connectionID: UUID, report: RailTrainStoppedReport,
                          receivedAt now: TimeInterval) -> Bool {
        guard !isInvalidated, epoch == self.epoch, sessionID == self.sessionID,
              members[participantID] == connectionID,
              now.isFinite, now >= 0, now >= (receivedAt[participantID] ?? 0),
              report.isValid(members: Set(members.keys)) else { return false }
        if let prior = reports[participantID], prior != report { return false }
        reports[participantID] = report
        receivedAt[participantID] = now
        return true
    }

    func allStopped(now: TimeInterval, maximumAge: TimeInterval) -> Bool {
        guard !isInvalidated, now.isFinite, maximumAge.isFinite, maximumAge > 0,
              Set(reports.keys) == Set(members.keys),
              Set(receivedAt.keys) == Set(members.keys) else { return false }
        return receivedAt.values.allSatisfy { now >= $0 && now - $0 <= maximumAge }
    }

    mutating func invalidate() {
        isInvalidated = true
        reports.removeAll()
        receivedAt.removeAll()
    }
}
