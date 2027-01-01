import Foundation
import Testing
@testable import GameCore

struct FairRideFinishTests {
    @Test func remoteFoodAndRideUseDestinationDay() throws {
        var sourceWorld = World(seed: 2)
        sourceWorld.day = 1
        sourceWorld.minute = Balance.fairOpenMinute
        var hostWorld = World(seed: 3)
        hostWorld.day = 3 * Balance.daysPerSeason + 1
        hostWorld.minute = Balance.fairOpenMinute
        let source = GameEngine(world: sourceWorld)
        addFairEligibleResidents(&hostWorld)
        let host = GameEngine(world: hostWorld)
        let admission = RemoteFairActionRequest(requestID: UUID(), sourceID: "guest",
            destinationID: "host", day: hostWorld.day, action: .admission)
        _ = try source.queueRemoteFairAction(admission).get()
        let admitted = try host.recordRemoteFairVisitorAdmission(
            playerID: "guest", requestID: admission.requestID, day: admission.day).get()
        try source.receiveRemoteFairActionReply(.init(request: admission, outcome: .admitted(admitted)),
                                                sourceID: "host").get()
        let food = RemoteFairActionRequest(requestID: UUID(), sourceID: "guest",
            destinationID: "host", day: hostWorld.day, action: .food(.west))
        _ = try source.queueRemoteFairAction(food).get()
        try host.recordRemoteFairFoodPortion(playerID: "guest", requestID: food.requestID,
                                             day: food.day, side: .west).get()
        let replayedFood = try host.replayRemoteFairAction(food).get()
        let foodReply = try #require(replayedFood)
        try source.receiveRemoteFairActionReply(foodReply, sourceID: "host").get()
        #expect(source.pendingRemoteFairActions.isEmpty)

        let start = RemoteFairActionRequest(requestID: UUID(), sourceID: "guest",
            destinationID: "host", day: hostWorld.day, action: .ride(.carousel))
        _ = try source.queueRemoteFairAction(start).get()
        try host.recordRemoteFairRideStart(playerID: "guest", requestID: start.requestID,
                                           day: start.day, attraction: .carousel).get()
        try source.receiveRemoteFairActionReply(.init(request: start, outcome: .rideStarted),
                                                sourceID: "host").get()
        let finish = RemoteFairActionRequest(requestID: UUID(), sourceID: "guest",
            destinationID: "host", day: start.day, action: .rideFinish(start.requestID))
        _ = try source.queueRemoteFairAction(finish).get()
        let restored = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(source.world)))
        #expect(restored.pendingRemoteFairActions == [finish])
        host.world.day += 1
        #expect(try host.recordRemoteFairRideFinish(finish).get().outcome == .rideFinished)
    }

    @Test func finishReplaysAfterReloadWithoutReleasingNewRide() throws {
        var world = World(seed: 2)
        world.day = 3 * Balance.daysPerSeason + 1
        world.minute = Balance.fairOpenMinute
        addFairEligibleResidents(&world)
        addFairEligibleResidents(&world)
        let engine = GameEngine(world: world)
        let start = UUID(), finishID = UUID(), next = UUID()
        _ = try engine.recordRemoteFairVisitorAdmission(playerID: "a", requestID: UUID(), day: world.day).get()
        _ = try engine.recordRemoteFairVisitorAdmission(playerID: "b", requestID: UUID(), day: world.day).get()
        try engine.recordRemoteFairRideStart(playerID: "a", requestID: start, day: world.day, attraction: .carousel).get()
        let request = RemoteFairActionRequest(requestID: finishID, sourceID: "a", destinationID: "host",
                                              day: world.day, action: .rideFinish(start))
        #expect(try engine.recordRemoteFairRideFinish(request).get().outcome == .rideFinished)
        try engine.recordRemoteFairRideStart(playerID: "b", requestID: next, day: world.day, attraction: .carousel).get()
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        #expect(try restored.recordRemoteFairRideFinish(request).get().outcome == .rideFinished)
        #expect(restored.remoteFairRideStatus(playerID: "b", requestID: next) == .active)
        let conflict = RemoteFairActionRequest(requestID: finishID, sourceID: "a", destinationID: "host",
                                               day: world.day, action: .rideFinish(next))
        #expect(throws: RemoteFairActionError.requestConflict) {
            _ = try restored.recordRemoteFairRideFinish(conflict).get()
        }
        let food = RemoteFairActionRequest(requestID: finishID, sourceID: "a", destinationID: "host",
                                           day: world.day, action: .food(.west))
        #expect(throws: RemoteFairActionError.requestConflict) {
            _ = try restored.replayRemoteFairAction(food).get()
        }
        let forged = RemoteFairActionRequest(requestID: UUID(), sourceID: "a", destinationID: "host",
                                             day: world.day, action: .rideFinish(next))
        #expect(throws: RemoteFairActionError.invalidRequest) {
            _ = try restored.recordRemoteFairRideFinish(forged).get()
        }
        #expect(restored.remoteFairRideStatus(playerID: "b", requestID: next) == .active)
    }

    @Test func finishCanRecoverAfterDayChange() throws {
        var world = World(seed: 2)
        world.day = 3 * Balance.daysPerSeason + 1
        world.minute = Balance.fairOpenMinute
        addFairEligibleResidents(&world)
        addFairEligibleResidents(&world)
        let engine = GameEngine(world: world)
        let start = UUID()
        _ = try engine.recordRemoteFairVisitorAdmission(playerID: "a", requestID: UUID(), day: world.day).get()
        try engine.recordRemoteFairRideStart(playerID: "a", requestID: start, day: world.day, attraction: .carousel).get()
        let request = RemoteFairActionRequest(requestID: UUID(), sourceID: "a", destinationID: "host",
                                              day: world.day, action: .rideFinish(start))
        var nextDay = engine.world
        nextDay.day += 1
        nextDay.minute = Balance.fairOpenMinute
        let restored = GameEngine(world: nextDay)
        #expect(try restored.recordRemoteFairRideFinish(request).get().outcome == .rideFinished)
        #expect(restored.remoteFairRideStatus(playerID: "a", requestID: start) == .finished)
        let invalid = RemoteFairActionRequest(requestID: start, sourceID: "a", destinationID: "host",
                                              day: world.day, action: .rideFinish(start))
        #expect(!invalid.isValid)
    }

    @Test func queuedFinishSurvivesLostReply() throws {
        var world = World(seed: 2)
        world.day = 3 * Balance.daysPerSeason + 1
        world.minute = Balance.fairOpenMinute
        addFairEligibleResidents(&world)
        let host = GameEngine(world: world)
        let startID = UUID()
        _ = try host.recordRemoteFairVisitorAdmission(playerID: "a", requestID: UUID(), day: world.day).get()
        try host.recordRemoteFairRideStart(playerID: "a", requestID: startID, day: world.day, attraction: .carousel).get()
        let source = GameEngine(world: world)
        let request = RemoteFairActionRequest(requestID: UUID(), sourceID: "a", destinationID: "host",
                                              day: world.day, action: .rideFinish(startID))
        _ = try source.queueRemoteFairAction(request).get()
        let pendingCopy = try JSONEncoder().encode(source.world)
        let first = try host.recordRemoteFairRideFinish(request).get()
        let hostCopy = try JSONEncoder().encode(host.world)
        let restoredHost = GameEngine(world: try JSONDecoder().decode(World.self, from: hostCopy))
        let restoredSource = GameEngine(world: try JSONDecoder().decode(World.self, from: pendingCopy))
        #expect(restoredSource.pendingRemoteFairActions == [request])
        let replay = try restoredHost.replayRemoteFairAction(request).get()
        let reply = try #require(replay)
        #expect(reply == first)
        try restoredSource.receiveRemoteFairActionReply(reply, sourceID: "host").get()
        try restoredSource.receiveRemoteFairActionReply(reply, sourceID: "host").get()
        #expect(restoredSource.pendingRemoteFairActions.isEmpty)
    }

    @Test func acknowledgedStartRequiresRecoveryUntilFinishIsQueued() throws {
        var world = World(seed: 2)
        world.day = 61
        world.minute = Balance.fairOpenMinute
        addFairEligibleResidents(&world)
        let source = GameEngine(world: world)
        let start = RemoteFairActionRequest(requestID: UUID(), sourceID: "a", destinationID: "host",
                                            day: world.day, action: .ride(.carousel))
        _ = try source.queueRemoteFairAction(start).get()
        try source.receiveRemoteFairActionReply(.init(request: start, outcome: .rideStarted), sourceID: "host").get()
        let reloaded = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(source.world)))
        #expect(reloaded.remoteFairRidesNeedingFinish == [start])
        let finish = RemoteFairActionRequest(requestID: UUID(), sourceID: "a", destinationID: "host",
                                             day: world.day, action: .rideFinish(start.requestID))
        _ = try reloaded.queueRemoteFairAction(finish).get()
        #expect(reloaded.remoteFairRidesNeedingFinish.isEmpty)
        try reloaded.receiveRemoteFairActionReply(.init(request: finish, outcome: .rideFinished), sourceID: "host").get()
        #expect(reloaded.remoteFairRidesNeedingFinish.isEmpty)
    }

    @Test func rejectedFinishStillNeedsRecoveryAfterReload() throws {
        var world = World(seed: 2)
        world.day = 61
        world.minute = Balance.fairOpenMinute
        addFairEligibleResidents(&world)
        let source = GameEngine(world: world)
        let start = RemoteFairActionRequest(requestID: UUID(), sourceID: "a", destinationID: "host",
                                            day: world.day, action: .ride(.carousel))
        _ = try source.queueRemoteFairAction(start).get()
        try source.receiveRemoteFairActionReply(.init(request: start, outcome: .rideStarted), sourceID: "host").get()
        let failedFinish = RemoteFairActionRequest(requestID: UUID(), sourceID: "a", destinationID: "host",
                                                   day: world.day, action: .rideFinish(start.requestID))
        _ = try source.queueRemoteFairAction(failedFinish).get()
        try source.receiveRemoteFairActionReply(.init(request: failedFinish, outcome: .rejected(.invalidRequest)),
                                                sourceID: "host").get()
        let reloaded = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(source.world)))
        #expect(reloaded.remoteFairRidesNeedingFinish == [start])
        let retry = RemoteFairActionRequest(requestID: UUID(), sourceID: "a", destinationID: "host",
                                            day: world.day, action: .rideFinish(start.requestID))
        _ = try reloaded.queueRemoteFairAction(retry).get()
        #expect(reloaded.remoteFairRidesNeedingFinish.isEmpty)
        try reloaded.receiveRemoteFairActionReply(.init(request: retry, outcome: .rideFinished), sourceID: "host").get()
        #expect(reloaded.remoteFairRidesNeedingFinish.isEmpty)
    }

    @Test func residentRidesWaitForRemoteReservation() throws {
        var world = World(seed: 2)
        world.day = 3 * Balance.daysPerSeason + 1
        world.minute = Balance.fairOpenMinute
        addFairEligibleResidents(&world)
        for index in world.houses.indices {
            world.houses[index].budget = 1_000
            world.houses[index].food = 1_000
        }
        let locked = GameEngine(world: world)
        let request = UUID()
        _ = try locked.recordRemoteFairVisitorAdmission(playerID: "a", requestID: UUID(), day: world.day).get()
        try locked.recordRemoteFairRideStart(playerID: "a", requestID: request, day: world.day, attraction: .carousel).get()
        let unlocked = GameEngine(world: locked.world)
        try unlocked.finishRemoteFairRide(playerID: "a", requestID: request).get()
        #expect(locked.setFairResidentSoloEnabled(true))
        #expect(unlocked.setFairResidentSoloEnabled(true))
        locked.setFairResidentRidesEnabled(true)
        unlocked.setFairResidentRidesEnabled(true)
        let duration = Balance.fairCloseMinute - Balance.fairOpenMinute
        locked.advance(minutes: duration)
        unlocked.advance(minutes: duration)
        #expect(locked.world.failure == nil)
        #expect(unlocked.world.failure == nil)
        for engine in [locked, unlocked] {
            let site = try #require(engine.world.fairSiteReservation)
            let cells = try #require(site.cells)
            #expect(engine.world.people.allSatisfy {
                $0.isDead || $0.position.map { !cells.contains($0) } != false
            })
        }
        let lockedStarts = locked.world.fairState?.editionStatistics.flatMap(\.attractionVisits).reduce(0) { $0 + $1.value }
        let unlockedStarts = unlocked.world.fairState?.editionStatistics.flatMap(\.attractionVisits).reduce(0) { $0 + $1.value }
        #expect(lockedStarts == 1)
        #expect((unlockedStarts ?? 0) > 1)
    }
}
