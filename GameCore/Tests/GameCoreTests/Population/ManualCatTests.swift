import Foundation
import Testing
@testable import GameCore

@Suite struct ManualCatTests {
    private func encoded(_ world: World) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try encoder.encode(world)
    }

    private func expectRejected(_ engine: GameEngine, houseID: ID, error: AddCatError) throws {
        let before = try encoded(engine.world)
        #expect(!engine.canAddCat(houseID: houseID))
        #expect(try encoded(engine.world) == before)
        do {
            _ = try engine.addCat(houseID: houseID)
            Issue.record("Expected \(error)")
        } catch let actual as AddCatError {
            #expect(actual == error)
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
        #expect(try encoded(engine.world) == before)
    }

    @Test func freeAdditionUsesHouseLocationNamesAndExistingEvent() throws {
        let engine = GameEngine(seed: 41)
        let house = try #require(engine.world.houses.first)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let beforeHouse = try encoder.encode(house)
        let previousNames = Set(([engine.world.villageName, engine.world.queenName, engine.world.main.name]
            + engine.world.people.map(\.name) + engine.world.houses.map(\.name)
            + engine.world.buildings.map(\.name) + engine.world.cats.map(\.name)
            + engine.world.coops.flatMap { $0.animals.map(\.name) }).map { $0.lowercased() })
        let rng = engine.world.rng
        let nextID = engine.world.nextID
        let eventCount = engine.world.events.count
        let beforeQuery = try encoded(engine.world)
        #expect(engine.canAddCat(houseID: house.id))
        #expect(engine.canAddCat(houseID: house.id))
        #expect(try encoded(engine.world) == beforeQuery)

        let id = try engine.addCat(houseID: house.id)
        let cat = try #require(engine.world.cats.first { $0.id == id })
        #expect(id == nextID)
        #expect(engine.world.nextID == nextID + 2)
        #expect(cat.homeID == house.id && cat.position == house.position)
        #expect(cat.journey == nil && cat.pause == 0 && !cat.rehoming)
        #expect(!previousNames.contains(cat.name.lowercased()))
        #expect(cat.name.count <= Balance.nameMaximumLength)
        let hasDigit = cat.name.contains { $0.isNumber }
        #expect(!hasDigit)
        #expect(try encoder.encode(engine.world.houses.first { $0.id == house.id }) == beforeHouse)
        #expect(engine.world.rng == rng)
        #expect(engine.world.events.count == eventCount + 1)
        let event = try #require(engine.world.events.last)
        #expect(event.kind == .catAssignedOrRehomed && event.defaultSeverity == .low)
        #expect(event.day == engine.world.day && event.minuteOfDay == engine.world.minute)
        #expect(event.facts.contains { $0.key == "cat" && $0.entityID == id && $0.text == cat.name })
        #expect(event.facts.contains { $0.key == "house" && $0.entityID == house.id && $0.text == house.name })
        #expect(engine.world.newEvents.last?.id == event.id)
        let view = try #require(engine.snapshot.houses.first { $0.id == house.id })
        #expect(view.catCount == 2 && view.catNames?.contains(cat.name) == true)
        #expect(engine.snapshot.animals.contains { $0.id == id && $0.homeID == house.id && $0.position == house.position })
    }

    @Test func capacityInvalidHouseAndVacantHouse() throws {
        let engine = GameEngine(seed: 42)
        let first = engine.world.houses[0].id
        let second = engine.world.houses[1].id
        try expectRejected(engine, houseID: engine.world.main.id, error: .houseNotFound)
        try expectRejected(engine, houseID: -1, error: .houseNotFound)
        while engine.world.cats.filter({ $0.homeID == first }).count < Balance.catsPerHouse {
            _ = try engine.addCat(houseID: first)
        }
        try expectRejected(engine, houseID: first, error: .houseFull)
        // D-494 specifies a house, not an occupied-house requirement.
        for i in engine.world.people.indices where engine.world.people[i].homeID == second {
            engine.world.people[i].homeID = nil
        }
        #expect(engine.canAddCat(houseID: second))
        let id = try engine.addCat(houseID: second)
        #expect(engine.world.cats.contains { $0.id == id && $0.homeID == second })
    }

    @Test func endedFailedAndExhaustedIDWorldsAreUnchanged() throws {
        let engine = GameEngine(seed: 4)
        let house = engine.world.houses[0].id
        engine.world.gameOver = true
        try expectRejected(engine, houseID: house, error: .gameOver)
        engine.world.gameOver = false
        engine.world.simulationError = "existing failure"
        try expectRejected(engine, houseID: house, error: .simulationFailed)
        engine.world.simulationError = nil
        engine.world.nextID = ID.max - 1
        try expectRejected(engine, houseID: house, error: .idExhausted)
    }

    @Test func idReservationAccountsForImmediateCatchesOnly() throws {
        let engine = GameEngine(seed: 6)
        let house = engine.world.houses[0]
        engine.world.cats.removeAll()
        engine.world.mice = [.init(id: engine.world.nextID, position: house.position)]
        engine.world.nextID = ID.max - 2
        try expectRejected(engine, houseID: house.id, error: .idExhausted)
        engine.world.mice[0].position = GridPoint(x: house.position.x + 100, y: house.position.y + 100)
        #expect(engine.canAddCat(houseID: house.id))
        #expect(try engine.addCat(houseID: house.id) == ID.max - 2)
        #expect(engine.world.nextID == ID.max)
        #expect(engine.world.mice.count == 1)
    }

    @Test func exhaustedNamePoolFailsAtomically() throws {
        let engine = GameEngine(seed: 12)
        let parts = ["Ada", "Bram", "Cora", "Daan", "Eira", "Freya", "Gijs", "Hugo", "Iris", "Juno", "Kato", "Luna", "Mira", "Nora", "Odin", "Puck", "Ravi", "Sofie", "Tara", "Vera", "Willem", "Yara", "Zora"]
        let names = parts + parts.flatMap { first in parts.map { first + $0 } }
        for name in names {
            engine.world.coops[0].animals.append(.init(id: engine.world.nextID, name: name, kind: .hen))
            engine.world.nextID += 1
        }
        try expectRejected(engine, houseID: engine.world.houses[0].id, error: .nameUnavailable)
    }

    @Test func addingCatImmediatelyCatchesEligibleMouse() throws {
        let engine = GameEngine(seed: 3)
        let house = engine.world.houses[0]
        engine.world.cats.removeAll { $0.homeID == house.id }
        let mouseID = engine.world.nextID
        engine.world.nextID += 1
        engine.world.mice.append(.init(id: mouseID, position: house.position))
        let id = try engine.addCat(houseID: house.id)
        #expect(engine.world.mice.isEmpty)
        let last = Array(engine.world.events.suffix(2))
        #expect(last.map(\.kind) == [.catAssignedOrRehomed, .catCatchesMouse])
        #expect(last.last?.facts.contains { $0.key == "cat" && $0.entityID == id } == true)
        #expect(last.last?.facts.contains { $0.key == "mouse" && $0.entityID == mouseID } == true)
    }

    @Test func saveRestoreAndFutureActionsContinueDeterministically() throws {
        let first = GameEngine(seed: 1337)
        first.advance(minutes: 27)
        let houseID = first.world.houses[0].id
        _ = try first.addCat(houseID: houseID)
        let saved = try encoded(first.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
        #expect(try encoded(restored.world) == saved)
        let firstID = try first.addCat(houseID: houseID)
        let restoredID = try restored.addCat(houseID: houseID)
        #expect(firstID == restoredID)
        #expect(try encoded(first.world) == encoded(restored.world))
        first.advance(minutes: 200)
        restored.advance(minutes: 200)
        #expect(try encoded(first.world) == encoded(restored.world))
    }

    @Test func existingAutomaticAssignmentRemainsActive() throws {
        var world = World(seed: 1)
        let house = world.houses[0]
        world.cats.removeAll { $0.homeID == house.id }
        world.minute = Balance.sunriseMinute - 1
        let engine = GameEngine(world: world)
        engine.advance(minutes: 1)
        #expect(engine.world.cats.filter { $0.homeID == house.id }.count == 1)
        #expect(engine.world.events.contains { $0.kind == .catAssignedOrRehomed && $0.facts.contains { $0.key == "house" && $0.entityID == house.id } })
    }
}
