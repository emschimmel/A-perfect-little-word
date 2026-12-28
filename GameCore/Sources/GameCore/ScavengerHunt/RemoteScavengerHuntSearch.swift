import Foundation

public enum RemoteScavengerHuntAction: Codable, Equatable, Sendable {
    case schoolBell
    case animal
    case call
    case farmAnimal(FarmType, Int)

    fileprivate var questKey: String {
        switch self {
        case .schoolBell: "schoolBell"
        case .animal: "animal"
        case .call: "call"
        case .farmAnimal(let type, let index): "farmAnimal:\(type.rawValue):\(index)"
        }
    }

    fileprivate var isValid: Bool {
        switch self {
        case .schoolBell, .animal, .call: true
        case .farmAnimal(let type, let index):
            type.buildingType == .farmAnimals && (0..<3).contains(index)
        }
    }
}

public struct RemoteScavengerHuntSearchRequest: Codable, Equatable, Sendable {
    public let requestID: UUID
    public let sourceID: String
    public let destinationID: String
    public let searchItemID: ID
    public let visitorSkillLevels: [SkillLevel]
    public let action: RemoteScavengerHuntAction?

    public var isValid: Bool {
        !sourceID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            !destinationID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            sourceID != destinationID && searchItemID > 0 && (action?.isValid ?? true) &&
            visitorSkillLevels.count == VisitorSkillProgress.skills.count &&
            Set(visitorSkillLevels.map(\.skill)).count == visitorSkillLevels.count &&
            Set(visitorSkillLevels.map(\.skill)) == Set(VisitorSkillProgress.skills) &&
            visitorSkillLevels.allSatisfy {
                (Balance.minimumWorkSkill...Balance.maximumWorkSkill).contains($0.level)
            }
    }

    public init(requestID: UUID, sourceID: String, destinationID: String,
                searchItemID: ID, visitorSkillLevels: [SkillLevel],
                action: RemoteScavengerHuntAction? = nil) {
        self.requestID = requestID
        self.sourceID = sourceID
        self.destinationID = destinationID
        self.searchItemID = searchItemID
        self.visitorSkillLevels = visitorSkillLevels
        self.action = action
    }
}

public enum RemoteScavengerHuntSearchOutcome: Codable, Equatable, Sendable {
    case rewarded(questID: ID, kind: VisitorItemKind, quantity: Int, items: [VisitorItem])
    case unavailable
    case completed
}

public struct RemoteScavengerHuntSearchReply: Codable, Equatable, Sendable {
    public let requestID: UUID
    public let sourceID: String
    public let destinationID: String
    public let searchItemID: ID
    public let outcome: RemoteScavengerHuntSearchOutcome

    public var isValid: Bool {
        guard !sourceID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !destinationID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              sourceID != destinationID, searchItemID > 0 else { return false }
        guard case let .rewarded(questID, kind, quantity, items) = outcome else { return true }
        return questID > 0 && kind != .wool && quantity > 0 && items.count == quantity &&
            items.allSatisfy { $0.kind == kind } &&
            remoteVisitorItemsAreValid(items)
    }
}

struct ReceivedRemoteScavengerHuntSearch: Codable, Equatable, Sendable {
    let sourceID: String
    let request: RemoteScavengerHuntSearchRequest
    let reply: RemoteScavengerHuntSearchReply
    var isSettled = false
}

public struct RemoteScavengerHuntSearchSettlement: Codable, Equatable, Sendable {
    public enum Origin: String, Codable, Equatable, Sendable {
        case residentInstruction
        case visitorDelivery
    }

    public let requestID: UUID
    public let sourceID: String
    public let destinationID: String
    public let searchItemID: ID
    public let questID: ID
    public var origin: Origin? = nil

    public var isValid: Bool {
        !sourceID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            !destinationID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            sourceID != destinationID && searchItemID > 0 && questID > 0
    }
}

struct PendingRemoteScavengerHuntSearchSettlement: Codable, Equatable, Sendable {
    let localRewardQuestID: ID
    let settlement: RemoteScavengerHuntSearchSettlement
    var isReadyForDelivery = false
}

public enum RemoteScavengerHuntSearchError: Error, Equatable, Sendable {
    case invalidRequest
    case requestConflict
    case gameOver
    case simulationFailed
    case inventoryUnavailable
    case idExhausted
}

