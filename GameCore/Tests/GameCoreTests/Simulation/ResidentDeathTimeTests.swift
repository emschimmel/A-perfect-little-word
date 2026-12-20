import Foundation
import Testing
@testable import GameCore

@Suite struct ResidentDeathTimeTests {
    @Test func recordedDeathTimeSurvivesWorldAndSnapshotRoundTrips() throws {
        var world = World(seed: 9)
        world.people[0].kind = .child
        world.people[1].isDead = true
        world.people[0].adultAbsentSince = 0
        world.day = 2
        world.minute = 537
        let id = world.people[0].id
        let engine = GameEngine(world: world)
        engine.updateChildSafety(resolveAdoption: false)

        let event = try #require(engine.world.events.first {
            $0.kind == .villagerDeath && $0.facts.contains { $0.key == "subject" && $0.entityID == id }
        })
        let expected = ResidentDeathTime(day: event.day, minuteOfDay: event.minuteOfDay)
        #expect(engine.snapshot.workers.first { $0.id == id }?.deathTime == expected)
        let restoredWorld = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world))
        let restoredSnapshot = restoredWorld.snapshot()
        #expect(restoredSnapshot.workers.first { $0.id == id }?.deathTime == expected)
        let decodedSnapshot = try JSONDecoder().decode(WorldSnapshot.self, from: JSONEncoder().encode(restoredSnapshot))
        #expect(decodedSnapshot.workers.first { $0.id == id }?.deathTime == expected)
        #expect(decodedSnapshot.workers.first { $0.id == world.people[1].id }?.deathTime == nil)
        #expect(decodedSnapshot.workers.filter { !$0.isDead }.allSatisfy { $0.deathTime == nil })
    }

    @Test func olderSnapshotsAndWorldsDoNotInventMissingDeathTimes() throws {
        var world = World(seed: 42)
        world.people[0].isDead = true
        let savedWorld = try JSONEncoder().encode(world)
        let restored = try JSONDecoder().decode(World.self, from: savedWorld)
        #expect(restored.snapshot().workers.first { $0.id == world.people[0].id }?.deathTime == nil)

        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(restored.snapshot())) as? [String: Any])
        json["schemaVersion"] = 43
        var workers = try #require(json["workers"] as? [[String: Any]])
        for i in workers.indices { workers[i].removeValue(forKey: "deathTime") }
        json["workers"] = workers
        let snapshot = try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(snapshot.workers.allSatisfy { $0.deathTime == nil })
    }
}
