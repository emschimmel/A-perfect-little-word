import Foundation
import Testing
@testable import GameCore

@Suite struct ImmigrationSchedulingTests {
    @Test func startsDisabledAndSchedulesDeterministically() throws {
        for seed in 0..<50 {
            let first = GameEngine(seed: UInt64(seed))
            let second = GameEngine(seed: UInt64(seed))
            #expect(first.world.immigrationNextArrivalDay == nil)
            #expect(first.setImmigrationSchedulingEnabled(true))
            #expect(second.setImmigrationSchedulingEnabled(true))
            let day = try #require(first.world.immigrationNextArrivalDay)
            #expect((first.world.day + 30...first.world.day + 45).contains(day))
            #expect(second.world.immigrationNextArrivalDay == day)
            let random = first.world.rng
            #expect(first.setImmigrationSchedulingEnabled(true))
            #expect(first.world.immigrationNextArrivalDay == day)
            #expect(first.world.rng == random)
            let saved = try JSONEncoder().encode(first.world)
            let restored = try JSONDecoder().decode(World.self, from: saved)
            #expect(restored.immigrationNextArrivalDay == day)
            #expect(restored.rng == random)
        }
    }

    @Test func reenableStartsNewIntervalAndInvalidDayDoesNotChangeRandomness() throws {
        let engine = GameEngine(seed: 42)
        #expect(engine.setImmigrationSchedulingEnabled(true))
        #expect(engine.setImmigrationSchedulingEnabled(false))
        #expect(engine.world.immigrationNextArrivalDay == nil)
        engine.world.day = 100
        #expect(engine.setImmigrationSchedulingEnabled(true))
        let day = try #require(engine.world.immigrationNextArrivalDay)
        #expect((130...145).contains(day))
        #expect(engine.setImmigrationSchedulingEnabled(false))
        engine.world.day = Int.max
        let random = engine.world.rng
        #expect(!engine.setImmigrationSchedulingEnabled(true))
        #expect(engine.world.immigrationNextArrivalDay == nil)
        #expect(engine.world.rng == random)
    }

    @Test func oldSaveWithoutImmigrationFieldsRemainsDisabled() throws {
        let world = World(seed: 9)
        let data = try JSONEncoder().encode(world)
        var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object.removeValue(forKey: "immigrationNextArrivalDay")
        let oldData = try JSONSerialization.data(withJSONObject: object)
        let restored = try JSONDecoder().decode(World.self, from: oldData)
        #expect(restored.immigrationNextArrivalDay == nil)
        #expect(restored.people.allSatisfy { $0.immigrantSibling == nil })
    }
}
