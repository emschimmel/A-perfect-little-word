import Foundation
import Testing
@testable import GameCore

@Suite struct ManualChickenCoopTests {
    private func encoded<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try encoder.encode(value)
    }

    private func canonicalCoops(_ world: World) throws -> Data {
        let decoded = try JSONDecoder().decode(World.self, from: encoded(world))
        return try encoded(GameEngine(world: decoded).world.coops)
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
        while e.world.newBuildingPosition() != nil && e.world.coops.count < Balance.maximumChickenCoopCount {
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
        try reject(.maximumCoopsReached)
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

    @Test func fiveAdditionalCoopsCanBeRemovedButStarterCannot() throws {
        let engine = GameEngine(seed: 7)
        let starterID = try #require(engine.world.coops.first?.buildingID)
        let beforeStarterRemoval = try encoded(engine.world)
        #expect(!engine.canRemoveChickenCoop(id: starterID))
        #expect(throws: ChickenCoopActionError.starterCoopCannotBeRemoved) {
            try engine.removeChickenCoop(id: starterID)
        }
        #expect(try encoded(engine.world) == beforeStarterRemoval)

        var addedIDs: [ID] = []
        for _ in 0..<5 { addedIDs.append(try engine.addChickenCoop()) }
        #expect(engine.world.coops.count == Balance.maximumChickenCoopCount)
        #expect(!engine.canAddChickenCoop())
        let beforeSixth = try encoded(engine.world)
        #expect(throws: ChickenCoopActionError.maximumCoopsReached) { try engine.addChickenCoop() }
        #expect(try encoded(engine.world) == beforeSixth)

        let removedID = addedIDs[0]
        guard let coopIndex = engine.world.coops.firstIndex(where: { $0.buildingID == removedID }),
              let motherID = engine.world.coops[coopIndex].animals.first(where: { $0.kind == .hen })?.id else {
            Issue.record("Expected an added coop with a hen")
            return
        }
        let eggID = engine.world.nextID
        engine.world.nextID += 1
        engine.world.coops[coopIndex].eggs.append(.init(id: eggID, motherID: motherID))
        #expect(engine.canRemoveChickenCoop(id: removedID))
        try engine.removeChickenCoop(id: removedID)
        #expect(!engine.world.coops.contains { $0.buildingID == removedID })
        #expect(!engine.world.buildings.contains { $0.id == removedID })
        #expect(engine.world.events.last?.kind == .coopLifecycle)
        #expect(engine.world.events.last?.facts.contains { $0.key == "animalsRemoved" && $0.number == 4 } == true)
        #expect(engine.world.events.last?.facts.contains { $0.key == "eggsRemoved" && $0.number == 1 } == true)
        #expect(engine.canAddChickenCoop())

        let saved = try encoded(engine.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
        #expect(try canonicalCoops(restored.world) == canonicalCoops(engine.world))
        #expect(!restored.world.coops.contains { $0.buildingID == removedID })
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
            #expect(Set(e.snapshot.coops.first { $0.id == id }?.animals.compactMap(\.id) ?? []) == birdIDs)
            for hen in coop.animals where hen.kind == .hen {
                var stream = e.animalRNG(hen.id, 7)
                let rolled = stream.nextUnit() < Balance.eggLayChance
                let minute = rolled ? Int.random(in: 0..<Balance.minutesPerDay, using: &stream) : nil
                let nowAbsolute = (e.world.day - 1) * Balance.minutesPerDay + now
                let expected = minute.flatMap { $0 > now ? max(nowAbsolute + Balance.chickenNestVisitMinutes,
                                                               (e.world.day - 1) * Balance.minutesPerDay + $0) : nil }
                #expect(coop.layingPlans?.first { $0.henID == hen.id && $0.dueMinute < e.world.day * Balance.minutesPerDay }?.dueMinute == expected)
                if let minute, minute > now { observedFutureEgg = true }
                if let minute, minute <= now { observedPastEgg = true }
            }
            #expect(coop.collections.allSatisfy { $0.minute > now && $0.minute < Balance.dinnerMinute })
            let saved = try encoded(e.world)
            let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
            #expect(try canonicalCoops(restored.world) == canonicalCoops(e.world))
            e.advance(minutes: Balance.minutesPerDay - now + 5)
            restored.advance(minutes: Balance.minutesPerDay - now + 5)
            #expect(try canonicalCoops(e.world) == canonicalCoops(restored.world))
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
        #expect(try canonicalCoops(e.world) == canonicalCoops(restored.world))
    }
}
