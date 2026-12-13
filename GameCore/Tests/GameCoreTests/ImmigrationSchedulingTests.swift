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

    @Test func disabledScheduleSurvivesReloadAndReenableDrawsFreshInterval() throws {
        let engine = GameEngine(seed: 1337)
        #expect(engine.setImmigrationSchedulingEnabled(true))
        #expect(engine.setImmigrationSchedulingEnabled(false))
        let randomAfterDisable = engine.world.rng
        #expect(engine.setImmigrationSchedulingEnabled(false))
        #expect(engine.world.rng == randomAfterDisable)

        engine.world.day = 100
        engine.world.minute = 1
        let saved = try JSONEncoder().encode(engine.world)
        let resumed = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
        #expect(resumed.world.immigrationNextArrivalDay == nil)
        var expectedRandom = resumed.world.rng
        let expectedDay = resumed.world.day + Int.random(in: Balance.immigrationIntervalDays, using: &expectedRandom)
        #expect(resumed.setImmigrationSchedulingEnabled(true))
        #expect(resumed.world.immigrationNextArrivalDay == expectedDay)
        #expect(resumed.world.rng == expectedRandom)
        #expect(engine.setImmigrationSchedulingEnabled(true))
        #expect(engine.world.immigrationNextArrivalDay == expectedDay)
        #expect(engine.world.rng == expectedRandom)
    }

    @Test func independentlySavedWorldsKeepTheirOwnSchedulesAndRandomness() throws {
        let first = GameEngine(seed: 1)
        let second = GameEngine(seed: 12)
        #expect(first.setImmigrationSchedulingEnabled(true))
        let firstDay = try #require(first.world.immigrationNextArrivalDay)
        let firstRNG = first.world.rng
        let firstSave = try JSONEncoder().encode(first.world)
        let secondSave = try JSONEncoder().encode(second.world)

        let switchedSecond = GameEngine(world: try JSONDecoder().decode(World.self, from: secondSave))
        #expect(switchedSecond.world.immigrationNextArrivalDay == nil)
        #expect(switchedSecond.setImmigrationSchedulingEnabled(true))
        let secondDay = try #require(switchedSecond.world.immigrationNextArrivalDay)
        let secondRNG = switchedSecond.world.rng
        let updatedSecondSave = try JSONEncoder().encode(switchedSecond.world)

        let switchedFirst = GameEngine(world: try JSONDecoder().decode(World.self, from: firstSave))
        #expect(switchedFirst.world.immigrationNextArrivalDay == firstDay)
        #expect(switchedFirst.world.rng == firstRNG)
        #expect(switchedFirst.setImmigrationSchedulingEnabled(false))
        let restoredSecond = GameEngine(world: try JSONDecoder().decode(World.self, from: updatedSecondSave))
        #expect(restoredSecond.world.immigrationNextArrivalDay == secondDay)
        #expect(restoredSecond.world.rng == secondRNG)
    }
}
