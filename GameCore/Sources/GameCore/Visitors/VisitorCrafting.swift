import Foundation

public enum VisitorCraftingError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, inventoryUnavailable, actionAlreadyActive
    case workbenchUnavailable, insufficientInput, invalidInventory, invalidAction
    case invalidProductionRate, arithmeticOverflow, idExhausted, invalidSkillProgress
}

public struct VisitorCraftingQuote: Equatable, Sendable {
    public let durationMinutes: Int
    public let requiredInput: Int
    public let requiredNails: Int
}

extension GameEngine {
    func singleItemCraftQuote(product: VisitorCraftingProduct, skill: Int,
                              buildingLevel: Int, castleLevel: Int) -> VisitorCraftingQuote? {
        guard skill >= product.minimumSkill,
              let rate = WorkRules.output(.craft, effectiveSkill: skill,
                                          buildingLevel: buildingLevel,
                                          mainBuildingLevel: castleLevel),
              rate > 0 else { return nil }
        let period = Balance.visitorCraftingBatchMinutes
        let duration = (period - 1) / rate + 1
        let input = (Balance.craftingInputPerWorker * duration + period - 1) / period
        let nails = product.inputKind == .wood && skill > Balance.woodworkingNailThreshold ? 1 : 0
        return .init(durationMinutes: duration, requiredInput: input, requiredNails: nails)
    }

    func validSingleItemCraft(_ action: VisitorCraftingAction,
                              inventory: [VisitorItem],
                              allowCompleted: Bool = false) -> Bool {
        guard let skill = action.skillLevel,
              let quote = singleItemCraftQuote(product: action.product, skill: skill,
                                               buildingLevel: action.buildingLevel,
                                               castleLevel: action.castleLevel),
              action.durationMinutes == quote.durationMinutes,
              action.producedQuantity == 0,
              world.nextID > 0 else { return false }
        let elapsedIsValid = allowCompleted
            ? (0...quote.durationMinutes).contains(action.elapsedWorkMinutes)
            : (0..<quote.durationMinutes).contains(action.elapsedWorkMinutes)
        guard elapsedIsValid else { return false }
        let requiredNails: Int
        if let requiresNail = action.requiresNail {
            guard requiresNail == (quote.requiredNails > 0) else { return false }
            requiredNails = quote.requiredNails
        } else {
            requiredNails = 0
        }
        guard action.reservedInputs.count == quote.requiredInput + requiredNails,
              action.reservedInputs.filter({ $0.kind == action.product.inputKind }).count == quote.requiredInput,
              action.reservedInputs.filter({ $0.kind == .nails }).count == requiredNails else { return false }
        return validateInventoryIDs(inventory + action.reservedInputs, nextID: world.nextID)
    }

