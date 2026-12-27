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
        if let issue = validateActiveGameAndInventory(world) { return .failure(issue.gatheringError) }
        guard world.visitorAction == nil else { return .failure(.actionAlreadyActive) }
        guard expectedKind != .wildAnimal else { return .failure(.unsupportedKind) }
        let index: Int
        switch validateUniqueExistingID(objectID, in: world.gatherables, label: \.id) {
        case .failure(.missing): return .failure(.objectUnavailable)
        case .failure(.invalid): return .failure(.invalidObjectState)
        case .success(let found): index = found
        }
        guard world.gatherables[index].kind.rawValue == expectedKind.rawValue else {
            return .failure(.objectUnavailable)
        }
        world.visitorAction = .gathering(.init(objectID: objectID, kind: expectedKind,
            remainingMilliseconds: Balance.visitorGatheringDurationMilliseconds))
        world.remoteVisitorGatheringTarget = nil
        return .success(())
    }

    public func beginRemoteVisitorGathering(objectID: ID, expectedKind: GatherableKind,
                                            destinationID: String)
        -> Result<Void, VisitorGatheringError> {
        if let issue = validateActiveGameAndInventory(world) { return .failure(issue.gatheringError) }
        guard world.visitorAction == nil else { return .failure(.actionAlreadyActive) }
        guard expectedKind != .wildAnimal else { return .failure(.unsupportedKind) }
        guard !destinationID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              objectID > 0 else { return .failure(.invalidObjectState) }
        world.visitorAction = .gathering(.init(objectID: objectID, kind: expectedKind,
            remainingMilliseconds: Balance.visitorGatheringDurationMilliseconds))
        world.remoteVisitorGatheringTarget = .init(destinationID: destinationID, objectID: objectID,
                                                    kind: expectedKind)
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
        world.remoteVisitorGatheringTarget = nil
        visitorActionRunning = false
    }

    /// Complete an interaction the caller has already timed and confirmed.
    /// Calls and clock advancement must be serialized, as with visitor commerce.
    @discardableResult
    public func visitorGather(objectID: ID, expectedKind: GatherableKind)
        -> Result<[VisitorItem], VisitorGatheringError> {
        let inventory: [VisitorItem]
        switch requireActiveGameAndInventory(world) {
        case .failure(let issue): return .failure(issue.gatheringError)
        case .success(let value): inventory = value
        }
        guard case .gathering(let action) = world.visitorAction,
              action.objectID == objectID, action.kind == expectedKind,
              action.remainingMilliseconds == 0,
              world.remoteVisitorGatheringTarget == nil else { return .failure(.actionNotReady) }

        let itemKind: VisitorItemKind
        switch expectedKind {
        case .tree: itemKind = .wood
        case .iron: itemKind = .iron
        case .stone: itemKind = .stone
        case .plant: itemKind = .food
        case .wildAnimal: return .failure(.unsupportedKind)
        }
        let objectIndex: Int
        switch validateUniqueExistingID(objectID, in: world.gatherables, label: \.id) {
        case .failure(.missing): return .failure(.objectUnavailable)
        case .failure(.invalid): return .failure(.invalidObjectState)
        case .success(let found): objectIndex = found
        }
        guard world.gatherables[objectIndex].kind.rawValue == expectedKind.rawValue else {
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
        let fruitKind = expectedKind == .tree ? world.gatherables[objectIndex].fruitTree?.foodKind : nil
        let (allocated, allocatedOverflow) = total.addingReportingOverflow(fruitKind == nil ? 0 : 1)
        guard !bonusOverflow, !totalOverflow, !allocatedOverflow,
              let count = reserveVisitorItemIDCount(nextID: world.nextID, count: allocated) else {
            return .failure(.idExhausted)
        }
        guard validateInventoryIDs(inventory, nextID: world.nextID) else {
            return .failure(.invalidInventory)
        }
        if let issue = validateVisitorInventoryIsolation(world: world, inventory: inventory) {
            switch issue {
            case .invalidIDState: return .failure(.invalidIDState)
            case .invalidInventory: return .failure(.invalidInventory)
            }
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
        appendAllocatedVisitorItems(items, allocatedCount: count, to: &world)
        if !questIndices.isEmpty { world.scavengerHuntState = huntDay }
        removeGatherable(at: objectIndex)
        if gatheringSkill != nil { world.visitorSkillProgress = progress }
        world.visitorAction = nil
        world.remoteVisitorGatheringTarget = nil
        visitorActionRunning = false
        return .success(items)
    }
}
