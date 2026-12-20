import Foundation
import Testing
@testable import GameCore

@Suite struct VisitorCraftingTests {
    private func engine(inputCount: Int = 20, inputKind: VisitorItemKind = .wood,
                        buildingType: BuildingType = .woodWorker) -> (GameEngine, ID) {
        let engine = GameEngine(seed: 2468)
        let buildingID = engine.world.nextID
        engine.world.buildings.append(.init(id: buildingID, name: "Workshop",
                                            type: buildingType, position: GridPoint(x: 5, y: 1)))
        engine.world.nextID += 1
        let firstItemID = engine.world.nextID
        engine.world.visitorInventory = (0..<inputCount).map {
            VisitorItem(id: firstItemID + ID($0), kind: inputKind)
        }
        engine.world.nextID += ID(inputCount)
        engine.world.minute = 500
        return (engine, buildingID)
    }

    private func start(_ engine: GameEngine, buildingID: ID,
                       product: VisitorCraftingProduct = .woodDecoration) throws {
        try engine.startVisitorCrafting(buildingID: buildingID, product: product).get()
    }

    @Test(arguments: [
        (VisitorCraftingProduct.woodDecoration, VisitorItemKind.wood, BuildingType.woodWorker),
        (.ironDecoration, .iron, .forge),
        (.stoneDecoration, .stone, .stoneMasonry)
    ])
    func eachWorkbenchReservesItsMatchingInput(product: VisitorCraftingProduct,
                                               inputKind: VisitorItemKind,
                                               buildingType: BuildingType) throws {
        let (engine, buildingID) = engine(inputCount: Balance.craftingInputPerWorker,
                                          inputKind: inputKind, buildingType: buildingType)
        try start(engine, buildingID: buildingID, product: product)
        guard case .crafting(let action) = engine.world.visitorAction else {
            Issue.record("Craft action did not start.")
            return
        }
        #expect(action.product == product)
        #expect(action.durationMinutes == 66)
        #expect(action.reservedInputs.count == 1)
        #expect(action.reservedInputs.allSatisfy { $0.kind == inputKind })
        #expect(engine.visitorInventory?.count == Balance.craftingInputPerWorker - 1)
    }

