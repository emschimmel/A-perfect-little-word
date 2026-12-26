import Foundation

public struct TrainRouteStation: Equatable, Sendable {
    public let participantID: String
    public let position: GridPoint
    public let isConnected: Bool

    public init(participantID: String, position: GridPoint, isConnected: Bool) {
        self.participantID = participantID
        self.position = position
        self.isConnected = isConnected
    }
}

public struct TrainRoutePlan: Equatable, Sendable {
    public let stations: [TrainRouteStation]
    public let distance: Double
    public let travelMinutes: Double
}

public enum TrainRouteError: Error, Equatable, Sendable {
    case invalidStations
    case sameStation
    case stationUnavailable
}

public enum TrainJourneyError: Error, Equatable, Sendable {
    case invalidClock
    case clockMovedBackwards
}

public struct TrainJourney: Sendable {
    public let plan: TrainRoutePlan
    private let departureDay: Int
    private let departureMinute: Double

    public init(plan: TrainRoutePlan, day: Int, minute: Double) throws {
        guard day > 0, minute.isFinite,
              (0..<Double(Balance.minutesPerDay)).contains(minute) else {
            throw TrainJourneyError.invalidClock
        }
        self.plan = plan
        departureDay = day
        departureMinute = minute
    }

    public func progress(day: Int, minute: Double) throws -> Double {
        guard day > 0, minute.isFinite,
              (0..<Double(Balance.minutesPerDay)).contains(minute) else {
            throw TrainJourneyError.invalidClock
        }
        let (days, overflow) = day.subtractingReportingOverflow(departureDay)
        guard !overflow, days >= 0 else { throw TrainJourneyError.clockMovedBackwards }
        let elapsed = Double(days) * Double(Balance.minutesPerDay) + minute - departureMinute
        guard elapsed >= 0 else { throw TrainJourneyError.clockMovedBackwards }
        return min(1, elapsed / plan.travelMinutes)
    }

    public func lastReachedStation(day: Int, minute: Double,
                                   connectedParticipantIDs: Set<String>) throws -> TrainRouteStation? {
        let progress = try progress(day: day, minute: minute)
        let travelled = plan.distance * progress
        guard let origin = plan.stations.first else { return nil }
        return plan.stations.reversed().first {
            connectedParticipantIDs.contains($0.participantID) &&
                abs(Double($0.position.x) - Double(origin.position.x)) <= travelled
        }
    }
}

public enum TrainRoute {
    /// D-828/D-830: trains use bus travel timing and pass intermediate stations.
    public static func plan(stations: [TrainRouteStation], from originID: String,
                            to destinationID: String) -> Result<TrainRoutePlan, TrainRouteError> {
        guard originID != destinationID else { return .failure(.sameStation) }
        guard stations.count >= 2,
              stations.allSatisfy({
                  !$0.participantID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
              }),
              Set(stations.map(\.participantID)).count == stations.count,
              Set(stations.map(\.position.x)).count == stations.count,
              Set(stations.map(\.position.y)).count == 1 else {
            return .failure(.invalidStations)
        }
        let ordered = stations.sorted { $0.position.x < $1.position.x }
        guard let origin = ordered.firstIndex(where: { $0.participantID == originID && $0.isConnected }),
              let destination = ordered.firstIndex(where: {
                  $0.participantID == destinationID && $0.isConnected
              }) else {
            return .failure(.stationUnavailable)
        }
        let segment = Array(ordered[min(origin, destination)...max(origin, destination)])
        let route = origin < destination ? segment : Array(segment.reversed())
        let distance = abs(Double(ordered[origin].position.x) - Double(ordered[destination].position.x))
        let duration = BusRoute.travelMinutes(distance: distance)
        guard distance.isFinite, distance > 0, duration.isFinite, duration > 0 else {
            return .failure(.invalidStations)
        }
        return .success(TrainRoutePlan(stations: route, distance: distance, travelMinutes: duration))
    }
}
