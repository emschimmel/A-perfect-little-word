import Foundation
import Testing
@testable import GameCore

@Suite struct VisitorGatheringTests {
    private func encoded(_ world: World) throws -> Data {
        try encodedWorld(world)
    }

    private func begin(_ engine: GameEngine, objectID: ID, kind: GatherableKind) -> Bool {
        if case .success = engine.beginVisitorGathering(objectID: objectID, expectedKind: kind) { return true }
        return false
    }

    private func beginFailure(_ engine: GameEngine, objectID: ID, kind: GatherableKind)
        -> VisitorGatheringError? {
        if case .failure(let error) = engine.beginVisitorGathering(objectID: objectID, expectedKind: kind) {
            return error
        }
        return nil
    }

    private func completeGathering(_ engine: GameEngine, objectID: ID,
                                   kind: GatherableKind)
        -> Result<[VisitorItem], VisitorGatheringError> {
        switch engine.beginVisitorGathering(objectID: objectID, expectedKind: kind) {
        case .failure(let error): return .failure(error)
        case .success: break
        }
        guard engine.updateVisitorGathering(remainingMilliseconds: 0) else {
            return .failure(.actionNotReady)
        }
        return engine.visitorGather(objectID: objectID, expectedKind: kind)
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
        let nextID = engine.world.nextID
        let result = try completeGathering(engine, objectID: object.id, kind: kind).get()
        #expect(result.count == 10)
        #expect(result.map(\.id) == (0..<10).map { nextID + ID($0) })
        #expect(result.allSatisfy { $0.kind == itemKind })
        #expect(engine.world.nextID == nextID + 10)
        #expect(engine.visitorInventory == result)
        #expect(!engine.snapshot.gatherables.contains { $0.id == object.id })
        #expect(engine.world.people.allSatisfy { !$0.knownObjects.contains(object.id) })
        #expect(engine.world.collectedKinds == [object.kind])
        #expect(engine.world.rng == world.rng)
        let saved = try encoded(engine.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
        #expect(try encoded(restored.world) == saved)
        #expect(completeGathering(restored, objectID: object.id, kind: kind) == .failure(.objectUnavailable))
        #expect(try encoded(restored.world) == saved)
    }

    @Test func inProgressGatheringRestoresItsRemainingRealTime() throws {
        var world = World(seed: 42)
        world.minute = 100
        let object = try #require(world.gatherables.first { $0.kind == .tree })
        let engine = GameEngine(world: world)
        #expect(begin(engine, objectID: object.id, kind: .tree))
        #expect(engine.updateVisitorGathering(remainingMilliseconds: 6_250))

        let saved = try encoded(engine.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
        guard case .gathering(let savedAction) = restored.snapshot.visitorAction else {
            Issue.record("Gathering action was not included in the snapshot.")
            return
        }
        #expect(savedAction.objectID == object.id)
        #expect(savedAction.remainingMilliseconds == 6_250)
        #expect(restored.updateVisitorGathering(remainingMilliseconds: 0))
        #expect(try restored.visitorGather(objectID: object.id, expectedKind: .tree).get().count == 10)
        #expect(restored.snapshot.visitorAction == nil)
    }

    @Test func rejectsStaleUnsupportedAndInvalidRequestsAtomically() throws {
        var world = World(seed: 1)
        world.minute = 100
        let object = try #require(world.gatherables.first { $0.kind == .tree })
        let engine = GameEngine(world: world)
        let before = try encoded(engine.world)
        #expect(beginFailure(engine, objectID: -1, kind: .tree) == .objectUnavailable)
        #expect(beginFailure(engine, objectID: object.id, kind: .stone) == .objectUnavailable)
        #expect(beginFailure(engine, objectID: object.id, kind: .wildAnimal) == .unsupportedKind)
        #expect(try encoded(engine.world) == before)

        engine.world.gatherables.append(object)
        let duplicate = try encoded(engine.world)
        #expect(beginFailure(engine, objectID: object.id, kind: .tree) == .invalidObjectState)
        #expect(try encoded(engine.world) == duplicate)
        engine.world.gatherables.removeLast()
        engine.world.visitorInventory = nil
        let legacy = try encoded(engine.world)
        #expect(beginFailure(engine, objectID: object.id, kind: .tree) == .inventoryUnavailable)
        #expect(try encoded(engine.world) == legacy)
        engine.world.visitorInventory = [VisitorItem(id: 1, kind: .food), VisitorItem(id: 1, kind: .wood)]
        #expect(begin(engine, objectID: object.id, kind: .tree))
        #expect(engine.updateVisitorGathering(remainingMilliseconds: 0))
        let invalidAction = try encoded(engine.world)
        #expect(engine.visitorGather(objectID: object.id, expectedKind: .tree) == .failure(.invalidInventory))
        #expect(try encoded(engine.world) == invalidAction)
        engine.world.visitorInventory = [VisitorItem(id: world.main.id, kind: .food)]
        engine.cancelVisitorGathering()
        #expect(begin(engine, objectID: object.id, kind: .tree))
        #expect(engine.updateVisitorGathering(remainingMilliseconds: 0))
        let collidingAction = try encoded(engine.world)
        #expect(engine.visitorGather(objectID: object.id, expectedKind: .tree) == .failure(.invalidInventory))
        #expect(try encoded(engine.world) == collidingAction)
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
        #expect(begin(engine, objectID: object.id, kind: .tree))
        #expect(engine.updateVisitorGathering(remainingMilliseconds: 0))
        let active = try encoded(engine.world)
        #expect(engine.visitorGather(objectID: object.id, expectedKind: .tree) == .failure(.idExhausted))
        #expect(try encoded(engine.world) == active)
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

    @Test func gatheringIDValidationPreservesErrorPrecedence() throws {
        var world = World(seed: 12)
        world.minute = 100
        let object = try #require(world.gatherables.first { $0.kind == .iron })
        let engine = GameEngine(world: world)
        #expect(begin(engine, objectID: object.id, kind: .iron))
        #expect(engine.updateVisitorGathering(remainingMilliseconds: 0))
        engine.world.visitorInventory = [.init(id: 0, kind: .wood)]

        engine.world.nextID = 0
        let exhausted = try encoded(engine.world)
        #expect(engine.visitorGather(objectID: object.id, expectedKind: .iron) == .failure(.idExhausted))
        #expect(try encoded(engine.world) == exhausted)

        engine.world.nextID = object.id
        let invalidInventory = try encoded(engine.world)
        #expect(engine.visitorGather(objectID: object.id, expectedKind: .iron) == .failure(.invalidInventory))
        #expect(try encoded(engine.world) == invalidInventory)

        engine.world.visitorInventory = []
        let invalidWorld = try encoded(engine.world)
        #expect(engine.visitorGather(objectID: object.id, expectedKind: .iron) == .failure(.invalidIDState))
        #expect(try encoded(engine.world) == invalidWorld)
    }

    @Test func residentAndVisitorCannotBothCollectTarget() throws {
        var world = World(seed: 42)
        world.minute = Balance.workStartMinute
        let object = try #require(world.gatherables.first { $0.kind == .tree })
        world.people[0].job = .init(kind: .wood, buildingID: nil, skill: 1)
        world.people[0].position = object.position
        world.people[0].knownObjects = [object.id]
        let residentFirst = GameEngine(world: world)
        #expect(begin(residentFirst, objectID: object.id, kind: .tree))
        residentFirst.collect(0, id: object.id)
        #expect(residentFirst.updateVisitorGathering(remainingMilliseconds: 0))
        let afterResident = try encoded(residentFirst.world)
        #expect(residentFirst.visitorGather(objectID: object.id, expectedKind: .tree) == .failure(.objectUnavailable))
        #expect(try encoded(residentFirst.world) == afterResident)

        let visitorFirst = GameEngine(world: world)
        _ = try completeGathering(visitorFirst, objectID: object.id, kind: .tree).get()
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
        world.people[0].journey = .init(purpose: .target, points: [start, object.position], targetID: object.id,
                                           walkingMinutesPerHouseWidth: nil) // arrives after one pre-D-595 minute
        let engine = GameEngine(world: world)
        _ = try completeGathering(engine, objectID: object.id, kind: .tree).get()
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
        _ = try completeGathering(engine, objectID: object.id, kind: .plant).get()
        let count = engine.world.gatherables.filter { $0.kind == .plant }.count
        let restored = GameEngine(world: try roundTrippedWorld(engine.world))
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