    @Test(arguments: [
        VisitorCraftingProduct.furniture, .fence, .nails, .shovel, .pencil,
        .pickaxe, .gun, .bricks, .grindingStone
    ])
    func establishedProductsRequireSkillAndSurviveCraftAndStorage(product: VisitorCraftingProduct) throws {
        let (engine, buildingID) = engine(inputCount: 10, inputKind: product.inputKind,
                                           buildingType: product.buildingType)
        var progress = VisitorSkillProgress()
        let skill = try #require(progress.levels.firstIndex { $0.skill == product.visitorSkill })
        progress.levels[skill].level = product.minimumSkill - 1
        engine.world.visitorSkillProgress = progress
        let before = engine.visitorInventory
        if case .failure(let error) = engine.startVisitorCrafting(buildingID: buildingID, product: product) {
            #expect(error == .invalidProductionRate)
        } else {
            Issue.record("Crafting must reject an insufficient skill level.")
        }
        #expect(engine.visitorInventory == before)
        progress.levels[skill].level = product.minimumSkill
        engine.world.visitorSkillProgress = progress
        let quote = try engine.visitorCraftingQuote(buildingID: buildingID, product: product).get()
        try engine.startVisitorCrafting(buildingID: buildingID, product: product).get()
        engine.advance(minutes: quote.durationMinutes / 2)
        let restored = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)))
        restored.resumeVisitorAction()
        restored.advance(minutes: quote.durationMinutes - quote.durationMinutes / 2)
        #expect(restored.world.failure == nil)
        #expect(restored.world.visitorAction == nil)
        let item = try #require(restored.visitorInventory?.first { $0.kind == product.itemKind })
        let houseID = try #require(restored.world.houses.first?.id)
        let beforeStock = try #require(
            restored.snapshot.houses.first { $0.id == houseID }?.visitorHouseStock
        ).quantity(of: product.itemKind)
        try restored.visitorDepositHouseStock(houseID: houseID, itemIDs: [item.id]).get()
        let stock = try #require(restored.snapshot.houses.first { $0.id == houseID }?.visitorHouseStock)
        #expect(stock.quantity(of: product.itemKind) == beforeStock + 1)
        #expect(restored.visitorInventory?.contains { $0.id == item.id } == false)
        let reloaded = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(restored.world)))
        #expect(reloaded.world.failure == nil)
        #expect(reloaded.snapshot.houses.first { $0.id == houseID }?
            .visitorHouseStock?.quantity(of: product.itemKind) == beforeStock + 1)
        try reloaded.visitorTakeHouseStock(houseID: houseID, kind: product.itemKind, quantity: 1).get()
        #expect(reloaded.visitorInventory?.contains { $0.kind == product.itemKind } == true)
    }

    @Test func skilledWoodworkingRequiresAndConsumesNail() throws {
        let (engine, buildingID) = engine(inputCount: 10)
        var progress = VisitorSkillProgress()
        let skill = try #require(progress.levels.firstIndex { $0.skill == .woodWorking })
        progress.levels[skill].level = 20
        engine.world.visitorSkillProgress = progress
        #expect(try engine.visitorCraftingQuote(buildingID: buildingID, product: .furniture).get().requiredNails == 0)
        progress.levels[skill].level = 21
        engine.world.visitorSkillProgress = progress
        let quote = try engine.visitorCraftingQuote(buildingID: buildingID, product: .furniture).get()
        #expect(quote.requiredNails == 1)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let before = try encoder.encode(engine.world)
        if case .failure(let error) = engine.startVisitorCrafting(buildingID: buildingID, product: .furniture) {
            #expect(error == .insufficientInput)
        } else {
            Issue.record("Crafting must reject a missing nail.")
        }
        #expect(try encoder.encode(engine.world) == before)
        let nailID = engine.world.nextID
        engine.world.visitorInventory?.append(.init(id: nailID, kind: .nails))
        engine.world.nextID += 1
        try engine.startVisitorCrafting(buildingID: buildingID, product: .furniture).get()
        guard case .crafting(let action) = engine.world.visitorAction else {
            Issue.record("Craft action did not start.")
            return
        }
        #expect(action.requiresNail == true)
        #expect(action.reservedInputs.filter { $0.kind == .nails }.count == 1)
        #expect(engine.visitorInventory?.contains { $0.kind == .nails } == false)
        let restored = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)))
        restored.resumeVisitorAction()
        restored.advance(minutes: quote.durationMinutes)
        #expect(restored.world.failure == nil)
        #expect(restored.visitorInventory?.filter { $0.kind == .furniture }.count == 1)
        #expect(restored.visitorInventory?.contains { $0.kind == .nails } == false)
    }

    @Test func interruptedNailReservationAndPreviouslySavedActionAreSafe() throws {
        let (engine, buildingID) = engine(inputCount: 10)
        var progress = VisitorSkillProgress()
        let skill = try #require(progress.levels.firstIndex { $0.skill == .woodWorking })
        progress.levels[skill].level = 21
        engine.world.visitorSkillProgress = progress
        let nailID = engine.world.nextID
        engine.world.visitorInventory?.append(.init(id: nailID, kind: .nails))
        engine.world.nextID += 1
        try engine.startVisitorCrafting(buildingID: buildingID, product: .woodDecoration).get()
        #expect(try engine.stopVisitorCrafting().get().isEmpty)
        #expect(engine.visitorInventory?.contains { $0.kind == .nails } == false)

        // A pre-nail-tracking single-item save already reserved only wood.
        let secondNailID = engine.world.nextID
        engine.world.visitorInventory?.append(.init(id: secondNailID, kind: .nails))
        engine.world.nextID += 1
        try engine.startVisitorCrafting(buildingID: buildingID, product: .woodDecoration).get()
        guard case .crafting(var legacy) = engine.world.visitorAction else {
            Issue.record("Craft action did not start.")
            return
        }
        legacy.reservedInputs.removeAll { $0.kind == .nails }
        legacy.requiresNail = nil
        engine.world.visitorAction = .crafting(legacy)
        let restored = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)))
        restored.resumeVisitorAction()
        restored.advance(minutes: try #require(legacy.durationMinutes))
        #expect(restored.world.failure == nil)
        #expect(restored.visitorInventory?.filter { $0.kind == .woodDecoration }.count == 1)
    }

    @Test func craftActionPersistsAndStaysSuspendedUntilWalkResumes() throws {
        let (engine, buildingID) = engine()
        try start(engine, buildingID: buildingID)
        engine.suspendVisitorAction()
        engine.advance(minutes: 120)
        guard case .crafting(let beforeSave) = engine.world.visitorAction else {
            Issue.record("Craft action was not saved.")
            return
        }
        #expect(beforeSave.elapsedWorkMinutes == 0)
        #expect(beforeSave.reservedInputs.count == 1)

        let saved = try JSONEncoder().encode(engine.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
        restored.advance(minutes: 90)
        guard case .crafting(let beforeResume) = restored.world.visitorAction else {
            Issue.record("Reloaded craft action was lost.")
            return
        }
        #expect(beforeResume.elapsedWorkMinutes == 0)

        restored.resumeVisitorAction()
        restored.advance(minutes: 33)
        guard case .crafting(let afterResume) = restored.world.visitorAction else {
            Issue.record("Craft action ended before Stop.")
            return
        }
        #expect(afterResume.elapsedWorkMinutes == 33)
        #expect(afterResume.product == .woodDecoration)
        #expect(afterResume.buildingLevel == Balance.starterLevel)
        #expect(afterResume.castleLevel == Balance.starterLevel)
    }

    @Test func stoppingConsumesReservedInputsWithoutPartialOutput() throws {
        let (engine, buildingID) = engine(inputCount: Balance.craftingInputPerWorker)
        try start(engine, buildingID: buildingID)
        let workshopIndex = try #require(engine.world.buildings.firstIndex { $0.id == buildingID })
        engine.world.buildings[workshopIndex].level = 5
        engine.world.mainLevel = 8
        engine.advance(minutes: 33)

        let output = try engine.stopVisitorCrafting().get()
        #expect(output.isEmpty)
        #expect(engine.world.visitorAction == nil)
        #expect(engine.visitorInventory?.filter { $0.kind == .wood }.count ==
                Balance.craftingInputPerWorker - 1)
        #expect(engine.visitorInventory?.filter { $0.kind == .woodDecoration }.isEmpty == true)
    }

    @Test func completionProducesExactlyOneItemUsingLevelsCapturedAtStart() throws {
        let (engine, buildingID) = engine(inputCount: Balance.craftingInputPerWorker)
        try start(engine, buildingID: buildingID)
        let workshopIndex = try #require(engine.world.buildings.firstIndex { $0.id == buildingID })
        engine.world.buildings[workshopIndex].level = 5
        engine.world.mainLevel = 8
        engine.resumeVisitorAction()
        engine.advance(minutes: 65)
        #expect(engine.world.visitorAction != nil)
        engine.advance(minutes: 1)
        #expect(engine.world.visitorAction == nil)
        #expect(engine.visitorInventory?.filter { $0.kind == .wood }.count == 9)
        #expect(engine.visitorInventory?.filter { $0.kind == .woodDecoration }.count == 1)
    }

    @Test func legacyActionIsSettledWhenWorldIsLoaded() throws {
        let (engine, buildingID) = engine(inputCount: 10)
        let inputs = try #require(engine.world.visitorInventory)
        engine.world.visitorInventory = []
        engine.world.visitorAction = .crafting(.init(
            buildingID: buildingID, product: .woodDecoration,
            buildingLevel: 1, castleLevel: 1, elapsedWorkMinutes: 330,
            reservedInputs: inputs))
        let data = try JSONEncoder().encode(engine.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: data))
        #expect(restored.world.visitorAction == nil)
        #expect(restored.visitorInventory?.filter { $0.kind == .wood }.count == 5)
        #expect(restored.visitorInventory?.filter { $0.kind == .woodDecoration }.count == 5)
    }
}
