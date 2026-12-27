import Foundation
import GameCore

struct WalkTrainTravel {
    static func laneOffset(from origin: TrainRouteStation, to destination: TrainRouteStation) -> Double {
        destination.position.x > origin.position.x ? -0.38 : 0.38
    }

    struct Recovery {
        let fromX: Double
        let station: TrainRouteStation
        let day: Int
        let minute: Double
        let duration: Double
    }

    let plan: TrainRoutePlan
    let connection: LANRailConnection
    let generation: Int
    private let journey: TrainJourney
    private(set) var recovery: Recovery?
    private var lastDay: Int
    private var lastMinute: Double

    init(plan: TrainRoutePlan, connection: LANRailConnection, generation: Int,
         snapshot: WorldSnapshot) throws {
        self.plan = plan
        self.connection = connection
        self.generation = generation
        let minute = snapshot.dayProgress * Double(Balance.minutesPerDay)
        journey = try TrainJourney(plan: plan, day: snapshot.day, minute: minute)
        lastDay = snapshot.day
        lastMinute = minute
    }

    // A hosting player remains in the session even when all other players disconnect.
    mutating func advance(snapshot: WorldSnapshot, connectedIDs: Set<String>, sessionConnected: Bool) throws
        -> (x: Double, arrived: String?) {
        if !sessionConnected {
            guard let local = connection.placements()?.first(where: {
                $0.participantID == connection.localParticipantID
            }) else { throw TrainRouteError.invalidStations }
            return (Double(local.station.x), local.participantID)
        }
        let availableIDs = connectedIDs.union([connection.localParticipantID])
        let minute = snapshot.dayProgress * Double(Balance.minutesPerDay)
        let progress = try journey.progress(day: snapshot.day, minute: minute)
        guard snapshot.day > lastDay || (snapshot.day == lastDay && minute >= lastMinute) else {
            throw TrainJourneyError.clockMovedBackwards
        }
        lastDay = snapshot.day
        lastMinute = minute
        let origin = plan.stations[0]
        let destination = plan.stations[plan.stations.count - 1]
        let originX = Double(origin.position.x)
        let endX = Double(destination.position.x)
        var x = originX + (endX - originX) * progress
        if let recovery {
            let (days, overflow) = snapshot.day.subtractingReportingOverflow(recovery.day)
            guard !overflow, days >= 0 else { throw TrainJourneyError.clockMovedBackwards }
            let elapsed = Double(days) * Double(Balance.minutesPerDay) + minute - recovery.minute
            guard elapsed >= 0 else { throw TrainJourneyError.clockMovedBackwards }
            let fraction = recovery.duration == 0 ? 1 : min(1, elapsed / recovery.duration)
            x = recovery.fromX + (Double(recovery.station.position.x) - recovery.fromX) * fraction
            if availableIDs.contains(recovery.station.participantID) {
                return (x, fraction >= 1 ? recovery.station.participantID : nil)
            }
        } else if availableIDs.contains(destination.participantID) {
            return (x, progress >= 1 ? destination.participantID : nil)
        }

        guard let placements = connection.placements(),
              let local = placements.first(where: { $0.participantID == connection.localParticipantID }) else {
            throw TrainRouteError.invalidStations
        }
        let direction = endX > originX ? 1.0 : -1.0
        let distance = max(0, (x - originX) * direction)
        let reached = plan.stations.filter {
            availableIDs.contains($0.participantID) &&
                (Double($0.position.x) - originX) * direction >= 0 &&
                (Double($0.position.x) - originX) * direction <= distance
        }.last
        let station = reached ?? TrainRouteStation(participantID: local.participantID,
                                                    position: local.station, isConnected: true)
        let duration = abs(x - Double(station.position.x)) / plan.distance * plan.travelMinutes
        recovery = Recovery(fromX: x, station: station, day: snapshot.day,
                            minute: minute, duration: duration)
        return (x, duration == 0 ? station.participantID : nil)
    }
}
