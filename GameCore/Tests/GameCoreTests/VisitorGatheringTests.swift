import Foundation
import Testing
@testable import GameCore

@Suite struct VisitorGatheringTests {
    private func encoded(_ world: World) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try encoder.encode(world)
    }

    @Test(arguments: [
        (GatherableKind.tree, VisitorItemKind.wood),
        (.iron, .iron), (.stone, .stone), (.plant, .food)
    ])
    func gathersRealObjectAndPersists(kind: GatherableKind, itemKind: VisitorItemKind) throws {
        var world = World(seed: 42)
        world.minute = 100
        let object = try #require(world.gatherables.first { $0.kind.rawValue == kind.rawValue })
        for i in world.people.indices { world.people[i].knownObjects.append(object.id) }
        let engine = GameEngine(world: world)
        let result = try engine.visitorGather(objectID: object.id, expectedKind: kind).get()
        #expect(result.count == 10)
        #expect(result.map(\.id) == (0..<10).map { world.nextID + ID($0) })
        #expect(result.allSatisfy { $0.kind == itemKind })
        #expect(engine.world.nextID == world.nextID + 10)
        #expect(engine.visitorInventory == result)
        #expect(!engine.snapshot.gatherables.contains { $0.id == object.id })
        #expect(engine.world.people.allSatisfy { !$0.knownObjects.contains(object.id) })
        #expect(engine.world.collectedKinds == [object.kind])
        #expect(engine.world.rng == world.rng)
        let saved = try encoded(engine.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
        #expect(try encoded(restored.world) == saved)
        #expect(restored.visitorGather(objectID: object.id, expectedKind: kind) == .failure(.objectUnavailable))
        #expect(try encoded(restored.world) == saved)
    }

    @Test func rejectsStaleUnsupportedAndInvalidRequestsAtomically() throws {
        var world = World(seed: 1)
        world.minute = 100
        let object = try #require(world.gatherables.first { $0.kind == .tree })
        let engine = GameEngine(world: world)
        let before = try encoded(engine.world)
        #expect(engine.visitorGather(objectID: -1, expectedKind: .tree) == .failure(.objectUnavailable))
        #expect(engine.visitorGather(objectID: object.id, expectedKind: .stone) == .failure(.objectUnavailable))
        #expect(engine.visitorGather(objectID: object.id, expectedKind: .wildAnimal) == .failure(.unsupportedKind))
        #expect(try encoded(engine.world) == before)

        engine.world.gatherables.append(object)
        let duplicate = try encoded(engine.world)
        #expect(engine.visitorGather(objectID: object.id, expectedKind: .tree) == .failure(.invalidObjectState))
        #expect(try encoded(engine.world) == duplicate)
        engine.world.gatherables.removeLast()
        engine.world.visitorInventory = nil
        let legacy = try encoded(engine.world)
        #expect(engine.visitorGather(objectID: object.id, expectedKind: .tree) == .failure(.inventoryUnavailable))
        #expect(try encoded(engine.world) == legacy)
        engine.world.visitorInventory = [VisitorItem(id: 1, kind: .food), VisitorItem(id: 1, kind: .wood)]
        let invalid = try encoded(engine.world)
        #expect(engine.visitorGather(objectID: object.id, expectedKind: .tree) == .failure(.invalidInventory))
        #expect(try encoded(engine.world) == invalid)
        engine.world.visitorInventory = [VisitorItem(id: world.main.id, kind: .food)]
        let colliding = try encoded(engine.world)
        #expect(engine.visitorGather(objectID: object.id, expectedKind: .tree) == .failure(.invalidInventory))
        #expect(try encoded(engine.world) == colliding)
        engine.world.visitorInventory = []
        engine.world.gameOver = true
        let ended = try encoded(engine.world)
        #expect(engine.visitorGather(objectID: object.id, expectedKind: .tree) == .failure(.gameOver))
        #expect(try encoded(engine.world) == ended)
        engine.world.gameOver = false
        engine.world.simulationError = "fixture"
        let failed = try encoded(engine.world)
        #expect(engine.visitorGather(objectID: object.id, expectedKind: .tree) == .failure(.simulationFailed))
        #expect(try encoded(engine.world) == failed)
    }

    @Test func exhaustedAndInvalidIDsNeverPartiallyCollect() throws {
        var world = World(seed: 12)
        world.minute = 100
        let object = try #require(world.gatherables.first { $0.kind == .tree })
        world.nextID = ID.max - 9
        let engine = GameEngine(world: world)
        let before = try encoded(engine.world)
        #expect(engine.visitorGather(objectID: object.id, expectedKind: .tree) == .failure(.idExhausted))
        #expect(try encoded(engine.world) == before)
        engine.world.nextID = 0
        let zero = try encoded(engine.world)
        #expect(engine.visitorGather(objectID: object.id, expectedKind: .tree) == .failure(.idExhausted))
        #expect(try encoded(engine.world) == zero)
        engine.world.nextID = object.id
        let invalid = try encoded(engine.world)
        #expect(engine.visitorGather(objectID: object.id, expectedKind: .tree) == .failure(.invalidIDState))
        #expect(try encoded(engine.world) == invalid)
        engine.world.nextID = ID.max - 10
        let items = try engine.visitorGather(objectID: object.id, expectedKind: .tree).get()
        #expect(items.last?.id == ID.max - 1)
        #expect(engine.world.nextID == ID.max)
    }

    @Test func residentAndVisitorCannotBothCollectTarget() throws {
        var world = World(seed: 42)
        world.minute = Balance.workStartMinute
        let object = try #require(world.gatherables.first { $0.kind == .tree })
        world.people[0].job = .init(kind: .wood, buildingID: nil, skill: 1)
        world.people[0].position = object.position
        world.people[0].knownObjects = [object.id]
        let residentFirst = GameEngine(world: world)
        residentFirst.collect(0, id: object.id)
        let afterResident = try encoded(residentFirst.world)
        #expect(residentFirst.visitorGather(objectID: object.id, expectedKind: .tree) == .failure(.objectUnavailable))
        #expect(try encoded(residentFirst.world) == afterResident)

        let visitorFirst = GameEngine(world: world)
        _ = try visitorFirst.visitorGather(objectID: object.id, expectedKind: .tree).get()
        let afterVisitor = try encoded(visitorFirst.world)
        visitorFirst.collect(0, id: object.id)
        #expect(try encoded(visitorFirst.world) == afterVisitor)
        #expect(visitorFirst.world.people[0].collectedToday == 0)
    }

    @Test func residentArrivingAfterVisitorCannotGatherRemovedTarget() throws {
        var world = World(seed: 42)
        world.minute = Balance.workStartMinute
        let object = try #require(world.gatherables.first { $0.kind == .tree })
        let start = GridPoint(x: object.position.x + 1, y: object.position.y)
        world.people[0].job = .init(kind: .wood, buildingID: nil, skill: 1)
        world.people[0].position = start
        world.people[0].knownObjects = [object.id]
        world.people[0].journey = .init(purpose: .target, points: [start, object.position], targetID: object.id)
        let engine = GameEngine(world: world)
        _ = try engine.visitorGather(objectID: object.id, expectedKind: .tree).get()
        engine.advanceWorkMinute()
        #expect(engine.world.people[0].journey == nil)
        #expect(engine.world.people[0].collectedToday == 0)
        #expect(engine.world.people[0].carriedAmount == 0)
        #expect(engine.visitorInventory?.count == 10)
        engine.advanceWorkMinute()
        #expect(engine.world.people[0].journey?.targetID != object.id)
    }

    @Test func collectedKindReplenishesAfterReload() throws {
        var world = World(seed: 1337)
        world.minute = 100
        let object = try #require(world.gatherables.first { $0.kind == .plant })
        let engine = GameEngine(world: world)
        _ = try engine.visitorGather(objectID: object.id, expectedKind: .plant).get()
        let count = engine.world.gatherables.filter { $0.kind == .plant }.count
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: encoded(engine.world)))
        engine.world.minute = Balance.minutesPerDay - 1
        restored.world.minute = Balance.minutesPerDay - 1
        engine.advance(minutes: 1)
        restored.advance(minutes: 1)
        #expect(engine.world.day == world.day + 1)
        #expect(engine.world.gatherables.filter { $0.kind == .plant }.count == count + Balance.collectedKindReplenishment)
        #expect(engine.world.collectedKinds.isEmpty)
        #expect(try encoded(engine.world) == encoded(restored.world))
    }
}
