/// Rejections of a completed D-538/D-540 visitor gathering interaction.
public enum VisitorGatheringError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, inventoryUnavailable, invalidInventory
    case unsupportedKind, objectUnavailable, invalidObjectState, idExhausted, invalidIDState
    case actionAlreadyActive, actionNotReady, invalidActionDuration, invalidSkillProgress
    case invalidScavengerQuest
}

extension GameEngine {
    public func beginVisitorGathering(objectID: ID, expectedKind: GatherableKind)
        -> Result<Void, VisitorGatheringError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard world.visitorInventory != nil else { return .failure(.inventoryUnavailable) }
        guard world.visitorAction == nil else { return .failure(.actionAlreadyActive) }
        guard expectedKind != .wildAnimal else { return .failure(.unsupportedKind) }
        let matches = world.gatherables.indices.filter { world.gatherables[$0].id == objectID }
        guard !matches.isEmpty else { return .failure(.objectUnavailable) }
        guard matches.count == 1, objectID > 0 else { return .failure(.invalidObjectState) }
        guard world.gatherables[matches[0]].kind.rawValue == expectedKind.rawValue else {
            return .failure(.objectUnavailable)
        }
        world.visitorAction = .gathering(.init(objectID: objectID, kind: expectedKind,
            remainingMilliseconds: Balance.visitorGatheringDurationMilliseconds))
        return .success(())
    }

    @discardableResult
    public func updateVisitorGathering(remainingMilliseconds: Int) -> Bool {
        guard (0...Balance.visitorGatheringDurationMilliseconds).contains(remainingMilliseconds),
              case .gathering(var action) = world.visitorAction else { return false }
        action.remainingMilliseconds = remainingMilliseconds
        world.visitorAction = .gathering(action)
        return true
    }

    public func cancelVisitorGathering() {
        guard case .gathering = world.visitorAction else { return }
        world.visitorAction = nil
        visitorActionRunning = false
    }

    /// Complete an interaction the caller has already timed and confirmed.
    /// Calls and clock advancement must be serialized, as with visitor commerce.
    @discardableResult
    public func visitorGather(objectID: ID, expectedKind: GatherableKind)
        -> Result<[VisitorItem], VisitorGatheringError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let inventory = world.visitorInventory else { return .failure(.inventoryUnavailable) }
        guard case .gathering(let action) = world.visitorAction,
              action.objectID == objectID, action.kind == expectedKind,
              action.remainingMilliseconds == 0 else { return .failure(.actionNotReady) }

        let itemKind: VisitorItemKind
        switch expectedKind {
        case .tree: itemKind = .wood
        case .iron: itemKind = .iron
        case .stone: itemKind = .stone
        case .plant: itemKind = .food
        case .wildAnimal: return .failure(.unsupportedKind)
        }
        let matches = world.gatherables.indices.filter { world.gatherables[$0].id == objectID }
        guard !matches.isEmpty else { return .failure(.objectUnavailable) }
        guard matches.count == 1, objectID > 0 else { return .failure(.invalidObjectState) }
        guard world.gatherables[matches[0]].kind.rawValue == expectedKind.rawValue else {
            return .failure(.objectUnavailable)
        }
        var huntDay = world.scavengerHuntState
        let questIndices: [Int]
        if world.scavengerHuntEnabled == true, !WorldCalendar.isNight(minute: world.minute),
           let day = huntDay, day.day == world.day, day.generationBlockers.isEmpty {
            questIndices = day.quests.indices.filter {
                day.quests[$0].kind == .collect && day.quests[$0].itemKind == itemKind &&
                (day.quests[$0].targetID == nil || day.quests[$0].targetID == objectID) &&
                !day.quests[$0].isCompleted && day.quests[$0].rewardKind == nil
            }
        } else {
            questIndices = []
        }
        guard questIndices.count <= 1 else { return .failure(.invalidScavengerQuest) }
        if let index = questIndices.first, let quest = huntDay?.quests[index] {
            guard quest.id > 0, quest.id < world.nextID,
                  quest.itemKind == itemKind, quest.searchItemID == nil,
                  !quest.rewardGranted, quest.rewardKind == nil, quest.rewardQuantity == nil else {
                return .failure(.invalidScavengerQuest)
            }
        }
        let (bonus, bonusOverflow) = Balance.visitorGatheringYield.multipliedReportingOverflow(
            by: questIndices.isEmpty ? 0 : Balance.scavengerCollectBonusMultiplier)
        let (total, totalOverflow) = Balance.visitorGatheringYield.addingReportingOverflow(bonus)
        let fruitKind = expectedKind == .tree ? world.gatherables[matches[0]].fruitTree?.foodKind : nil
        let (allocated, allocatedOverflow) = total.addingReportingOverflow(fruitKind == nil ? 0 : 1)
        guard !bonusOverflow, !totalOverflow, !allocatedOverflow, world.nextID > 0,
              let count = ID(exactly: allocated),
              world.nextID <= ID.max - count else { return .failure(.idExhausted) }
        let inventoryIDs = inventory.map(\.id)
        guard inventoryIDs.allSatisfy({ $0 > 0 && $0 < world.nextID }),
              Set(inventoryIDs).count == inventoryIDs.count else { return .failure(.invalidInventory) }

        // The global allocator must not reuse live IDs, including carried gifts
        // and events. Removed IDs rely on the world's monotonic nextID invariant.
        var existingIDs = [world.main.id]
        existingIDs += world.people.map(\.id) + world.houses.map(\.id) + world.buildings.map(\.id)
        existingIDs += world.gatherables.map(\.id) + world.cats.map(\.id) + world.mice.map(\.id)
        existingIDs += world.coops.flatMap { $0.animals.map(\.id) + $0.eggs.map(\.id) }
        existingIDs += world.people.flatMap { ($0.carriedVisitorGifts ?? []).map(\.id) }
        existingIDs += world.events.map(\.id) + world.newEvents.map(\.id)
        existingIDs += [world.firstMarketProject?.building.id, world.constructionProject?.building.id,
                        world.deferredConstructionProject?.building.id].compactMap { $0 }
        if let huntDay {
            existingIDs += huntDay.quests.map(\.id) + huntDay.searchItems.map(\.id)
        }
        existingIDs += (world.scavengerHuntPendingRewards ?? []).flatMap { $0.items.map(\.id) }
        guard existingIDs.allSatisfy({ $0 > 0 && $0 < world.nextID }) else {
            return .failure(.invalidIDState)
        }
        guard Set(existingIDs).isDisjoint(with: inventoryIDs) else {
            return .failure(.invalidInventory)
        }

        var progress = world.visitorSkillProgress ?? VisitorSkillProgress()
        let gatheringSkill: Skill?
        switch expectedKind {
        case .tree: gatheringSkill = .woodGathering
        case .iron: gatheringSkill = .ironGathering
        case .stone: gatheringSkill = .stoneGathering
        case .plant, .wildAnimal: gatheringSkill = nil
        }
        if let skill = gatheringSkill,
           !progress.award(skill: skill, items: Balance.visitorGatheringYield,
                           xpPerItem: Balance.visitorGatheringXPPerItem) {
            return .failure(.invalidSkillProgress)
        }
        var items = (0..<Balance.visitorGatheringYield).map {
            VisitorItem(id: world.nextID + ID($0), kind: itemKind,
                        foodKind: expectedKind == .plant ? .vegetables : nil)
        }
        if let fruitKind {
            items.append(VisitorItem(id: world.nextID + ID(total), kind: .food, foodKind: fruitKind,
                                     foodPoints: Balance.fruitFoodPoints))
        }
        let reward = (0..<bonus).map {
            VisitorItem(id: world.nextID + ID(Balance.visitorGatheringYield + $0), kind: itemKind,
                        foodKind: expectedKind == .plant ? .vegetables : nil)
        }
        if let index = questIndices.first {
            huntDay?.quests[index].rewardKind = itemKind
            huntDay?.quests[index].rewardQuantity = bonus
            let questID = huntDay!.quests[index].id
            world.scavengerHuntPendingRewards = (world.scavengerHuntPendingRewards ?? []) +
                [.init(questID: questID, kind: itemKind, quantity: bonus, items: reward)]
        }
        // D-542: visitor gathering does not roll for a chest.
        world.nextID += count
        world.visitorInventory!.append(contentsOf: items)
        if !questIndices.isEmpty { world.scavengerHuntState = huntDay }
        removeGatherable(at: matches[0])
        if gatheringSkill != nil { world.visitorSkillProgress = progress }
        world.visitorAction = nil
        visitorActionRunning = false
        return .success(items)
    }
}
