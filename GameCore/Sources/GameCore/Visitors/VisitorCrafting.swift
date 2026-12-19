import Foundation

public enum VisitorCraftingError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, inventoryUnavailable, actionAlreadyActive
    case workbenchUnavailable, insufficientInput, invalidInventory, invalidAction
    case invalidProductionRate, arithmeticOverflow, idExhausted, invalidSkillProgress
}

extension GameEngine {
    public func resumeVisitorAction() {
        visitorActionRunning = world.visitorAction != nil
    }

    public func suspendVisitorAction() {
        visitorActionRunning = false
    }

    public func startVisitorCrafting(buildingID: ID, product: VisitorCraftingProduct)
        -> Result<Void, VisitorCraftingError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let inventory = world.visitorInventory else { return .failure(.inventoryUnavailable) }
        guard world.visitorAction == nil else { return .failure(.actionAlreadyActive) }
        let matches = world.buildings.indices.filter { world.buildings[$0].id == buildingID }
        guard matches.count == 1, world.buildings[matches[0]].type == product.buildingType,
              (1...Balance.maximumProductionBuildingLevel).contains(world.buildings[matches[0]].level),
              world.mainLevel >= Balance.starterLevel else { return .failure(.workbenchUnavailable) }
        let ids = inventory.map(\.id)
        guard ids.allSatisfy({ $0 > 0 && $0 < world.nextID }), Set(ids).count == ids.count else {
            return .failure(.invalidInventory)
        }
        // D-633: the visitor's skill is fixed for the entire action;
        // later gains affect the next action. Building/castle levels: D-577.
        let visitorSkill = (world.visitorSkillProgress ?? VisitorSkillProgress()).level(product.visitorSkill)
        guard let output = WorkRules.output(.craft, effectiveSkill: visitorSkill,
                buildingLevel: world.buildings[matches[0]].level, mainBuildingLevel: world.mainLevel),
              output > 0 else { return .failure(.invalidProductionRate) }
        let matchingInputIndices = inventory.indices.filter { inventory[$0].kind == product.inputKind }
        guard matchingInputIndices.count >= Balance.craftingInputPerWorker else {
            return .failure(.insufficientInput)
        }
        let reservedIDs = Set(matchingInputIndices.prefix(Balance.craftingInputPerWorker).map { inventory[$0].id })
        let inputs = inventory.filter { reservedIDs.contains($0.id) }
        world.visitorInventory = inventory.filter { !reservedIDs.contains($0.id) }
        var action = VisitorCraftingAction(buildingID: buildingID, product: product,
            buildingLevel: world.buildings[matches[0]].level, castleLevel: world.mainLevel,
            reservedInputs: inputs)
        action.skillLevel = visitorSkill
        world.visitorAction = .crafting(action)
        visitorActionRunning = true
        return .success(())
    }

    @discardableResult
    public func stopVisitorCrafting() -> Result<[VisitorItem], VisitorCraftingError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let inventory = world.visitorInventory else { return .failure(.inventoryUnavailable) }
        guard case .crafting(let action) = world.visitorAction,
              (0..<Balance.visitorCraftingBatchMinutes).contains(action.elapsedWorkMinutes),
              action.producedQuantity >= 0,
              action.reservedInputs.count == 10 ||
                (action.elapsedWorkMinutes == 0 && action.reservedInputs.isEmpty) else {
            return .failure(.invalidAction)
        }
        guard Set(inventory.map(\.id)).count == inventory.count,
              Set(action.reservedInputs.map(\.id)).count == action.reservedInputs.count,
              Set(inventory.map(\.id)).isDisjoint(with: Set(action.reservedInputs.map(\.id))) else {
            return .failure(.invalidInventory)
        }
        guard let rate = WorkRules.output(.craft, effectiveSkill: action.skillLevel ?? Balance.minimumWorkSkill,
                buildingLevel: action.buildingLevel, mainBuildingLevel: action.castleLevel),
              rate > 0 else { return .failure(.invalidProductionRate) }
        let partialProduct = rate.multipliedReportingOverflow(by: action.elapsedWorkMinutes)
        guard !partialProduct.overflow else { return .failure(.arithmeticOverflow) }
        let partialOutput = partialProduct.partialValue / Balance.visitorCraftingBatchMinutes
        let partialInput = Balance.craftingInputPerWorker * action.elapsedWorkMinutes /
            Balance.visitorCraftingBatchMinutes
        let outputCount = action.producedQuantity.addingReportingOverflow(partialOutput)
        guard !outputCount.overflow, let idCount = ID(exactly: outputCount.partialValue),
              idCount >= 0, world.nextID > 0, world.nextID <= ID.max - idCount else {
            return .failure(.idExhausted)
        }
        let returnedInput = Array(action.reservedInputs.dropFirst(partialInput))
        var progress = world.visitorSkillProgress ?? VisitorSkillProgress()
        guard progress.award(skill: action.product.visitorSkill, items: partialOutput,
                             xpPerItem: action.product.minimumSkill) else {
            return .failure(.invalidSkillProgress)
        }
        let output = (0..<outputCount.partialValue).map {
            VisitorItem(id: world.nextID + ID($0), kind: action.product.itemKind)
        }
        world.nextID += idCount
        world.visitorInventory!.append(contentsOf: returnedInput + output)
        world.visitorSkillProgress = progress
        world.visitorAction = nil
        visitorActionRunning = false
        return .success(output)
    }

    func advanceVisitorCraftingMinute() {
        guard visitorActionRunning, case .crafting(var action) = world.visitorAction else { return }
        guard let rate = WorkRules.output(.craft, effectiveSkill: action.skillLevel ?? Balance.minimumWorkSkill,
                buildingLevel: action.buildingLevel, mainBuildingLevel: action.castleLevel),
              action.elapsedWorkMinutes >= 0,
              action.elapsedWorkMinutes < Balance.visitorCraftingBatchMinutes,
              action.producedQuantity >= 0 else {
            world.simulationError = "Invalid saved visitor craft action."
            visitorActionRunning = false
            return
        }
        action.elapsedWorkMinutes += 1
        if action.elapsedWorkMinutes == Balance.visitorCraftingBatchMinutes {
            let total = action.producedQuantity.addingReportingOverflow(rate)
            guard !total.overflow else {
                world.simulationError = "Visitor craft output exceeded the supported quantity."
                visitorActionRunning = false
                return
            }
            var progress = world.visitorSkillProgress ?? VisitorSkillProgress()
            guard progress.award(skill: action.product.visitorSkill, items: rate,
                                 xpPerItem: action.product.minimumSkill) else {
                world.simulationError = "Invalid visitor skill progress."
                visitorActionRunning = false
                return
            }
            world.visitorSkillProgress = progress
            action.producedQuantity = total.partialValue
            action.elapsedWorkMinutes = 0
            action.reservedInputs = []
            guard let inventory = world.visitorInventory else {
                world.simulationError = "Visitor crafting inventory is unavailable."
                visitorActionRunning = false
                return
            }
            let indices = inventory.indices.filter { inventory[$0].kind == action.product.inputKind }
            guard indices.count >= Balance.craftingInputPerWorker else {
                world.visitorAction = .crafting(action)
                if case .failure(let error) = stopVisitorCrafting() {
                    world.simulationError = "Visitor crafting could not settle: \(error)."
                    visitorActionRunning = false
                }
                return
            }
            let selectedIDs = Set(indices.prefix(Balance.craftingInputPerWorker).map { inventory[$0].id })
            action.reservedInputs = inventory.filter { selectedIDs.contains($0.id) }
            world.visitorInventory = inventory.filter { !selectedIDs.contains($0.id) }
        }
        world.visitorAction = .crafting(action)
    }
}
