import Foundation
import GameCore

/// A stopped-train report is not evidence that the crossing is clear.
struct RailTrainStoppedReport: Codable, Equatable {
    enum Kind: String, Codable {
        case idle
        case noTrain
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

    static var noTrain: Self {
        Self(kind: .noTrain, route: [], x: nil, z: nil, recoveryStationID: nil)
    }

    func isValid(members: Set<String>) -> Bool {
        switch kind {
        case .idle, .noTrain:
            return route.isEmpty && x == nil && z == nil && recoveryStationID == nil
        case .held:
            guard route.count >= 2, route.count <= members.count,
                  Set(route).count == route.count, Set(route).isSubset(of: members),
                  let x, let z, x.isFinite, z.isFinite,
                  abs(x) <= 3_000_000, abs(z) <= 3_000_000 else { return false }
            return recoveryStationID.map { members.contains($0) } ?? true
        }
    }

    /// Rejects impossible reports in the reporting participant's coordinate
    /// frame. A plausible report is still not evidence of crossing clearance.
    func matches(topology: LANRailConnection, participantID: String) -> Bool {
        let members = Set(topology.villages.map(\.participantID))
        guard members.contains(participantID), isValid(members: members),
              topology.villages.contains(where: {
                  $0.participantID == participantID && $0.isConnected && !$0.isRecoveryOnly
              }) else { return false }
        guard kind == .held else { return true }
        let frame = LANRailConnection(localParticipantID: participantID, villages: topology.villages)
        guard let placements = frame.placements(),
              let first = route.first, let last = route.last, let x, let z else { return false }
        let stations = placements.map {
            TrainRouteStation(participantID: $0.participantID, position: $0.station,
                              isConnected: $0.isConnected)
        }
        guard case let .success(plan) = TrainRoute.plan(stations: stations, from: first, to: last),
              plan.stations.map(\.participantID) == route,
              let origin = plan.stations.first, let destination = plan.stations.last else { return false }
        let trackZ = Double(origin.position.y) +
            WalkTrainTravel.laneOffset(from: origin, to: destination)
        guard abs(z - trackZ) <= 1e-6 else { return false }
        var limits = [Double(origin.position.x), Double(destination.position.x)]
        if let recoveryStationID {
            guard let station = stations.first(where: { $0.participantID == recoveryStationID }) else {
                return false
            }
            limits.append(Double(station.position.x))
        }
        guard let minimum = limits.min(), let maximum = limits.max() else { return false }
        return x >= minimum - 1e-6 && x <= maximum + 1e-6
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
              Set(receivedAt.keys) == Set(members.keys),
              reports.values.allSatisfy({ $0.kind != .idle }) else { return false }
        return receivedAt.values.allSatisfy { now >= $0 && now - $0 <= maximumAge }
    }

    /// Later presentation updates can disprove a report, never establish one.
    func contradictsReport(participantID: String, presentation: LANTravellerPresentation?) -> Bool {
        guard let report = reports[participantID] else { return false }
        if let presentation, !presentation.isValid { return true }
        let isTrain = presentation.map {
            $0.phase == .travellingToPeer || $0.phase == .returningHome
        } ?? false
        switch report.kind {
        case .idle, .noTrain:
            return isTrain
        case .held:
            guard isTrain, let presentation, let x = presentation.x, let z = presentation.z,
                  let stoppedX = report.x, let stoppedZ = report.z else { return true }
            let expectedPhase: LANTravellerPresentation.Phase =
                report.route.last == participantID ? .returningHome : .travellingToPeer
            return presentation.phase != expectedPhase ||
                abs(x - stoppedX) > 1e-6 || abs(z - stoppedZ) > 1e-6
        }
    }

    /// Train-only diagnostic in the geometry's local coordinate frame.
    /// The caller must fence membership and keep the train hold in effect.
    func trainIntersection(topology: LANRailConnection, geometry: RailCrossingGeometry,
                           now: TimeInterval, maximumAge: TimeInterval,
                           trainHalfLength: Double, trainHalfWidth: Double,
                           routeHalfWidth: Double) -> RailCrossingGeometry.TrainIntersection {
        guard [trainHalfLength, trainHalfWidth, routeHalfWidth].allSatisfy({
            $0.isFinite && $0 > 0 && $0 <= 1_000_000
        }), geometry.matches(connection: topology), allStopped(now: now, maximumAge: maximumAge),
              Set(topology.villages.map(\.participantID)) == Set(members.keys),
              let placements = topology.placements(), placements.count == members.count else { return .unknown }
        var result: RailCrossingGeometry.TrainIntersection = .noIntersection
        for village in topology.villages {
            guard village.isConnected, !village.isRecoveryOnly,
                  let layout = village.layout,
                  let placement = placements.first(where: { $0.participantID == village.participantID }),
                  let report = reports[village.participantID],
                  report.matches(topology: topology, participantID: village.participantID) else {
                return .unknown
            }
            // Only the explicit no-train report accounts for the complete
            // local train source. An older idle report remains uncertain.
            if report.kind == .noTrain { continue }
            guard report.kind == .held, let x = report.x, let z = report.z else {
                result = .unknown
                continue
            }
            let point = RailCrossingGeometry.Point(
                x: x + Double(placement.station.x) - Double(layout.station.x),
                y: z + Double(placement.station.y) - Double(layout.station.y)
            )
            switch geometry.trainIntersection(from: point, to: point,
                                               trainHalfLength: trainHalfLength,
                                               trainHalfWidth: trainHalfWidth,
                                               routeHalfWidth: routeHalfWidth) {
            case .mayIntersect:
                return .mayIntersect
            case .unknown:
                result = .unknown
            case .noIntersection:
                break
            }
        }
        return result
    }

    mutating func invalidate() {
        isInvalidated = true
        reports.removeAll()
        receivedAt.removeAll()
    }
}
