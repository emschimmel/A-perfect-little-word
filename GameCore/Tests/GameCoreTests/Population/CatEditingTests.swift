import Foundation
import Testing
@testable import GameCore

@Suite struct CatEditingTests {
    private func encoded<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try encoder.encode(value)
    }

    @Test func namesUseExistingPolicyAndUpdateBothViews() throws {
        let engine = GameEngine(seed: 12)
        let cat = try #require(engine.world.cats.first)
        let houseID = try #require(cat.homeID)
        let rng = engine.world.rng
        let nextID = engine.world.nextID
        let originalEvents = try encoded(engine.world.events)
        let duplicate = engine.world.people[0].name
        try engine.renameCat(id: cat.id, name: duplicate)
        #expect(engine.snapshot.animals.first { $0.id == cat.id }?.name == duplicate)
        #expect(engine.snapshot.houses.first { $0.id == houseID }?.catNames?.contains(duplicate) == true)

        // Swift's String.count counts extended grapheme clusters, not scalars.
        let longGrapheme = "👨‍👩‍👧‍👦"
        let valid = String(repeating: longGrapheme, count: Balance.nameMaximumLength)
        try engine.renameCat(id: cat.id, name: valid)
        let invalidNames = ["", "  \n\t", valid + longGrapheme]
        for invalid in invalidNames {
            let before = try encoded(engine.world)
            #expect(throws: CatActionError.invalidName) {
                try engine.renameCat(id: cat.id, name: invalid)
            }
            #expect(try encoded(engine.world) == before)
        }
        try engine.renameCat(id: cat.id, name: "  @Cat 123!  ")
        #expect(engine.world.cats.first { $0.id == cat.id }?.name == "  @Cat 123!  ")
        #expect(engine.world.rng == rng)
        #expect(engine.world.nextID == nextID)
        #expect(try encoded(engine.world.events) == originalEvents)
    }

    @Test func rejectsUnknownEndedAndFailedWorldsAtomically() throws {
        let engine = GameEngine(seed: 1)
        let catID = try #require(engine.world.cats.first?.id)
        for state in 0...2 {
            engine.world.gameOver = state == 1
            engine.world.simulationError = state == 2 ? "existing failure" : nil
            let before = try encoded(engine.world)
            let error: CatActionError = state == 0 ? .catNotFound : (state == 1 ? .gameOver : .simulationFailed)
            let id: ID = state == 0 ? -1 : catID
            #expect(!engine.canRemoveCat(id: id))
            #expect(throws: error) { try engine.removeCat(id: id) }
            #expect(throws: error) { try engine.renameCat(id: id, name: "Valid") }
            #expect(try encoded(engine.world) == before)
        }
        engine.world.gameOver = false
        engine.world.simulationError = nil
        let nonCatID = try #require(engine.world.people.first?.id)
        #expect(!engine.canRemoveCat(id: nonCatID))
        #expect(throws: CatActionError.catNotFound) { try engine.removeCat(id: nonCatID) }
    }

    @Test func removalPreservesHistoryAndIDsAndDoesNotAdvanceRNG() throws {
        let engine = GameEngine(seed: 42)
        let houseID = engine.world.houses[0].id
        let id = try engine.addCat(houseID: houseID)
        let oldName = try #require(engine.world.cats.first { $0.id == id }?.name)
        let oldEvents = try encoded(engine.world.events)
        let rng = engine.world.rng
        let nextID = engine.world.nextID
        try engine.renameCat(id: id, name: "Renamed")
        #expect(engine.world.events.last?.facts.contains { $0.entityID == id && $0.text == oldName } == true)
        #expect(engine.canRemoveCat(id: id))
        let beforeQuery = try encoded(engine.world)
        #expect(engine.canRemoveCat(id: id))
        #expect(try encoded(engine.world) == beforeQuery)
        try engine.removeCat(id: id)
        #expect(!engine.snapshot.animals.contains { $0.id == id })
        #expect(engine.snapshot.houses.first { $0.id == houseID }?.catNames?.contains("Renamed") == false)
        #expect(try encoded(engine.world.events) == oldEvents)
        #expect(engine.world.nextID == nextID)
        #expect(engine.world.rng == rng)
        #expect(!engine.canRemoveCat(id: id))
        let newID = try engine.addCat(houseID: houseID)
        #expect(newID > id)
    }

    @Test func removalRehomesWaitingStrayAndReservesEventID() throws {
        let engine = GameEngine(seed: 3)
        // Fill each occupied house, then introduce one waiting stray.
        for house in engine.world.houses {
            while engine.world.cats.filter({ $0.homeID == house.id }).count < Balance.catsPerHouse {
                let id = engine.world.nextID
                engine.world.nextID += 1
                engine.world.cats.append(.init(id: id, name: "Other", homeID: house.id, position: house.position))
            }
        }
        let house = engine.world.houses[0]
        let removed = try #require(engine.world.cats.first { $0.homeID == house.id })
        let strayID = engine.world.nextID
        engine.world.nextID += 1
        engine.world.cats.append(.init(id: strayID, name: "Waiting", homeID: nil, position: house.position))
        let rng = engine.world.rng
        let savedNextID = engine.world.nextID
        engine.world.nextID = ID.max
        let before = try encoded(engine.world)
        #expect(!engine.canRemoveCat(id: removed.id))
        #expect(throws: CatActionError.idExhausted) { try engine.removeCat(id: removed.id) }
        #expect(try encoded(engine.world) == before)
        engine.world.nextID = savedNextID
        try engine.removeCat(id: removed.id)
        #expect(engine.world.cats.first { $0.id == strayID }?.homeID == house.id)
        #expect(engine.world.cats.first { $0.id == strayID }?.rehoming == true)
        #expect(engine.world.events.last?.kind == .catAssignedOrRehomed)
        #expect(engine.world.events.last?.facts.contains { $0.entityID == strayID && $0.text == "Waiting" } == true)
        #expect(engine.world.nextID == savedNextID + 1)
        #expect(engine.world.rng == rng)
    }

    @Test func oldAndEditedWorldsRoundTripAndContinueIdentically() throws {
        let original = GameEngine(seed: 1337)
        original.advance(minutes: 27)
        let oldSave = try encoded(original.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: oldSave))
        #expect(try encoded(restored.world) == oldSave)
        let catID = try #require(original.world.cats.first?.id)
        let otherID = try #require(original.world.cats.last?.id)
        try original.renameCat(id: catID, name: "Save 🐈")
        try restored.renameCat(id: catID, name: "Save 🐈")
        try original.removeCat(id: otherID)
        try restored.removeCat(id: otherID)
        let editedSave = try encoded(original.world)
        #expect(try encoded(restored.world) == editedSave)
        let reloaded = GameEngine(world: try JSONDecoder().decode(World.self, from: editedSave))
        #expect(try encoded(reloaded.world) == editedSave)
        original.advance(minutes: 200)
        reloaded.advance(minutes: 200)
        #expect(try encoded(original.world) == encoded(reloaded.world))
    }

    @Test func removingLastCatDoesNotDisableSunriseCreation() throws {
        var world = World(seed: 1)
        world.minute = Balance.sunriseMinute - 1
        let engine = GameEngine(world: world)
        let cat = try #require(engine.world.cats.first)
        let homeID = try #require(cat.homeID)
        try engine.removeCat(id: cat.id)
        #expect(!engine.world.cats.contains { $0.homeID == homeID })
        engine.advance(minutes: 1)
        let replacement = try #require(engine.world.cats.first { $0.homeID == homeID })
        #expect(replacement.id != cat.id)
    }
}
