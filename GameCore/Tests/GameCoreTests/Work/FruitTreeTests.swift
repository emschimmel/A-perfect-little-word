import Foundation
import Testing
@testable import GameCore

@Suite struct FruitTreeTests {
    private func trees(_ world: World) -> [ID: FruitTree] {
        Dictionary(uniqueKeysWithValues: world.gatherables.compactMap {
            guard $0.kind == .tree, let tree = $0.fruitTree else { return nil }
            return ($0.id, tree)
        })
    }

    @Test func freshTreesAreSavedAndTheirStreamResumes() throws {
        let engine = GameEngine(seed: 817)
        #expect(trees(engine.world).count == Balance.initialObjectsPerKind)
        let restored = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)))
        #expect(trees(engine.world) == trees(restored.world))
        #expect(engine.world.fruitTreeRNG == restored.world.fruitTreeRNG)
        let gameplayRNG = engine.world.rng
        #expect(engine.drawFruitTree() == restored.drawFruitTree())
        #expect(engine.world.rng == gameplayRNG)
        #expect(engine.world.fruitTreeRNG == restored.world.fruitTreeRNG)
    }

    @Test func oldTreeMigrationIsStableAndDoesNotAdvanceGameplayRNG() throws {
        let original = World(seed: 921)
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(original)) as? [String: Any])
        object.removeValue(forKey: "fruitTreeRNG")
        var gatherables = try #require(object["gatherables"] as? [[String: Any]])
        for index in gatherables.indices { gatherables[index].removeValue(forKey: "fruitTree") }
        object["gatherables"] = gatherables
        let first = try JSONDecoder().decode(World.self, from: JSONSerialization.data(withJSONObject: object))
        object["gatherables"] = Array(gatherables.reversed())
        let reordered = try JSONDecoder().decode(World.self, from: JSONSerialization.data(withJSONObject: object))
        let firstEngine = GameEngine(world: first)
        let secondEngine = GameEngine(world: reordered)
        #expect(firstEngine.world.rng == original.rng)
        #expect(secondEngine.world.rng == original.rng)
        #expect(trees(firstEngine.world) == trees(secondEngine.world))
        #expect(trees(firstEngine.world) == trees(original))
        let stream = firstEngine.world.fruitTreeRNG
        firstEngine.migrateFruitTrees()
        #expect(firstEngine.world.fruitTreeRNG == stream)
        let restored = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(firstEngine.world)))
        #expect(trees(restored.world) == trees(firstEngine.world))
        #expect(restored.world.fruitTreeRNG == stream)
    }

    @Test func generatedKindsAndBearingAreIndependentAndBounded() {
        var rng = FruitTree.initialRNG(seed: 8)
        var counts: [FruitTree.Kind: Int] = [:]
        var bearing = 0
        for _ in 0..<10_000 {
            let tree = FruitTree.draw(using: &rng)
            counts[tree.kind, default: 0] += 1
            if tree.bearsFruit {
                #expect(tree.kind != .ordinary)
                bearing += 1
            }
        }
        #expect((800...1200).contains(counts[.apple, default: 0]))
        #expect((800...1200).contains(counts[.pear, default: 0]))
        #expect((1000...1400).contains(bearing))
    }

    @Test(arguments: [FruitTree.Kind.apple, .pear])
    func residentFruitSurvivesReloadAndDeath(kind: FruitTree.Kind) throws {
        var world = World(seed: 812)
        world.minute = 100
        let index = try #require(world.gatherables.firstIndex { $0.kind == .tree })
        let id = world.gatherables[index].id
        world.gatherables[index].fruitTree = FruitTree(kind: kind, bearsFruit: true)
        world.people[0].job = .init(kind: .wood, buildingID: nil, skill: 10)
        let foodKind: FoodKind = kind == .apple ? .apple : .pear
        let houseID = try #require(world.people[0].homeID)
        let engine = GameEngine(world: world)
        engine.collect(0, id: id)
        #expect(engine.world.people[0].carriedResource == .wood)
        #expect(engine.world.people[0].carriedFruit?.quantity(of: foodKind) == 5)
        let loaded = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)))
        let h = try #require(loaded.world.houses.firstIndex { $0.id == houseID })
        let before = loaded.world.houses[h].food
        #expect(loaded.handleDeathInventory(0))
        #expect(loaded.world.houses[h].food == before + 5)
        #expect(loaded.world.houses[h].foodInventory?.quantity(of: foodKind) == 5)
        #expect(loaded.world.people[0].carriedFruit == nil)
    }

    @Test func visitorFruitIsOneWholeItemAndCanBeStoredAndRetrieved() throws {
        var world = World(seed: 813)
        world.minute = 100
        let index = try #require(world.gatherables.firstIndex { $0.kind == .tree })
        let id = world.gatherables[index].id
        world.gatherables[index].fruitTree = FruitTree(kind: .pear, bearsFruit: true)
        let houseID = world.houses[0].id
        let engine = GameEngine(world: world)
        try engine.beginVisitorGathering(objectID: id, expectedKind: .tree).get()
        #expect(engine.updateVisitorGathering(remainingMilliseconds: 0))
        let items = try engine.visitorGather(objectID: id, expectedKind: .tree).get()
        let fruit = try #require(items.first { $0.foodKind == .pear })
        #expect(fruit.foodPoints == 5)
        #expect(items.count == 11)
        let loaded = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)))
        let before = loaded.world.houses[0].food
        try loaded.visitorDepositHouseStock(houseID: houseID, itemIDs: [fruit.id]).get()
        #expect(loaded.world.houses[0].food == before + 5)
        if case .failure(.invalidQuantity) = loaded.visitorTakeHouseStock(
            houseID: houseID, kind: .food, quantity: 1, foodKind: .pear) {
            // Partial fruit must not be taken.
        } else {
            Issue.record("Partial fruit transfer succeeded")
        }
        try loaded.visitorTakeHouseStock(houseID: houseID, kind: .food, quantity: 5, foodKind: .pear).get()
        #expect(loaded.world.houses[0].food == before)
        #expect(loaded.visitorInventory?.filter { $0.foodKind == .pear }.count == 1)
        #expect(loaded.visitorInventory?.first { $0.foodKind == .pear }?.foodPoints == 5)
    }

    @Test func fruitProjectionSurvivesSnapshotRoundTrip() throws {
        var world = World(seed: 814)
        let index = try #require(world.gatherables.firstIndex { $0.kind == .tree })
        let id = world.gatherables[index].id
        world.gatherables[index].fruitTree = FruitTree(kind: .apple, bearsFruit: true)
        let snapshot = GameEngine(world: world).snapshot
        let restored = try JSONDecoder().decode(WorldSnapshot.self, from: JSONEncoder().encode(snapshot))
        let tree = try #require(restored.gatherables.first { $0.id == id })
        #expect(tree.treeKind == .apple)
        #expect(tree.bearsFruit == true)
    }

    @Test func instructedResidentCollectsFruitAndNormalArrivalDelivers() throws {
        var world = World(seed: 815)
        world.minute = 600
        let index = try #require(world.gatherables.firstIndex { $0.kind == .tree })
        let tree = world.gatherables[index]
        world.gatherables[index].fruitTree = .init(kind: .apple, bearsFruit: true)
        world.people[0].position = tree.position
        world.people[0].job = .init(kind: .wood, buildingID: nil, skill: 10,
                                    divineGathering: .init(cutoff: 700, workStarted: true))
        let home = try #require(world.people[0].homeID)
        let engine = GameEngine(world: world)
        engine.startDivineGatheringUnit(0, now: 600)
        #expect(!engine.world.gatherables.contains { $0.id == tree.id })
        #expect(engine.world.people[0].carriedFruit?.quantity(of: .apple) == 5)
        let h = try #require(engine.world.houses.firstIndex { $0.id == home })
        let before = engine.world.houses[h].food
        engine.world.people[0].position = engine.world.houses[h].position
        engine.arriveHome(0, allowErrand: false)
        #expect(engine.world.houses[h].food == before + 5)
        #expect(engine.world.houses[h].foodInventory?.quantity(of: .apple) == 5)
        #expect(engine.world.people[0].carriedFruit == nil)
    }

    @Test func fruitDeliveryOverflowDoesNotLoseCargo() throws {
        var world = World(seed: 816)
        world.minute = 100
        let home = try #require(world.people[0].homeID)
        let h = try #require(world.houses.firstIndex { $0.id == home })
        world.houses[h].food = Int.max
        world.houses[h].foodInventory = FoodInventory(amounts: [.init(kind: .bread, quantity: Int.max)])
        world.people[0].carriedFruit = FoodInventory(amounts: [.init(kind: .pear, quantity: 5)])
        let engine = GameEngine(world: world)
        #expect(!engine.handleDeathInventory(0))
        #expect(engine.world.people[0].carriedFruit?.quantity(of: .pear) == 5)
        #expect(engine.world.houses[h].food == Int.max)
    }

    @Test func fruitGiftSurvivesTravelReloadAndDeath() throws {
        var world = World(seed: 817)
        world.minute = 100
        let houseID = try #require(world.people[0].homeID)
        let h = try #require(world.houses.firstIndex { $0.id == houseID })
        let fruitID = world.nextID
        world.nextID += 1
        world.visitorInventory = [.init(id: fruitID, kind: .food, foodKind: .apple, foodPoints: 5)]
        world.people[0].position = .init(x: 20, y: 20)
        let engine = GameEngine(world: world)
        try engine.visitorGive(itemID: fruitID, residentID: world.people[0].id).get()
        let loaded = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)))
        let before = loaded.world.houses[h].food
        #expect(loaded.handleDeathInventory(0))
        #expect(loaded.world.houses[h].food == before + 5)
        #expect(loaded.world.houses[h].foodInventory?.quantity(of: .apple) == 5)
        #expect(loaded.world.people[0].carriedVisitorGifts == nil)
    }
}
