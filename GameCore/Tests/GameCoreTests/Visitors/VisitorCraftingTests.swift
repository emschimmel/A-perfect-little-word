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
        #expect(action.reservedInputs.count == Balance.craftingInputPerWorker)
        #expect(action.reservedInputs.allSatisfy { $0.kind == inputKind })
        #expect(engine.visitorInventory?.isEmpty == true)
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
        #expect(beforeSave.reservedInputs.count == Balance.craftingInputPerWorker)

        let saved = try JSONEncoder().encode(engine.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
        restored.advance(minutes: 90)
        guard case .crafting(let beforeResume) = restored.world.visitorAction else {
            Issue.record("Reloaded craft action was lost.")
            return
        }
        #expect(beforeResume.elapsedWorkMinutes == 0)

        restored.resumeVisitorAction()
        restored.advance(minutes: 330)
        guard case .crafting(let afterResume) = restored.world.visitorAction else {
            Issue.record("Craft action ended before Stop.")
            return
        }
        #expect(afterResume.elapsedWorkMinutes == 330)
        #expect(afterResume.product == .woodDecoration)
        #expect(afterResume.buildingLevel == Balance.starterLevel)
        #expect(afterResume.castleLevel == Balance.starterLevel)
    }

    @Test func stoppingSettlesPartialInputsAndUsesLevelsCapturedAtStart() throws {
        let (engine, buildingID) = engine(inputCount: Balance.craftingInputPerWorker)
        try start(engine, buildingID: buildingID)
        let expectedRate = try #require(WorkRules.output(
            .craft, effectiveSkill: Balance.minimumWorkSkill,
            buildingLevel: Balance.starterLevel, mainBuildingLevel: Balance.starterLevel))
        let workshopIndex = try #require(engine.world.buildings.firstIndex { $0.id == buildingID })
        engine.world.buildings[workshopIndex].level = 5
        engine.world.mainLevel = 8
        engine.advance(minutes: Balance.visitorCraftingBatchMinutes / 2)

        let output = try engine.stopVisitorCrafting().get()
        #expect(output.count == expectedRate / 2)
        #expect(engine.world.visitorAction == nil)
        #expect(engine.visitorInventory?.filter { $0.kind == .wood }.count ==
                Balance.craftingInputPerWorker / 2)
        #expect(engine.visitorInventory?.filter { $0.kind == .woodDecoration }.count == expectedRate / 2)
    }

    @Test func inputExhaustionStopsAtBatchBoundaryAndSettlesCompletedWork() throws {
        let (engine, buildingID) = engine(inputCount: Balance.craftingInputPerWorker)
        try start(engine, buildingID: buildingID)
        let expectedRate = try #require(WorkRules.output(
            .craft, effectiveSkill: Balance.minimumWorkSkill,
            buildingLevel: Balance.starterLevel, mainBuildingLevel: Balance.starterLevel))

        engine.resumeVisitorAction()
        engine.advance(minutes: Balance.visitorCraftingBatchMinutes)

        #expect(engine.world.visitorAction == nil)
        #expect(engine.visitorInventory?.filter { $0.kind == .wood }.isEmpty == true)
        #expect(engine.visitorInventory?.filter { $0.kind == .woodDecoration }.count == expectedRate)
    }
}
