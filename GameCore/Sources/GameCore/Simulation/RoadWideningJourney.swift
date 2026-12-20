import Foundation

/// Preparing a D-686 reroute is deliberately separate from committing a layout.
/// The caller must commit neither unless all affected saved state can be migrated.
enum RoadWideningJourney {
    struct Result {
        let position: GridPoint
        let journey: World.Journey
    }

    static func redirect(_ old: World.Journey, in oldWorld: World,
                         to destination: GridPoint, blocked: Set<GridPoint>,
                         roads: Set<GridPoint>, roadOnly: Bool = false) -> Result? {
        guard old.next >= 1, old.next < old.points.count,
              old.remainingOnEdge.isFinite, old.remainingOnEdge >= 0 else { return nil }
        let index = old.next - 1
        let currentDuration = oldWorld.journeyStepMinutes(old, at: index)
        guard currentDuration.isFinite, currentDuration > 0,
              old.remainingOnEdge <= currentDuration else { return nil }
        let durations = (old.next..<old.points.count).map {
            oldWorld.journeyStepMinutes(old, at: $0 - 1)
        }
        guard durations.allSatisfy({ $0.isFinite && $0 > 0 }) else { return nil }
        let remaining = (old.remainingOnEdge > 0 ? old.remainingOnEdge : currentDuration)
            + durations.dropFirst().reduce(0, +)
        guard remaining.isFinite, remaining > 0 else { return nil }

        let from = old.points[index]
        let to = old.points[old.next]
        let fraction = old.remainingOnEdge > 0 ? 1 - old.remainingOnEdge / currentDuration : 0
        let canUse: (GridPoint) -> Bool = { !blocked.contains($0) || $0 == destination }
        var prefix: [GridPoint] = []
        var firstFraction = 0.0
        let anchor: GridPoint
        if fraction == 0 {
            guard canUse(from) else { return nil }
            anchor = from
        } else if canUse(to) {
            prefix = [from]
            firstFraction = fraction
            anchor = to
        } else {
            guard canUse(from) else { return nil }
            prefix = [to]
            firstFraction = 1 - fraction
            anchor = from
        }
        let route: [GridPoint]
        if roadOnly {
            guard let found = GridRoute.roadCells(from: anchor, to: destination,
                                                  roads: roads, blocked: blocked) else { return nil }
            route = found
        } else {
            guard let found = GridRoute.find(from: anchor, to: destination,
                                             blocked: blocked, roads: roads) else { return nil }
            route = found.points
        }
        let points = prefix + route
        guard points.count > 1 else { return nil }
        let weights = zip(points, points.dropFirst()).map { a, b -> Double in
            let diagonal = a.x != b.x && a.y != b.y
            return (diagonal ? sqrt(2.0) : 1) *
                (roads.contains(a) && roads.contains(b) ? Balance.roadTravelMultiplier : 1)
        }
        let weightedRemaining = weights.reduce(0, +) - weights[0] * firstFraction
        guard weightedRemaining.isFinite, weightedRemaining > 0 else { return nil }
        let scale = remaining / weightedRemaining
        let steps = weights.map { $0 * scale }
        guard steps.allSatisfy({ $0.isFinite && $0 > 0 }) else { return nil }
        var journey = World.Journey(purpose: old.purpose, points: points,
                                    targetID: old.targetID, stepMinutes: steps,
                                    walkingMinutesPerHouseWidth: old.walkingMinutesPerHouseWidth)
        if firstFraction > 0 {
            journey.remainingOnEdge = steps[0] * (1 - firstFraction)
        }
        return Result(position: points[0], journey: journey)
    }
}
