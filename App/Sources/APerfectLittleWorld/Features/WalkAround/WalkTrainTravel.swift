import Foundation
import GameCore

struct WalkTrainTravel {
    enum HoldError: Error {
        case stillHeld
        case invalidClock
    }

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
    private var journey: TrainJourney
    private var departureDay: Int
    private var departureMinute: Double
    private(set) var recovery: Recovery?
    private var lastDay: Int
    private var lastMinute: Double
    private var holdStart: (day: Int, minute: Double)?
    private var holdClockInvalid = false
    private var untrackedRelocation = false

    var hasActiveHold: Bool { holdStart != nil || holdClockInvalid }

    init(plan: TrainRoutePlan, connection: LANRailConnection, generation: Int,
         snapshot: WorldSnapshot) throws {
        self.plan = plan
        self.connection = connection
        self.generation = generation
        let minute = snapshot.dayProgress * Double(Balance.minutesPerDay)
        journey = try TrainJourney(plan: plan, day: snapshot.day, minute: minute)
        departureDay = snapshot.day
        departureMinute = minute
        lastDay = snapshot.day
        lastMinute = minute
    }

    /// The displayed position corresponds to the last successful advance,
    /// not the later tick that first observes the hold.
    mutating func observeHold(snapshot: WorldSnapshot) throws {
        if holdStart == nil { holdStart = (lastDay, lastMinute) }
        let minute = snapshot.dayProgress * Double(Balance.minutesPerDay)
        guard !holdClockInvalid, !untrackedRelocation, snapshot.day > 0, minute.isFinite,
              (0..<Double(Balance.minutesPerDay)).contains(minute),
              snapshot.day > lastDay || (snapshot.day == lastDay && minute >= lastMinute) else {
            holdClockInvalid = true
            throw HoldError.invalidClock
        }
        lastDay = snapshot.day
        lastMinute = minute
    }

    /// Call only after a separately authorized release. The hold itself and
    /// this clock correction never authorize movement.
    mutating func resumeAfterHold(snapshot: WorldSnapshot) throws {
        guard let start = holdStart, !holdClockInvalid else { throw HoldError.invalidClock }
        let minute = snapshot.dayProgress * Double(Balance.minutesPerDay)
        guard snapshot.day > 0, minute.isFinite,
              (0..<Double(Balance.minutesPerDay)).contains(minute),
              snapshot.day > lastDay || (snapshot.day == lastDay && minute >= lastMinute) else {
            holdClockInvalid = true
            throw HoldError.invalidClock
        }
        let (days, overflow) = snapshot.day.subtractingReportingOverflow(start.day)
        let minutes = minute - start.minute
        guard !overflow, days >= 0, minutes.isFinite,
              days > 0 || minutes >= 0 else {
            holdClockInvalid = true
            throw HoldError.invalidClock
        }
        do {
            let departure = try Self.shiftClock(day: departureDay, minute: departureMinute,
                                                days: days, minutes: minutes)
            let nextJourney = try TrainJourney(plan: plan, day: departure.day, minute: departure.minute)
            var nextRecovery = recovery
            if let recovery {
                let shifted = try Self.shiftClock(day: recovery.day, minute: recovery.minute,
                                                  days: days, minutes: minutes)
                nextRecovery = Recovery(fromX: recovery.fromX, station: recovery.station,
                                        day: shifted.day, minute: shifted.minute, duration: recovery.duration)
            }
            departureDay = departure.day
            departureMinute = departure.minute
            journey = nextJourney
            recovery = nextRecovery
            lastDay = snapshot.day
            lastMinute = minute
            holdStart = nil
        } catch {
            holdClockInvalid = true
            throw error
        }
    }

    private static func shiftClock(day: Int, minute: Double, days: Int, minutes: Double) throws
        -> (day: Int, minute: Double) {
        let period = Double(Balance.minutesPerDay)
        var (nextDay, overflow) = day.addingReportingOverflow(days)
        var nextMinute = minute + minutes
        guard !overflow, nextMinute.isFinite else { throw HoldError.invalidClock }
        if nextMinute < 0 {
            (nextDay, overflow) = nextDay.subtractingReportingOverflow(1)
            nextMinute += period
        } else if nextMinute >= period {
            (nextDay, overflow) = nextDay.addingReportingOverflow(1)
            nextMinute -= period
        }
        guard !overflow, nextDay > 0, nextMinute.isFinite,
              (0..<period).contains(nextMinute) else { throw HoldError.invalidClock }
        return (nextDay, nextMinute)
    }

    mutating func advance(snapshot: WorldSnapshot, connectedIDs: Set<String>, sessionConnected: Bool) throws
        -> (x: Double, arrived: String?) {
        guard !hasActiveHold else { throw HoldError.stillHeld }
        if !sessionConnected {
            guard let local = connection.placements()?.first(where: {
                $0.participantID == connection.localParticipantID
            }) else { throw TrainRouteError.invalidStations }
            untrackedRelocation = true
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
