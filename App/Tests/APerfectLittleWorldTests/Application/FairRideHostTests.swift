import Foundation
import GameCore
import Persistence
import Testing
@testable import APerfectLittleWorld

@Suite(.serialized) struct FairRideHostTests {
    @MainActor @Test func hostPersistsRideAndFinishBeforeReply() throws {
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".fair-host-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let initial = EngineController(seed: 2, saveRoot: root)
        let gameID = try #require(initial.activeGameID)
        let store = try GameStore(folder: root.appendingPathComponent(gameID))
        var saved = try store.load()
        var raw = try #require(JSONSerialization.jsonObject(with: saved.worldJSON) as? [String: Any])
        raw["day"] = 61
        // D-931: a fair edition needs at least the configured number of living residents.
        var people = try #require(raw["people"] as? [[String: Any]])
        var nextID = try #require(raw["nextID"] as? Int)
        while people.count < 20 {
            var resident = people[0]
            resident["id"] = nextID
            nextID += 1
            for key in ["homeID", "position", "journey", "job"] { resident.removeValue(forKey: key) }
            people.append(resident)
        }
        raw["people"] = people
        raw["nextID"] = nextID
        raw["minute"] = 16 * 60
        let prepared = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONSerialization.data(withJSONObject: raw)))
        _ = try prepared.recordRemoteFairVisitorAdmission(playerID: "guest", requestID: UUID(), day: 61).get()
        saved.day = 61
        saved.minuteOfDay = 16 * 60
        saved.worldJSON = try JSONEncoder().encode(prepared.world)
        try store.save(saved)
        let host = EngineController(saveRoot: root)
        #expect(host.snapshot.day == 61)
        let admission = RemoteFairActionRequest(requestID: UUID(), sourceID: "guest", destinationID: gameID,
                                                 day: 61, action: .admission)
        let admitted = try host.applyRemoteFairAction(admission, sourceID: "guest",
                                                      expectedGeneration: host.gameGeneration,
                                                      contextIsValid: { true }).get()
        #expect(admitted.outcome == .admitted(.alreadyPaid))
        let savedAdmission = GameEngine(world: try JSONDecoder().decode(World.self, from: store.load().worldJSON))
        #expect(try savedAdmission.replayRemoteFairAction(admission).get() == admitted)
        let food = RemoteFairActionRequest(requestID: UUID(), sourceID: "guest", destinationID: gameID,
                                            day: 61, action: .food(.west))
        let served = try host.applyRemoteFairAction(food, sourceID: "guest",
                                                    expectedGeneration: host.gameGeneration,
                                                    contextIsValid: { true }).get()
        #expect(served.outcome == .foodServed)
        let savedFood = GameEngine(world: try JSONDecoder().decode(World.self, from: store.load().worldJSON))
        #expect(try savedFood.replayRemoteFairAction(food).get() == served)
        let foodSales = savedFood.snapshot.fair?.statistics?.foodStalls.map(\.totalSales)
        #expect(foodSales?.reduce(0, +) == 1)
        #expect(try host.applyRemoteFairAction(food, sourceID: "guest",
                                              expectedGeneration: host.gameGeneration,
                                              contextIsValid: { false }).get() == served)
        let replayedFood = GameEngine(world: try JSONDecoder().decode(World.self, from: store.load().worldJSON))
        #expect(replayedFood.snapshot.fair?.statistics?.foodStalls.map(\.totalSales) == foodSales)
        let denied = RemoteFairActionRequest(requestID: UUID(), sourceID: "guest", destinationID: gameID,
                                             day: 61, action: .ride(.carousel))
        let rejection = try host.applyRemoteFairAction(denied, sourceID: "guest",
                                                       expectedGeneration: host.gameGeneration,
                                                       contextIsValid: { false }).get()
        #expect(rejection.outcome == .rejected(.unavailable))
        let repeated = try host.applyRemoteFairAction(denied, sourceID: "guest",
                                                      expectedGeneration: host.gameGeneration,
                                                      contextIsValid: { true }).get()
        #expect(repeated == rejection)
        let start = RemoteFairActionRequest(requestID: UUID(), sourceID: "guest", destinationID: gameID,
                                            day: 61, action: .ride(.carousel))
        let started = try host.applyRemoteFairAction(start, sourceID: "guest",
                                                      expectedGeneration: host.gameGeneration,
                                                      contextIsValid: { true }).get()
        #expect(started.outcome == .rideStarted)
        let savedStart = GameEngine(world: try JSONDecoder().decode(World.self, from: store.load().worldJSON))
        #expect(savedStart.remoteFairRideStatus(playerID: "guest", requestID: start.requestID) == .active)
        let busy = RemoteFairActionRequest(requestID: UUID(), sourceID: "guest", destinationID: gameID,
                                           day: 61, action: .ride(.rollerCoaster))
        let busyReply = try host.applyRemoteFairAction(busy, sourceID: "guest",
                                                       expectedGeneration: host.gameGeneration,
                                                       contextIsValid: { true }).get()
        #expect(busyReply.outcome == .rejected(.busy))
        let finish = RemoteFairActionRequest(requestID: UUID(), sourceID: "guest", destinationID: gameID,
                                             day: 61, action: .rideFinish(start.requestID))
        let ended = try host.applyRemoteFairAction(finish, sourceID: "guest",
                                                   expectedGeneration: host.gameGeneration,
                                                   contextIsValid: { false }).get()
        #expect(ended.outcome == .rideFinished)
        let savedFinish = GameEngine(world: try JSONDecoder().decode(World.self, from: store.load().worldJSON))
        #expect(savedFinish.remoteFairRideStatus(playerID: "guest", requestID: start.requestID) == .finished)
        #expect(try savedFinish.replayRemoteFairAction(finish).get()?.outcome == .rideFinished)

        let failedFood = RemoteFairActionRequest(requestID: UUID(), sourceID: "guest", destinationID: gameID,
                                                  day: 61, action: .food(.west))
        let database = try SQLiteDatabase(path: root.appendingPathComponent(gameID)
            .appendingPathComponent("game.sqlite").path)
        try database.execute("""
            CREATE TRIGGER reject_fair_food BEFORE INSERT ON game
            WHEN instr(CAST(NEW.world_json AS TEXT), '\(failedFood.requestID.uuidString)') > 0
            BEGIN SELECT RAISE(FAIL, 'test save failure'); END
            """)
        let failed = host.applyRemoteFairAction(failedFood, sourceID: "guest",
                                                expectedGeneration: host.gameGeneration,
                                                contextIsValid: { true })
        guard case .failure(.saveFailed) = failed else {
            Issue.record("The staged food save should fail.")
            return
        }
        try database.execute("DROP TRIGGER reject_fair_food")
        #expect(host.saveGame())
        let recovered = GameEngine(world: try JSONDecoder().decode(World.self, from: store.load().worldJSON))
        #expect(try recovered.replayRemoteFairAction(failedFood).get() == nil)
        #expect(try host.applyRemoteFairAction(failedFood, sourceID: "guest",
                                              expectedGeneration: host.gameGeneration,
                                              contextIsValid: { true }).get().outcome == .foodServed)

        let failedAdmission = RemoteFairActionRequest(requestID: UUID(), sourceID: "guest2", destinationID: gameID,
                                                       day: 61, action: .admission)
        try database.execute("""
            CREATE TRIGGER reject_fair_admission BEFORE INSERT ON game
            WHEN instr(CAST(NEW.world_json AS TEXT), '\(failedAdmission.requestID.uuidString)') > 0
            BEGIN SELECT RAISE(FAIL, 'test save failure'); END
            """)
        let admissionFailure = host.applyRemoteFairAction(failedAdmission, sourceID: "guest2",
                                                          expectedGeneration: host.gameGeneration,
                                                          contextIsValid: { true })
        guard case .failure(.saveFailed) = admissionFailure else {
            Issue.record("The staged admission save should fail.")
            return
        }
        try database.execute("DROP TRIGGER reject_fair_admission")
        #expect(host.saveGame())
        let recoveredAdmission = GameEngine(world: try JSONDecoder().decode(World.self, from: store.load().worldJSON))
        #expect(try recoveredAdmission.replayRemoteFairAction(failedAdmission).get() == nil)
        #expect(try host.applyRemoteFairAction(failedAdmission, sourceID: "guest2",
                                              expectedGeneration: host.gameGeneration,
                                              contextIsValid: { true }).get().outcome == .admitted(.charged))
    }

    @MainActor @Test func sourceQueuesRecoveryOnceAfterReload() throws {
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".fair-source-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let initial = EngineController(seed: 2, saveRoot: root)
        let gameID = try #require(initial.activeGameID)
        let store = try GameStore(folder: root.appendingPathComponent(gameID))
        var saved = try store.load()
        var raw = try #require(JSONSerialization.jsonObject(with: saved.worldJSON) as? [String: Any])
        raw["day"] = 1
        raw["minute"] = 16 * 60
        let prepared = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONSerialization.data(withJSONObject: raw)))
        let start = RemoteFairActionRequest(requestID: UUID(), sourceID: gameID, destinationID: "host",
                                            day: 61, action: .ride(.carousel))
        _ = try prepared.queueRemoteFairAction(start).get()
        try prepared.receiveRemoteFairActionReply(.init(request: start, outcome: .rideStarted), sourceID: "host").get()
        saved.day = 1
        saved.minuteOfDay = 16 * 60
        saved.worldJSON = try JSONEncoder().encode(prepared.world)
        try store.save(saved)
        let source = EngineController(saveRoot: root)
        #expect(source.prepareRemoteFairRideRecovery())
        #expect(source.prepareRemoteFairRideRecovery())
        let pending = try #require(source.pendingRemoteFairActions())
        #expect(pending.count == 1)
        #expect(pending[0].action == .rideFinish(start.requestID))
        #expect(pending[0].day == start.day)
        let restored = EngineController(saveRoot: root)
        #expect(restored.pendingRemoteFairActions() == pending)
    }

    @MainActor @Test func sourceFairQueueAndReplyAreAtomicOnSaveFailure() throws {
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".fair-source-atomic-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let initial = EngineController(seed: 2, saveRoot: root)
        let gameID = try #require(initial.activeGameID)
        let store = try GameStore(folder: root.appendingPathComponent(gameID))
        var saved = try store.load()
        var raw = try #require(JSONSerialization.jsonObject(with: saved.worldJSON) as? [String: Any])
        raw["day"] = 61
        raw["minute"] = 16 * 60
        let prepared = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONSerialization.data(withJSONObject: raw)))
        saved.day = 61
        saved.minuteOfDay = 16 * 60
        saved.worldJSON = try JSONEncoder().encode(prepared.world)
        try store.save(saved)
        let source = EngineController(saveRoot: root)
        let database = try SQLiteDatabase(path: root.appendingPathComponent(gameID)
            .appendingPathComponent("game.sqlite").path)
        try database.execute("""
            CREATE TRIGGER reject_fair_queue BEFORE INSERT ON game
            WHEN instr(CAST(NEW.world_json AS TEXT), '"pendingRemoteFairActions"') > 0
            BEGIN SELECT RAISE(FAIL, 'test save failure'); END
            """)
        let failedQueue = source.queueRemoteFairAction(destinationID: "host", destinationDay: 141, action: .food(.west),
            expectedGeneration: source.gameGeneration, contextIsValid: { true })
        guard case .failure(.saveFailed) = failedQueue else {
            Issue.record("The staged queue save should fail.")
            return
        }
        try database.execute("DROP TRIGGER reject_fair_queue")
        #expect(source.saveGame())
        #expect(source.pendingRemoteFairActions()?.isEmpty == true)
        let queued = try source.queueRemoteFairAction(destinationID: "host", destinationDay: 141, action: .food(.west),
            expectedGeneration: source.gameGeneration, contextIsValid: { true }).get()
        #expect(queued.day == 141)
        let reply = RemoteFairActionReply(request: queued, outcome: .foodServed)
        try database.execute("""
            CREATE TRIGGER reject_fair_reply BEFORE INSERT ON game
            WHEN instr(CAST(NEW.world_json AS TEXT), '"completedRemoteFairActions"') > 0
            BEGIN SELECT RAISE(FAIL, 'test save failure'); END
            """)
        let failedReply = source.receiveRemoteFairActionReply(reply, sourceID: "host",
                                                              expectedGeneration: source.gameGeneration)
        guard case .failure(.saveFailed) = failedReply else {
            Issue.record("The staged reply save should fail.")
            return
        }
        try database.execute("DROP TRIGGER reject_fair_reply")
        #expect(source.saveGame())
        #expect(source.pendingRemoteFairActions() == [queued])
        try source.receiveRemoteFairActionReply(reply, sourceID: "host",
                                                expectedGeneration: source.gameGeneration).get()
        #expect(source.pendingRemoteFairActions()?.isEmpty == true)
        let restored = EngineController(saveRoot: root)
        #expect(restored.pendingRemoteFairActions()?.isEmpty == true)
        try restored.receiveRemoteFairActionReply(reply, sourceID: "host",
                                                  expectedGeneration: restored.gameGeneration).get()
    }

    @MainActor @Test func remoteBoardingRequiresKnownEmptyRideAndCorrectPosition() throws {
        let json = """
        {"status":"reserved","site":{"origin":{"x":0,"y":20},"width":14,"depth":9,
        "coasterCenter":{"x":4,"y":23},"carouselCenter":{"x":11,"y":23}}}
        """
        let availability = try JSONDecoder().decode(FairSiteAvailabilityView.self, from: Data(json.utf8))
        let site = try #require(availability.site)
        let gate = try #require(FairSiteScenery.entrance(site))
        var snapshot = MockWorldSnapshot.make()
        snapshot.fair?.siteAvailability = availability
        snapshot.fair?.isFairWeek = true
        snapshot.fair?.isOpen = true
        let x = Double(gate.x), z = Double(site.coasterCenter.y)
        #expect(FairSiteScenery.permitsRemoteAction(.ride(.rollerCoaster), snapshot: snapshot, x: x, z: z))
        #expect(!FairSiteScenery.permitsRemoteAction(.ride(.rollerCoaster), snapshot: snapshot, x: x + 0.4, z: z))
        #expect(!FairSiteScenery.permitsRemoteAction(.ride(.rollerCoaster), snapshot: snapshot, x: x, z: z + 0.6))
        #expect(!FairSiteScenery.permitsRemoteAction(.ride(.rollerCoaster), snapshot: snapshot, x: .nan, z: z))
        snapshot.fair?.residentRides = nil
        #expect(!FairSiteScenery.permitsRemoteAction(.ride(.rollerCoaster), snapshot: snapshot, x: x, z: z))
    }

    @MainActor @Test func remoteRepliesDoNotOverwriteOtherPendingActions() {
        let bridge = RemoteFairActionBridge()
        func request(_ action: RemoteFairAction) -> RemoteFairActionRequest {
            RemoteFairActionRequest(requestID: UUID(), sourceID: "guest", destinationID: "host",
                                    day: 61, action: action)
        }
        let admission = request(.admission)
        let ride = request(.ride(.carousel))
        let food = request(.food(.west))
        let oldFood = request(.food(.east))
        let oldRide = request(.ride(.rollerCoaster))
        let admissionReply = RemoteFairActionReply(request: admission, outcome: .admitted(.charged))
        let rideReply = RemoteFairActionReply(request: ride, outcome: .rideStarted)
        let foodReply = RemoteFairActionReply(request: food, outcome: .foodServed)

        bridge.track(admission)
        bridge.track(oldRide)
        bridge.track(ride)
        bridge.track(oldFood)
        bridge.track(food)
        bridge.receive(admissionReply)
        bridge.receive(rideReply)
        bridge.receive(foodReply)
        bridge.receive(.init(request: oldRide, outcome: .rideStarted))
        bridge.receive(.init(request: oldFood, outcome: .foodServed))
        #expect(bridge.pendingReplies == [admissionReply, rideReply, foodReply])

        bridge.clear()
        bridge.receive(rideReply)
        #expect(bridge.pendingReplies.isEmpty)
    }

    @MainActor @Test func rejectedRideFinishIsRetriedAfterDayChange() throws {
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".fair-retry-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let initial = EngineController(seed: 2, saveRoot: root)
        let gameID = try #require(initial.activeGameID)
        let store = try GameStore(folder: root.appendingPathComponent(gameID))
        var saved = try store.load()
        var raw = try #require(JSONSerialization.jsonObject(with: saved.worldJSON) as? [String: Any])
        raw["day"] = 61
        raw["minute"] = 1439
        let prepared = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONSerialization.data(withJSONObject: raw)))
        let start = RemoteFairActionRequest(requestID: UUID(), sourceID: gameID, destinationID: "host",
                                            day: 61, action: .ride(.carousel))
        _ = try prepared.queueRemoteFairAction(start).get()
        try prepared.receiveRemoteFairActionReply(.init(request: start, outcome: .rideStarted), sourceID: "host").get()
        let finish = RemoteFairActionRequest(requestID: UUID(), sourceID: gameID, destinationID: "host",
                                             day: 61, action: .rideFinish(start.requestID))
        _ = try prepared.queueRemoteFairAction(finish).get()
        try prepared.receiveRemoteFairActionReply(.init(request: finish, outcome: .rejected(.invalidRequest)),
                                                  sourceID: "host").get()
        saved.day = 61
        saved.minuteOfDay = 1439
        saved.worldJSON = try JSONEncoder().encode(prepared.world)
        try store.save(saved)
        let source = EngineController(saveRoot: root)
        let revision = source.multiplayerTransferRevision
        source.advanceElapsed(Balance.realSecondsPerDay / Double(Balance.minutesPerDay) * 1.1)
        #expect(source.snapshot.day == 62)
        #expect(source.multiplayerTransferRevision != revision)
        #expect(source.prepareRemoteFairRideRecovery())
        let pending = try #require(source.pendingRemoteFairActions())
        #expect(pending.count == 1)
        #expect(pending[0].action == .rideFinish(start.requestID))
        #expect(pending[0].requestID != finish.requestID)
    }
}
