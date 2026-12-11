import Foundation
import Testing
@testable import GameCore

@Suite struct ManualChickenCoopTests {
    private func encoded<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try encoder.encode(value)
    }

    @Test func seededAdditionsAreFreeUniqueAndOccupyRoadFrontage() throws {
        for seed in [UInt64(1), 12, 42, 1337] {
            let a = GameEngine(seed: seed)
            let b = GameEngine(seed: seed)
            let before = try encoded(a.world)
            #expect(a.canAddChickenCoop())
            #expect(try encoded(a.world) == before)
            let spent = a.world.queenSpent
            let resources = (a.world.queenWood, a.world.queenIron, a.world.queenStone, a.world.queenFood)
            for _ in 0..<3 {
                let expectedPosition = try #require(a.world.newBuildingPosition())
                let id = try a.addChickenCoop()
                #expect(try b.addChickenCoop() == id)
                let building = try #require(a.world.buildings.first { $0.id == id })
                let coop = try #require(a.world.coops.first { $0.buildingID == id })
                #expect(building.position == expectedPosition)
                #expect(a.blockedCells.contains(building.position))
                #expect(!a.world.roads.contains(building.position))
                #expect(a.world.roads.contains { abs($0.x - building.position.x) + abs($0.y - building.position.y) == 1 })
                #expect(coop.animals.filter { $0.kind == .rooster }.count == 1)
                #expect(coop.animals.filter { $0.kind == .hen }.count == 3)
                #expect(coop.eggs.isEmpty)
                #expect(a.snapshot.buildings.contains { $0.id == id && $0.position == expectedPosition })
                #expect(a.snapshot.coops.first { $0.id == id }?.animals.count == 4)
                #expect(a.world.events.last?.kind == .buildingCompleted)
                #expect(a.world.events.last?.facts.contains { $0.key == "buildingType" && $0.text == BuildingType.chickenCoop.rawValue } == true)
            }
            #expect(a.world.queenSpent == spent)
            #expect(a.world.queenWood == resources.0 && a.world.queenIron == resources.1)
            #expect(a.world.queenStone == resources.2 && a.world.queenFood == resources.3)
            let names = [a.world.villageName, a.world.queenName, a.world.main.name] +
                a.world.people.map(\.name) + a.world.houses.map(\.name) + a.world.buildings.map(\.name) +
                a.world.cats.map(\.name) + a.world.coops.flatMap { $0.animals.map(\.name) }
            #expect(Set(names.map { $0.lowercased() }).count == names.count)
            let ids = [a.world.main.id] + a.world.houses.map(\.id) + a.world.buildings.map(\.id) +
                a.world.people.map(\.id) + a.world.cats.map(\.id) + a.world.gatherables.map(\.id) +
                a.world.coops.flatMap { $0.animals.map(\.id) } + a.world.events.map(\.id)
            #expect(Set(ids).count == ids.count)
            #expect(try encoded(a.world) == encoded(b.world))
        }
    }

    @Test func fullMapAndOtherErrorsLeaveWorldUnchanged() throws {
        let e = GameEngine(seed: 42)
        while e.world.newBuildingPosition() != nil {
            _ = try e.addChickenCoop()
        }
        func reject(_ expected: ChickenCoopActionError) throws {
            let before = try encoded(e.world)
            #expect(!e.canAddChickenCoop())
            do {
                _ = try e.addChickenCoop()
                Issue.record("Expected \(expected)")
            } catch let error as ChickenCoopActionError {
                #expect(error == expected)
            }
            #expect(try encoded(e.world) == before)
        }
        try reject(.noSpace)
        e.world.gameOver = true
        try reject(.gameOver)
        e.world.gameOver = false
        e.world.simulationError = "test"
        try reject(.simulationFailed)

        let exhausted = GameEngine(seed: 1)
        exhausted.world.nextID = ID.max - 1
        let before = try encoded(exhausted.world)
        #expect(!exhausted.canAddChickenCoop())
        #expect(throws: ChickenCoopActionError.idExhausted) { try exhausted.addChickenCoop() }
        #expect(try encoded(exhausted.world) == before)
    }

    @Test func scheduledHensAndVisitsSurviveSaveAndContinueMidDay() throws {
        var observedFutureEgg = false
        var observedPastEgg = false
        for seed in UInt64(1)...64 {
            let e = GameEngine(seed: seed)
            e.advance(minutes: Balance.workStartMinute + 30)
            let now = e.world.minute
            let id = try e.addChickenCoop()
            let coop = try #require(e.world.coops.first { $0.buildingID == id })
            let birdIDs = Set(coop.animals.map(\.id))
            #expect(Set(e.snapshot.animals.filter { birdIDs.contains($0.id) }.map(\.id)) == birdIDs)
            for hen in coop.animals where hen.kind == .hen {
                var stream = e.animalRNG(hen.id, 7)
                let rolled = stream.nextUnit() < Balance.eggLayChance
                let minute = rolled ? Int.random(in: 0..<Balance.minutesPerDay, using: &stream) : nil
                let expected = minute.flatMap { $0 > now ? $0 : nil }
                #expect(coop.laySchedule.first { $0.id == hen.id }?.minute == expected)
                if let minute, minute > now { observedFutureEgg = true }
                if let minute, minute <= now { observedPastEgg = true }
            }
            #expect(coop.collections.allSatisfy { $0.minute > now && $0.minute < Balance.dinnerMinute })
            let saved = try encoded(e.world)
            let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
            #expect(try encoded(restored.world) == saved)
            e.advance(minutes: Balance.minutesPerDay - now + 5)
            restored.advance(minutes: Balance.minutesPerDay - now + 5)
            #expect(try encoded(e.world) == encoded(restored.world))
            #expect(e.world.buildings.contains { $0.id == id })
            if observedFutureEgg && observedPastEgg { break }
        }
        #expect(observedFutureEgg)
        #expect(observedPastEgg)
    }

    @Test func addingBeforeFirstTickDoesNotRerollOrReplayCurrentDay() throws {
        let e = GameEngine(seed: 12)
        let id = try e.addChickenCoop()
        let before = try #require(e.world.coops.first { $0.buildingID == id })
        let saved = try encoded(e.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
        e.advance(minutes: 1)
        restored.advance(minutes: 1)
        let after = try #require(e.world.coops.first { $0.buildingID == id })
        #expect(try encoded(before) == encoded(after))
        #expect(try encoded(e.world) == encoded(restored.world))
    }
}
