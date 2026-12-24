import Foundation
import SceneKit
import Testing
import GameCore
@testable import APerfectLittleWorld

struct VisualMovementTests {
    @Test
    func visitorUsesCurrentPaceInEitherDirection() throws {
        let seconds = Balance.realSecondsPerDay / Double(Balance.minutesPerDay)
        let forward = try #require(WalkMovement.positions(
            fromX: 0, fromZ: 0, yaw: 0, direction: .forward, elapsedSeconds: seconds).last)
        let backward = try #require(WalkMovement.positions(
            fromX: 0, fromZ: 0, yaw: 0, direction: .backward, elapsedSeconds: seconds).last)
        #expect(abs(forward.z + 1) < 0.00001)
        #expect(abs(backward.z - 1) < 0.00001)
        #expect(WalkMovement.positions(fromX: 0, fromZ: 0, yaw: 0,
                                       direction: .left, elapsedSeconds: seconds).isEmpty)
    }

    @Test
    func visualPhaseAdvancesAndDoesNotJumpAtMidnight() {
        var snapshot = MockWorldSnapshot.make()
        snapshot.day = 1
        snapshot.dayProgress = 1
        let end = VisualMovement.phase(minute: VisualMovement.minute(snapshot), rate: 0.3)
        snapshot.day = 2
        snapshot.dayProgress = 0
        let start = VisualMovement.phase(minute: VisualMovement.minute(snapshot), rate: 0.3)
        #expect(end == start)
        let next = VisualMovement.phase(minute: VisualMovement.minute(snapshot) + 5, rate: 0.3)
        #expect(abs(next - start - 3) < 0.000001)
        snapshot.isPaused = true
        snapshot.speed = 60
        #expect(VisualMovement.phase(minute: VisualMovement.minute(snapshot), rate: 0.3) == start)
    }

    @Test
    func snapshotTimingsIncludingOldJourneysAreNotRescaled() throws {
        let route = [WorkerRouteInterpolator.Position(x: 0, y: 0),
                     WorkerRouteInterpolator.Position(x: 1, y: 0)]
        for duration in [1.0, 5.0] {
            let sample = try #require(WorkerRouteInterpolator.sample(
                positions: route, progress: 0.25, stepMinutes: [duration],
                elapsedRealSeconds: Balance.realSecondsPerDay / Double(Balance.minutesPerDay) * 0.5,
                speed: 1, isPaused: false, isDelayed: false))
            #expect(abs(sample.position.x - (0.25 + 0.5 / duration)) < 0.000001)
        }
    }

    @Test
    func decorativeSwimmingSurvivesSceneRebuildAndUsesGameSpeed() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.isPaused = false
        snapshot.speed = 1
        snapshot.season.isPondFrozen = false
        func scene() -> SCNScene {
            SceneBuilder(snapshot: snapshot, style: .lowPoly).build()
        }
        let first = scene()
        let duck = try #require(first.rootNode.childNode(withName: "parkDuckOrbit", recursively: true))
        let angle = duck.eulerAngles.y
        let fish = try #require(first.rootNode.childNode(withName: "fishOrbit", recursively: true))
        let fishAngle = fish.eulerAngles.y

        snapshot.dayProgress += 1.0 / 1440
        snapshot.speed = 5
        let next = scene()
        let nextDuck = try #require(next.rootNode.childNode(withName: "parkDuckOrbit", recursively: true))
        #expect(nextDuck.eulerAngles.y != angle)
        #expect(nextDuck.action(forKey: "parkDuckSwim") != nil)
        let nextFish = try #require(next.rootNode.childNode(withName: "fishOrbit", recursively: true))
        #expect(nextFish.eulerAngles.y != fishAngle)
        snapshot.isPaused = true
        let paused = scene()
        let pausedDuck = try #require(paused.rootNode.childNode(withName: "parkDuckOrbit", recursively: true))
        #expect(paused.isPaused)
        #expect(pausedDuck.eulerAngles.y == nextDuck.eulerAngles.y)
    }
}
