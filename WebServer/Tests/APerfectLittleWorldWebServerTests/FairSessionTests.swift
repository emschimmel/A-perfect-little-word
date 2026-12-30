import Foundation
import Testing
@testable import GameCore
import Persistence
@testable import APerfectLittleWorldWebServer

struct FairSessionTests {
    @Test func fairTripStartsAndContinuesAfterWebHostReload() throws {
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".web-fair-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let host = GameHost(root: root)
        let game = try host.createGame(name: "Fair")
        let store = try GameStore(folder: root.appendingPathComponent(game.id))
        var saved = try store.load()

        var world = World(seed: 2)
        world.day = 3 * Balance.daysPerSeason + 1
        world.minute = Balance.fairOpenMinute
        for index in world.houses.indices {
            world.houses[index].budget = 1_000
            world.houses[index].food = 1_000
        }
        let engine = GameEngine(world: world)
        saved.day = engine.world.day
        saved.minuteOfDay = engine.world.minute
        saved.worldJSON = try JSONEncoder().encode(engine.world)
        try store.save(saved)

        let opened = try host.openGame(id: game.id, requestedSessionID: nil)
        let advanced = try host.advance(gameID: game.id, sessionID: opened.sessionID, minutes: 1)
        #expect(advanced.snapshot.day == world.day)
        let persisted = try store.load()
        let restored = try JSONDecoder().decode(World.self, from: persisted.worldJSON)
        #expect(restored.failure == nil)
        #expect(restored.minute == world.minute + 1)
        try #require(!(restored.fairResidentTrips ?? []).isEmpty)

        try host.closeGame(gameID: game.id, sessionID: opened.sessionID)
        let reopened = try host.openGame(id: game.id, requestedSessionID: nil)
        _ = try host.advance(gameID: game.id, sessionID: reopened.sessionID, minutes: 1)
        let resumed = try JSONDecoder().decode(World.self, from: store.load().worldJSON)
        #expect(resumed.failure == nil)
        #expect(resumed.minute == world.minute + 2)

        try host.closeGame(gameID: game.id, sessionID: reopened.sessionID)
        let waiting = GameEngine(world: resumed)
        #expect(waiting.setFairResidentSoloEnabled(true))
        waiting.setFairResidentRidesEnabled(false)
        for _ in 0..<180 {
            if (waiting.world.fairResidentTrips ?? []).contains(where: { $0.phase == .waitingForRide }) {
                break
            }
            waiting.advance(minutes: 1)
        }
        try #require((waiting.world.fairResidentTrips ?? []).contains { $0.phase == .waitingForRide })
        var waitingSave = try store.load()
        waitingSave.day = waiting.world.day
        waitingSave.minuteOfDay = waiting.world.minute
        waitingSave.worldJSON = try JSONEncoder().encode(waiting.world)
        try store.save(waitingSave)
        let rideSession = try host.openGame(id: game.id, requestedSessionID: nil)
        _ = try host.advance(gameID: game.id, sessionID: rideSession.sessionID, minutes: 1)
        let riding = try JSONDecoder().decode(World.self, from: store.load().worldJSON)
        #expect(riding.failure == nil)
        #expect((riding.fairResidentTrips ?? []).contains { $0.phase == .riding })
    }
}