extension GameEngine {
    public func queueRemoteScavengerHuntSearch(
        requestID: UUID, sourceID: String, destinationID: String, searchItemID: ID,
        action: RemoteScavengerHuntAction? = nil
    ) -> Result<RemoteScavengerHuntSearchRequest, RemoteScavengerHuntSearchError> {
        guard !sourceID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !destinationID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              sourceID != destinationID, searchItemID > 0 else {
            return .failure(.invalidRequest)
        }
        let progress = world.visitorSkillProgress ?? VisitorSkillProgress()
        let request = RemoteScavengerHuntSearchRequest(
            requestID: requestID, sourceID: sourceID, destinationID: destinationID,
            searchItemID: searchItemID, visitorSkillLevels: progress.levels, action: action
        )
        guard request.isValid else { return .failure(.invalidRequest) }
        let pending = (world.pendingRemoteScavengerHuntSearches ?? []).filter {
            $0.requestID == requestID
        }
        guard pending.count <= 1 else { return .failure(.requestConflict) }
        if let existing = pending.first {
            return existing == request ? .success(existing) : .failure(.requestConflict)
        }
        guard !(world.completedRemoteScavengerHuntSearches ?? []).contains(where: {
            $0.requestID == requestID
        }), !(world.receivedRemoteScavengerHuntSearches ?? []).contains(where: {
            $0.reply.requestID == requestID
        }), !(world.pendingRemoteScavengerHuntSearches ?? []).contains(where: {
            $0.destinationID == destinationID && $0.searchItemID == searchItemID && $0.action == action
        }), action != nil || !(world.completedRemoteScavengerHuntSearches ?? []).contains(where: {
            guard $0.destinationID == destinationID, $0.searchItemID == searchItemID,
                  case .rewarded = $0.outcome else { return false }
            return true
        }) else { return .failure(.requestConflict) }
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard world.visitorInventory != nil else { return .failure(.inventoryUnavailable) }
        world.pendingRemoteScavengerHuntSearches =
            (world.pendingRemoteScavengerHuntSearches ?? []) + [request]
        return .success(request)
    }

    public var pendingRemoteScavengerHuntSearches: [RemoteScavengerHuntSearchRequest] {
        world.pendingRemoteScavengerHuntSearches ?? []
    }

    public func cancelRemoteScavengerHuntSearch(
        requestID: UUID
    ) -> Result<Void, RemoteScavengerHuntSearchError> {
        let matches = (world.pendingRemoteScavengerHuntSearches ?? []).filter {
            $0.requestID == requestID
        }
        guard matches.count == 1 else { return .failure(.invalidRequest) }
        world.pendingRemoteScavengerHuntSearches?.removeAll { $0.requestID == requestID }
        return .success(())
    }

    public func applyRemoteScavengerHuntSearch(
        _ request: RemoteScavengerHuntSearchRequest,
        sourceID: String
    ) -> Result<RemoteScavengerHuntSearchReply, RemoteScavengerHuntSearchError> {
        guard request.isValid, request.sourceID == sourceID,
              request.destinationID != sourceID else { return .failure(.invalidRequest) }
        let prior = (world.receivedRemoteScavengerHuntSearches ?? []).filter {
            $0.sourceID == sourceID && $0.reply.requestID == request.requestID
        }
        guard prior.count <= 1 else { return .failure(.requestConflict) }
        if let record = prior.first {
            return record.request == request ? .success(record.reply) : .failure(.requestConflict)
        }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        if world.gameOver {
            let reply = RemoteScavengerHuntSearchReply(
                requestID: request.requestID, sourceID: request.sourceID,
                destinationID: request.destinationID, searchItemID: request.searchItemID,
                outcome: .unavailable
            )
            world.receivedRemoteScavengerHuntSearches = (world.receivedRemoteScavengerHuntSearches ?? []) +
                [.init(sourceID: sourceID, request: request, reply: reply)]
            return .success(reply)
        }

        let staged = GameEngine(world: world)
        staged.world = world
        if staged.world.visitorInventory == nil {
            staged.world.visitorInventory = []
        }
        var visitorProgress = VisitorSkillProgress()
        visitorProgress.levels = request.visitorSkillLevels
        staged.world.visitorSkillProgress = visitorProgress
        let pendingBefore = world.scavengerHuntPendingRewards ?? []
        let outcome: RemoteScavengerHuntSearchOutcome
        let result: Result<(ID, VisitorItemKind, Int)?, ScavengerHuntSearchCompletionError>
        if let action = request.action {
            let actionResult: Result<ScavengerHuntActionReward?, ScavengerHuntSearchCompletionError>
            switch action {
            case .schoolBell:
                actionResult = staged.completeScavengerSchoolBell(schoolID: request.searchItemID)
            case .animal:
                actionResult = staged.completeScavengerAnimal(animalID: request.searchItemID)
            case .call:
                actionResult = staged.completeScavengerCall(residentID: request.searchItemID)
            case .farmAnimal(let type, let index):
                actionResult = staged.completeScavengerFarmAnimal(
                    buildingID: request.searchItemID, farmType: type, index: index)
            }
            result = actionResult.map { $0.map { ($0.questID, $0.kind, $0.quantity) } }
        } else {
            result = staged.completeScavengerHuntSearchItem(id: request.searchItemID)
                .map { ($0.questID, $0.kind, $0.quantity) }
        }
        switch result {
        case .success(let reward?):
            let pendingAfter = staged.world.scavengerHuntPendingRewards ?? []
            guard pendingAfter.count == pendingBefore.count + 1,
                  Array(pendingAfter.prefix(pendingBefore.count)) == pendingBefore,
                  let earned = pendingAfter.last, earned.questID == reward.0,
                  earned.kind == reward.1, earned.quantity == reward.2 else {
                return .failure(.requestConflict)
            }
            staged.world.scavengerHuntPendingRewards = pendingBefore
            outcome = .rewarded(questID: reward.0, kind: reward.1,
                                quantity: reward.2, items: earned.items)
        case .success(nil):
            guard request.action != nil else { return .failure(.requestConflict) }
            outcome = .completed
        case .failure(.gameOver):
            return .failure(.gameOver)
        case .failure(.simulationFailed):
            return .failure(.simulationFailed)
        case .failure(.inventoryUnavailable), .failure(.invalidInventory):
            return .failure(.inventoryUnavailable)
        case .failure(.idExhausted):
            return .failure(.idExhausted)
        case .failure(.generationUnavailable), .failure(.disabled), .failure(.notDaylight),
             .failure(.itemUnavailable), .failure(.invalidQuestState),
             .failure(.placementProofUnavailable):
            outcome = .unavailable
        case .failure(.invalidReward):
            return .failure(.inventoryUnavailable)
        }

        staged.world.visitorSkillProgress = world.visitorSkillProgress
        staged.world.visitorInventory = world.visitorInventory
        let reply = RemoteScavengerHuntSearchReply(
            requestID: request.requestID, sourceID: request.sourceID,
            destinationID: request.destinationID, searchItemID: request.searchItemID,
            outcome: outcome
        )
        guard reply.isValid else { return .failure(.requestConflict) }
        staged.world.receivedRemoteScavengerHuntSearches =
            (staged.world.receivedRemoteScavengerHuntSearches ?? []) +
            [.init(sourceID: sourceID, request: request, reply: reply)]
        world = staged.world
        return .success(reply)
    }