    public func visitorCraftingQuote(buildingID: ID, product: VisitorCraftingProduct)
        -> Result<VisitorCraftingQuote, VisitorCraftingError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        let matches = world.buildings.filter { $0.id == buildingID }
        guard matches.count == 1, matches[0].type == product.buildingType,
              (1...Balance.maximumProductionBuildingLevel).contains(matches[0].level),
              world.mainLevel >= Balance.starterLevel else { return .failure(.workbenchUnavailable) }
        let skill = (world.visitorSkillProgress ?? VisitorSkillProgress()).level(product.visitorSkill)
        guard let quote = singleItemCraftQuote(product: product, skill: skill,
                                               buildingLevel: matches[0].level,
                                               castleLevel: world.mainLevel) else {
            return .failure(.invalidProductionRate)
        }
        return .success(quote)
    }

    public func remoteVisitorCraftingQuote(product: VisitorCraftingProduct,
                                           buildingLevel: Int, castleLevel: Int)
        -> Result<VisitorCraftingQuote, VisitorCraftingError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard (1...Balance.maximumProductionBuildingLevel).contains(buildingLevel),
              castleLevel >= Balance.starterLevel else { return .failure(.workbenchUnavailable) }
        let skill = (world.visitorSkillProgress ?? VisitorSkillProgress()).level(product.visitorSkill)
        guard let quote = singleItemCraftQuote(product: product, skill: skill,
                                               buildingLevel: buildingLevel,
                                               castleLevel: castleLevel) else {
            return .failure(.invalidProductionRate)
        }
        return .success(quote)
    }

    func settleLegacyVisitorCraftingOnLoad() {
        guard case .crafting(let action) = world.visitorAction,
              action.durationMinutes == nil else { return }
        if case .failure(let error) = stopVisitorCrafting() {
            world.simulationError = "Cannot settle legacy visitor crafting: \(error)."
        }
    }

    public func resumeVisitorAction() {
        visitorActionRunning = world.visitorAction != nil
    }

    public func suspendVisitorAction() {
        visitorActionRunning = false
    }

    public func startVisitorCrafting(buildingID: ID, product: VisitorCraftingProduct)
        -> Result<Void, VisitorCraftingError> {
        let inventory: [VisitorItem]
        switch requireActiveGameAndInventory(world) {
        case .failure(let issue): return .failure(issue.craftingError)
        case .success(let value): inventory = value
        }
        guard world.visitorAction == nil, world.remoteVisitorCraftingTarget == nil else {
            return .failure(.actionAlreadyActive)
        }
        let quote: VisitorCraftingQuote
        switch visitorCraftingQuote(buildingID: buildingID, product: product) {
        case .success(let value): quote = value
        case .failure(let error): return .failure(error)
        }
        guard let building = world.buildings.first(where: { $0.id == buildingID }) else {
            return .failure(.workbenchUnavailable)
        }
        guard validateInventoryIDs(inventory, nextID: world.nextID) else {
            return .failure(.invalidInventory)
        }
        // D-633: the visitor's skill is fixed for the entire action;
        // later gains affect the next action. Building/castle levels: D-577.
        let visitorSkill = (world.visitorSkillProgress ?? VisitorSkillProgress()).level(product.visitorSkill)
        let matchingInputIndices = inventory.indices.filter { inventory[$0].kind == product.inputKind }
        guard matchingInputIndices.count >= quote.requiredInput else {
            return .failure(.insufficientInput)
        }
        let nailIndices = inventory.indices.filter { inventory[$0].kind == .nails }
        guard nailIndices.count >= quote.requiredNails else { return .failure(.insufficientInput) }
        let reservedIDs = Set((matchingInputIndices.prefix(quote.requiredInput) +
                               nailIndices.prefix(quote.requiredNails)).map { inventory[$0].id })
        let inputs = inventory.filter { reservedIDs.contains($0.id) }
        world.visitorInventory = inventory.filter { !reservedIDs.contains($0.id) }
        var action = VisitorCraftingAction(buildingID: buildingID, product: product,
            buildingLevel: building.level, castleLevel: world.mainLevel,
            reservedInputs: inputs)
        action.skillLevel = visitorSkill
        action.durationMinutes = quote.durationMinutes
        action.requiresNail = quote.requiredNails > 0
        world.visitorAction = .crafting(action)
        visitorActionRunning = true
        return .success(())
    }

    public func startRemoteVisitorCrafting(destinationID: String, visitorID: String,
                                           requestID: UUID, buildingID: ID,
                                           product: VisitorCraftingProduct,
                                           buildingLevel: Int, castleLevel: Int)
        -> Result<Void, VisitorCraftingError> {
        let inventory: [VisitorItem]
        switch requireActiveGameAndInventory(world) {
        case .failure(let issue): return .failure(issue.craftingError)
        case .success(let value): inventory = value
        }
        guard world.visitorAction == nil, world.remoteVisitorCraftingTarget == nil else {
            return .failure(.actionAlreadyActive)
        }
        let target = RemoteVisitorCraftingTarget(destinationID: destinationID,
                                                 requestID: requestID, visitorID: visitorID)
        guard buildingID > 0, target.isValid else {
            return .failure(.workbenchUnavailable)
        }
        let quote: VisitorCraftingQuote
        switch remoteVisitorCraftingQuote(product: product, buildingLevel: buildingLevel,
                                          castleLevel: castleLevel) {
        case .success(let value): quote = value
        case .failure(let error): return .failure(error)
        }
        guard validateInventoryIDs(inventory, nextID: world.nextID) else {
            return .failure(.invalidInventory)
        }
        let skill = (world.visitorSkillProgress ?? VisitorSkillProgress()).level(product.visitorSkill)
        let matchingInputIndices = inventory.indices.filter { inventory[$0].kind == product.inputKind }
        let nailIndices = inventory.indices.filter { inventory[$0].kind == .nails }
        guard matchingInputIndices.count >= quote.requiredInput,
              nailIndices.count >= quote.requiredNails else { return .failure(.insufficientInput) }
        let reservedIDs = Set((matchingInputIndices.prefix(quote.requiredInput) +
                               nailIndices.prefix(quote.requiredNails)).map { inventory[$0].id })
        let inputs = inventory.filter { reservedIDs.contains($0.id) }
        world.visitorInventory = inventory.filter { !reservedIDs.contains($0.id) }
        var action = VisitorCraftingAction(buildingID: buildingID, product: product,
            buildingLevel: buildingLevel, castleLevel: castleLevel, reservedInputs: inputs)
        action.skillLevel = skill
        action.durationMinutes = quote.durationMinutes
        action.requiresNail = quote.requiredNails > 0
        world.visitorAction = .crafting(action)
        world.remoteVisitorCraftingTarget = target
        visitorActionRunning = true
        return .success(())
    }

    @discardableResult
    public func stopVisitorCrafting() -> Result<[VisitorItem], VisitorCraftingError> {
        let inventory: [VisitorItem]
        switch requireActiveGameAndInventory(world) {
        case .failure(let issue): return .failure(issue.craftingError)
        case .success(let value): inventory = value
        }
        if case .crafting(let action) = world.visitorAction, action.durationMinutes != nil {
            guard validSingleItemCraft(action, inventory: inventory) else {
                return .failure(.invalidAction)
            }
            world.visitorAction = nil
            world.remoteVisitorCraftingTarget = nil
            visitorActionRunning = false
            return .success([])
        }
        guard case .crafting(let action) = world.visitorAction,
              (0..<Balance.visitorCraftingBatchMinutes).contains(action.elapsedWorkMinutes),
              action.producedQuantity >= 0,
              action.reservedInputs.count == 10 ||
                (action.elapsedWorkMinutes == 0 && action.reservedInputs.isEmpty) else {
            return .failure(.invalidAction)
        }
        let allItems = inventory + action.reservedInputs
        guard world.nextID > 0,
              validateInventoryIDs(allItems, nextID: world.nextID),
              action.reservedInputs.allSatisfy({ $0.kind == action.product.inputKind }) else {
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
        guard !outputCount.overflow,
              let idCount = reserveVisitorItemIDCount(nextID: world.nextID, count: outputCount.partialValue) else {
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
        appendAllocatedVisitorItems(returnedInput + output, allocatedCount: idCount, to: &world)
        world.visitorSkillProgress = progress
        world.visitorAction = nil
        visitorActionRunning = false
        return .success(output)
    }

    func advanceVisitorCraftingMinute() {
        guard visitorActionRunning, case .crafting(var action) = world.visitorAction else { return }
        if let duration = action.durationMinutes {
            if world.remoteVisitorCraftingTarget != nil && action.elapsedWorkMinutes == duration {
                visitorActionRunning = false
                return
            }
            guard var inventory = world.visitorInventory,
                  validSingleItemCraft(action, inventory: inventory),
                  world.nextID < ID.max else {
                world.simulationError = "Invalid saved single-item visitor craft action."
                visitorActionRunning = false
                return
            }
            action.elapsedWorkMinutes += 1
            if action.elapsedWorkMinutes == duration {
                if let target = world.remoteVisitorCraftingTarget {
                    world.visitorAction = .crafting(action)
                    visitorActionRunning = false
                    if let requestID = target.requestID, let visitorID = target.visitorID,
                       let skillLevel = action.skillLevel {
                        let acquisition = RemoteVisitorAcquisition.crafting(
                            buildingID: action.buildingID, product: action.product,
                            skillLevel: skillLevel, buildingLevel: action.buildingLevel,
                            castleLevel: action.castleLevel, inputs: action.reservedInputs)
                        if case .failure(let error) = queueRemoteVisitorAcquisition(
                            requestID: requestID, visitorID: visitorID,
                            destinationID: target.destinationID, acquisition: acquisition
                        ) {
                            world.simulationError = "Cannot queue completed remote visitor craft: \(error)"
                        }
                    } else if target.requestID != nil || target.visitorID != nil {
                        world.simulationError = "Invalid saved remote visitor craft transfer."
                    }
                    return
                }
                var progress = world.visitorSkillProgress ?? VisitorSkillProgress()
                guard progress.award(skill: action.product.visitorSkill, items: 1,
                                     xpPerItem: action.product.minimumSkill) else {
                    world.simulationError = "Invalid visitor skill progress."
                    visitorActionRunning = false
                    return
                }
                inventory.append(VisitorItem(id: world.nextID, kind: action.product.itemKind,
                                             craftedSubtype: action.product.craftedSubtype))
                world.nextID += 1
                world.visitorInventory = inventory
                world.visitorSkillProgress = progress
                world.visitorAction = nil
                visitorActionRunning = false
            } else {
                world.visitorAction = .crafting(action)
            }
            return
        }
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

    func craftForRemoteVisitor(buildingID: ID, product: VisitorCraftingProduct, skillLevel: Int,
                               buildingLevel: Int, castleLevel: Int, inputs: [VisitorItem])
        -> Result<[VisitorItem], VisitorCommerceError> {
        let matches = world.buildings.filter { $0.id == buildingID }
        guard matches.count == 1, matches[0].type == product.buildingType else {
            return .failure(.offerUnavailable)
        }
        // D-577: use the levels captured at the start, even after an upgrade.
        guard let quote = singleItemCraftQuote(product: product, skill: skillLevel,
                                               buildingLevel: buildingLevel,
                                               castleLevel: castleLevel),
              remoteVisitorItemsAreValid(inputs),
              inputs.count == quote.requiredInput + quote.requiredNails,
              inputs.filter({ $0.kind == product.inputKind }).count == quote.requiredInput,
              inputs.filter({ $0.kind == .nails }).count == quote.requiredNails else {
            return .failure(.invalidOffer)
        }
        guard let reservedCount = reserveVisitorItemIDCount(nextID: world.nextID, count: 1) else {
            return .failure(.arithmeticOverflow)
        }
        let output = VisitorItem(id: world.nextID, kind: product.itemKind,
                                 craftedSubtype: product.craftedSubtype)
        world.nextID += reservedCount
        return .success([output])
    }
}
