import Foundation
import Testing
@testable import GameCore

@Suite struct RoadWideningJourneyTests {
    private let a = GridPoint(x: 20, y: 20)
    private let b = GridPoint(x: 21, y: 20)
    private let c = GridPoint(x: 22, y: 20)
    private let destination = GridPoint(x: 23, y: 21)

    private func remaining(_ journey: World.Journey, in world: World) -> Double {
        let durations = (journey.next..<journey.points.count).map {
            world.journeyStepMinutes(journey, at: $0 - 1)
        }
        return (journey.remainingOnEdge > 0 ? journey.remainingOnEdge : durations[0])
            + durations.dropFirst().reduce(0, +)
    }

    private func location(_ journey: World.Journey, in world: World) -> (Double, Double) {
        let from = journey.points[journey.next - 1]
        let to = journey.points[journey.next]
        let duration = world.journeyStepMinutes(journey, at: journey.next - 1)
        let progress = journey.remainingOnEdge > 0 ? 1 - journey.remainingOnEdge / duration : 0
        return (Double(from.x) + Double(to.x - from.x) * progress,
                Double(from.y) + Double(to.y - from.y) * progress)
    }

    @Test func redirectsWithoutChangingPositionOrRemainingTime() throws {
        let world = World(seed: 42)
        let old = World.Journey(purpose: .target, points: [a, b, c],
                                remainingOnEdge: 1.5, targetID: 987,
                                stepMinutes: [4, 9], walkingMinutesPerHouseWidth: nil)
        let before = location(old, in: world)
        let result = try #require(RoadWideningJourney.redirect(
            old, in: world, to: destination, blocked: [c], roads: []))
        let after = location(result.journey, in: world)
        #expect(abs(before.0 - after.0) < 1e-10)
        #expect(abs(before.1 - after.1) < 1e-10)
        #expect(abs(remaining(old, in: world) - remaining(result.journey, in: world)) < 1e-10)
        #expect(result.journey.points.last == destination)
        #expect(!result.journey.points.contains(c))
        #expect(result.journey.targetID == 987)
        #expect(result.journey.walkingMinutesPerHouseWidth == nil)
        let restored = try JSONDecoder().decode(World.Journey.self,
                                                 from: JSONEncoder().encode(result.journey))
        #expect(abs(remaining(restored, in: world) - remaining(old, in: world)) < 1e-10)
        #expect(restored.points == result.journey.points)
    }

    @Test func reversesAnInProgressEdgeWhenItsNextCellIsBlocked() throws {
        let world = World(seed: 42)
        let old = World.Journey(purpose: .home, points: [a, b, c],
                                remainingOnEdge: 3, stepMinutes: [4, 5])
        let before = location(old, in: world)
        let result = try #require(RoadWideningJourney.redirect(
            old, in: world, to: destination, blocked: [b], roads: []))
        let after = location(result.journey, in: world)
        #expect(result.journey.points.prefix(2).elementsEqual([b, a]))
        #expect(abs(before.0 - after.0) < 1e-10)
        #expect(abs(before.1 - after.1) < 1e-10)
        #expect(abs(remaining(old, in: world) - remaining(result.journey, in: world)) < 1e-10)
    }

    @Test func rejectsUnrepresentableOrInvalidRoutes() {
        let world = World(seed: 42)
        let moving = World.Journey(purpose: .home, points: [a, b],
                                   remainingOnEdge: 2, stepMinutes: [4])
        #expect(RoadWideningJourney.redirect(moving, in: world, to: destination,
                                             blocked: [a, b], roads: []) == nil)
        var invalid = moving
        invalid.remainingOnEdge = 5
        #expect(RoadWideningJourney.redirect(invalid, in: world, to: destination,
                                             blocked: [], roads: []) == nil)
        let stationary = World.Journey(purpose: .home, points: [a, b], stepMinutes: [4])
        #expect(RoadWideningJourney.redirect(stationary, in: world, to: a,
                                             blocked: [], roads: []) == nil)
    }
}