    public func receiveRemoteScavengerHuntSearchReply(
        _ reply: RemoteScavengerHuntSearchReply,
        sourceID: String
    ) -> Result<Void, RemoteScavengerHuntSearchError> {
        guard reply.isValid, reply.destinationID == sourceID else {
            return .failure(.invalidRequest)
        }
        let completed = (world.completedRemoteScavengerHuntSearches ?? []).filter {
            $0.requestID == reply.requestID
        }
        guard completed.count <= 1 else { return .failure(.requestConflict) }
        if let existing = completed.first {
            return existing == reply ? .success(()) : .failure(.requestConflict)
        }
        guard let request = (world.pendingRemoteScavengerHuntSearches ?? []).first(where: {
            $0.requestID == reply.requestID
        }), request.destinationID == sourceID, request.sourceID == reply.sourceID,
        request.searchItemID == reply.searchItemID else {
            return .failure(.invalidRequest)
        }
        if case .completed = reply.outcome, request.action == nil {
            return .failure(.invalidRequest)
        }
        if case let .rewarded(destinationQuestID, kind, quantity, targetItems) = reply.outcome {
            guard let itemCount = ID(exactly: quantity) else {
                return .failure(.inventoryUnavailable)
            }
            let (allocatedCount, allocationOverflow) = itemCount.addingReportingOverflow(1)
            guard let inventory = world.visitorInventory,
                  scavengerAllocatorIsValid(),
                  Set(inventory.map(\.id)).count == inventory.count,
                  Set(inventory.map(\.id)).isDisjoint(
                    with: (world.scavengerHuntPendingRewards ?? []).flatMap { $0.items.map(\.id) }
                  ),
                  targetItems.count == quantity, targetItems.allSatisfy({ $0.kind == kind }),
                  !allocationOverflow, world.nextID > 0,
                  world.nextID <= ID.max - allocatedCount else {
                return .failure(.inventoryUnavailable)
            }
            let localQuestID = world.nextID
            let items = targetItems.enumerated().map { index, item in
                VisitorItem(id: localQuestID + 1 + ID(index), kind: item.kind,
                            foodKind: item.foodKind, foodPoints: item.foodPoints,
                            craftedSubtype: item.craftedSubtype)
            }
            world.scavengerHuntPendingRewards = (world.scavengerHuntPendingRewards ?? []) +
                [.init(questID: localQuestID, kind: kind, quantity: quantity, items: items)]
            world.pendingRemoteScavengerHuntSearchSettlements =
                (world.pendingRemoteScavengerHuntSearchSettlements ?? []) + [
                    .init(
                        localRewardQuestID: localQuestID,
                        settlement: .init(
                            requestID: reply.requestID, sourceID: reply.sourceID,
                            destinationID: reply.destinationID, searchItemID: reply.searchItemID,
                            questID: destinationQuestID
                        )
                    )
                ]
            world.nextID += allocatedCount
        }
        world.pendingRemoteScavengerHuntSearches?.removeAll { $0.requestID == reply.requestID }
        world.completedRemoteScavengerHuntSearches =
            (world.completedRemoteScavengerHuntSearches ?? []) + [reply]
        return .success(())
    }

    public var pendingRemoteScavengerHuntSearchSettlements: [RemoteScavengerHuntSearchSettlement] {
        (world.pendingRemoteScavengerHuntSearchSettlements ?? [])
            .filter(\.isReadyForDelivery)
            .map(\.settlement)
    }

    public func settleRemoteScavengerHuntSearch(
        _ settlement: RemoteScavengerHuntSearchSettlement,
        sourceID: String
    ) -> Result<Void, RemoteScavengerHuntSearchError> {
        guard settlement.isValid, settlement.sourceID == sourceID,
              settlement.destinationID != sourceID else { return .failure(.invalidRequest) }
        if settlement.origin == .residentInstruction {
            return settleRemoteResidentInstructionReward(settlement, sourceID: sourceID)
        }
        if settlement.origin == .visitorDelivery {
            return settleRemoteVisitorDeliveryReward(settlement, sourceID: sourceID)
        }
        var receipts = world.receivedRemoteScavengerHuntSearches ?? []
        let matches = receipts.indices.filter {
            let record = receipts[$0]
            return record.sourceID == sourceID && record.reply.requestID == settlement.requestID
        }
        guard matches.count == 1, let index = matches.first else {
            return .failure(.requestConflict)
        }
        var receipt = receipts[index]
        guard receipt.request.searchItemID == settlement.searchItemID,
              receipt.request.destinationID == settlement.destinationID,
              case let .rewarded(questID, kind, quantity, _) = receipt.reply.outcome,
              questID == settlement.questID else { return .failure(.requestConflict) }
        if receipt.isSettled { return .success(()) }
        if var hunt = world.scavengerHuntState,
           let questIndex = hunt.quests.firstIndex(where: { $0.id == settlement.questID }) {
            let quest = hunt.quests[questIndex]
            let targetMatches = receipt.request.action.map {
                quest.kind == .doAction && quest.targetID == settlement.searchItemID &&
                    quest.targetKey == $0.questKey && quest.itemKind == nil
            } ?? (quest.searchItemID == settlement.searchItemID)
            guard targetMatches,
                  hunt.quests[questIndex].rewardKind == kind,
                  hunt.quests[questIndex].rewardQuantity == quantity else {
                return .failure(.requestConflict)
            }
            hunt.quests[questIndex].isCompleted = true
            hunt.quests[questIndex].rewardGranted = true
            world.scavengerHuntState = hunt
        }
        receipt.isSettled = true
        receipts[index] = receipt
        world.receivedRemoteScavengerHuntSearches = receipts
        return .success(())
    }

    public func acknowledgeRemoteScavengerHuntSearchSettlement(
        requestID: UUID,
        questID: ID,
        destinationID: String
    ) -> Result<Void, RemoteScavengerHuntSearchError> {
        let matches = (world.pendingRemoteScavengerHuntSearchSettlements ?? []).indices.filter {
            world.pendingRemoteScavengerHuntSearchSettlements?[$0].settlement.requestID == requestID &&
                world.pendingRemoteScavengerHuntSearchSettlements?[$0].settlement.questID == questID
        }
        guard matches.count <= 1 else { return .failure(.requestConflict) }
        if let index = matches.first {
            guard world.pendingRemoteScavengerHuntSearchSettlements?[index].isReadyForDelivery == true,
                  world.pendingRemoteScavengerHuntSearchSettlements?[index].settlement.destinationID == destinationID
            else { return .failure(.invalidRequest) }
            world.pendingRemoteScavengerHuntSearchSettlements?.remove(at: index)
            return .success(())
        }
        guard (world.completedRemoteScavengerHuntSearches ?? []).contains(where: {
            $0.requestID == requestID && $0.destinationID == destinationID
        }) || (world.completedRemoteResidentInstructions ?? []).contains(where: {
            $0.requestID == requestID && $0.destinationID == destinationID
        }) || (world.receivedVisitorDeliveries ?? []).contains(where: {
            $0.sourceID == destinationID && $0.delivery.requestID == requestID &&
                ($0.delivery.rewards ?? []).contains(where: { $0.questID == questID })
        }) else { return .failure(.invalidRequest) }
        return .success(())
    }
}
