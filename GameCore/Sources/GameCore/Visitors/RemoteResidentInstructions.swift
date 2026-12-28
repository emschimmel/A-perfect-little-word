import Foundation

public enum RemoteResidentInstruction: Codable, Equatable, Sendable {
    case goHome
    case work(ResidentWorkInstructionOption)
}

public struct RemoteResidentInstructionRequest: Codable, Equatable, Sendable {
    public let requestID: UUID
    public let sourceID: String
    public let destinationID: String
    public let residentID: ID
    public let instruction: RemoteResidentInstruction

    public var isValid: Bool {
        !sourceID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            !destinationID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            sourceID != destinationID && residentID > 0
    }

    public init(requestID: UUID, sourceID: String, destinationID: String, residentID: ID,
                instruction: RemoteResidentInstruction) {
        self.requestID = requestID
        self.sourceID = sourceID
        self.destinationID = destinationID
        self.residentID = residentID
        self.instruction = instruction
    }
}

public struct RemoteResidentInstructionPreview: Codable, Equatable, Sendable {
    public let isAvailable: Bool
    public let homePlan: VisitorOrderPlan?
    public let homeError: VisitorOrderError?
    public let workOptions: [ResidentWorkInstructionOption]?
    public let workError: ResidentWorkInstructionError?

    public init(isAvailable: Bool = true, homePlan: VisitorOrderPlan? = nil,
                homeError: VisitorOrderError? = nil,
                workOptions: [ResidentWorkInstructionOption]? = nil,
                workError: ResidentWorkInstructionError? = nil) {
        self.isAvailable = isAvailable
        self.homePlan = homePlan
        self.homeError = homeError
        self.workOptions = workOptions
        self.workError = workError
    }

    public var isValid: Bool {
        if !isAvailable {
            return homePlan == nil && homeError == nil && workOptions == nil && workError == nil
        }
        return (homePlan != nil) != (homeError != nil) &&
            (workOptions != nil) != (workError != nil)
    }
}

public enum RemoteResidentInstructionOutcome: Codable, Equatable, Sendable {
    case home(VisitorOrderPlan)
    case work(ResidentWorkInstructionResult)
    case homeRejected(VisitorOrderError)
    case workRejected(ResidentWorkInstructionError)
}

public struct RemoteResidentInstructionReply: Codable, Equatable, Sendable {
    public let requestID: UUID
    public let sourceID: String
    public let destinationID: String
    public let residentID: ID
    public let outcome: RemoteResidentInstructionOutcome
    public let rewardItems: [VisitorItem]
    public let rewards: [ScavengerHuntPendingReward]?

    public var isValid: Bool {
        guard !sourceID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !destinationID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              sourceID != destinationID, residentID > 0,
              rewardItems.isEmpty || remoteVisitorItemsAreValid(rewardItems) else { return false }
        guard let rewards else { return true }
        return rewardItems.isEmpty && rewards.count <= 1 && rewards.allSatisfy {
            $0.questID > 0 && $0.kind == .food && $0.quantity > 0 &&
                $0.items.count == $0.quantity &&
                $0.items.allSatisfy { $0.kind == .food } && remoteVisitorItemsAreValid($0.items)
        }
    }
}

struct ReceivedRemoteResidentInstruction: Codable, Equatable, Sendable {
    let sourceID: String
    let request: RemoteResidentInstructionRequest
    let reply: RemoteResidentInstructionReply
    var settledRewardQuestIDs: [ID]? = nil
    var deferredReward: ScavengerHuntPendingReward? = nil
}

public struct DeferredRemoteResidentReward: Codable, Equatable, Sendable {
    public let reply: RemoteResidentInstructionReply
    public let reward: ScavengerHuntPendingReward

    public var isValid: Bool {
        reply.isValid && reply.wasQueuedUntilBusStop &&
            (reply.rewards?.isEmpty ?? true) && reply.rewardItems.isEmpty &&
            reward.questID > 0 && reward.kind == .food && reward.quantity > 0 &&
            reward.items.count == reward.quantity &&
            reward.items.allSatisfy { $0.kind == .food } && remoteVisitorItemsAreValid(reward.items)
    }
}

private extension RemoteResidentInstructionReply {
    var wasQueuedUntilBusStop: Bool {
        switch outcome {
        case .home(let plan): return plan.queuedUntilBusStop
        case .work(let result): return result.outcome == .queuedUntilBusStop
        case .homeRejected, .workRejected: return false
        }
    }

    func matches(_ request: RemoteResidentInstructionRequest) -> Bool {
        guard requestID == request.requestID, sourceID == request.sourceID,
              destinationID == request.destinationID, residentID == request.residentID else { return false }
        switch (request.instruction, outcome) {
        case (.goHome, .home(let plan)):
            return plan.residentID == residentID && rewardItems.isEmpty
        case (.goHome, .homeRejected):
            return rewardItems.isEmpty && (rewards?.isEmpty ?? true)
        case let (.work(option), .work(result)):
            return result.residentID == residentID && result.task == option.task &&
                result.workplaceID == option.workplaceID
        case (.work, .workRejected):
            return rewardItems.isEmpty && (rewards?.isEmpty ?? true)
        default:
            return false
        }
    }
}

public enum RemoteResidentInstructionDeliveryError: Error, Equatable, Sendable {
    case invalidRequest
    case requestConflict
    case gameOver
    case inventoryUnavailable
    case arithmeticOverflow
    case simulationFailed
}

extension GameEngine {
    public func remoteResidentInstructionPreview(residentID: ID) -> RemoteResidentInstructionPreview {
        let home: Result<VisitorOrderPlan, VisitorOrderError> =
            visitorSendResidentHomePreview(residentID: residentID)
        let work: Result<[ResidentWorkInstructionOption], ResidentWorkInstructionError> =
            residentWorkInstructionOptions(residentID: residentID)
        return .init(
            homePlan: try? home.get(),
            homeError: home.failure,
            workOptions: try? work.get(),
            workError: work.failure
        )
    }

    public func queueRemoteResidentInstruction(
        _ request: RemoteResidentInstructionRequest
    ) -> Result<RemoteResidentInstructionRequest, RemoteResidentInstructionDeliveryError> {
        guard request.isValid else { return .failure(.invalidRequest) }
        let pending = (world.pendingRemoteResidentInstructions ?? []).filter {
            $0.requestID == request.requestID
        }
        guard pending.count <= 1 else { return .failure(.requestConflict) }
        if let existing = pending.first {
            return existing == request ? .success(existing) : .failure(.requestConflict)
        }
        guard !(world.completedRemoteResidentInstructions ?? []).contains(where: {
            $0.requestID == request.requestID
        }), !(world.receivedRemoteResidentInstructions ?? []).contains(where: {
            $0.reply.requestID == request.requestID
        }) else { return .failure(.requestConflict) }
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        world.pendingRemoteResidentInstructions =
            (world.pendingRemoteResidentInstructions ?? []) + [request]
        return .success(request)
    }

    public var pendingRemoteResidentInstructions: [RemoteResidentInstructionRequest] {
        world.pendingRemoteResidentInstructions ?? []
    }

    public func cancelRemoteResidentInstruction(requestID: UUID)
        -> Result<Void, RemoteResidentInstructionDeliveryError> {
        let matches = (world.pendingRemoteResidentInstructions ?? []).filter {
            $0.requestID == requestID
        }
        guard matches.count == 1 else { return .failure(.invalidRequest) }
        world.pendingRemoteResidentInstructions?.removeAll { $0.requestID == requestID }
        return .success(())
    }

    public func applyRemoteResidentInstruction(
        _ request: RemoteResidentInstructionRequest,
        sourceID: String
    ) -> Result<RemoteResidentInstructionReply, RemoteResidentInstructionDeliveryError> {
        guard request.isValid, request.sourceID == sourceID,
              request.destinationID != sourceID else { return .failure(.invalidRequest) }
        let prior = (world.receivedRemoteResidentInstructions ?? []).filter {
            $0.sourceID == sourceID && $0.reply.requestID == request.requestID
        }
        guard prior.count <= 1 else { return .failure(.requestConflict) }
        if let record = prior.first {
            return record.request == request ? .success(record.reply) : .failure(.requestConflict)
        }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        if world.gameOver {
            let outcome: RemoteResidentInstructionOutcome
            switch request.instruction {
            case .goHome: outcome = .homeRejected(.gameOver)
            case .work: outcome = .workRejected(.gameOver)
            }
            let reply = RemoteResidentInstructionReply(
                requestID: request.requestID, sourceID: sourceID, destinationID: request.destinationID,
                residentID: request.residentID, outcome: outcome, rewardItems: [], rewards: []
            )
            world.receivedRemoteResidentInstructions = (world.receivedRemoteResidentInstructions ?? []) +
                [.init(sourceID: sourceID, request: request, reply: reply)]
            return .success(reply)
        }

        let staged = GameEngine(world: world)
        staged.world = world
        if staged.world.visitorInventory == nil {
            staged.world.visitorInventory = []
        }
        let pendingRewards = staged.world.scavengerHuntPendingRewards
        let outcome: RemoteResidentInstructionOutcome
        switch request.instruction {
        case .goHome:
            switch staged.visitorSendResidentHome(residentID: request.residentID) {
            case .success(let plan):
                staged.registerMoodPenalty(personID: request.residentID)
                outcome = .home(plan)
            case .failure(let error):
                outcome = .homeRejected(error)
            }
        case .work(let option):
            switch staged.issueScavengerResidentWorkInstruction(
                residentID: request.residentID, option: option
            ) {
            case .success(let result):
                staged.registerMoodPenalty(personID: request.residentID)
                outcome = .work(result)
            case .failure(let error):
                outcome = .workRejected(error)
            }
        }
        let pendingAfter = staged.world.scavengerHuntPendingRewards ?? []
        guard pendingAfter.count >= (pendingRewards?.count ?? 0),
              Array(pendingAfter.prefix(pendingRewards?.count ?? 0)) == (pendingRewards ?? []) else {
            return .failure(.requestConflict)
        }
        let rewards = Array(pendingAfter.dropFirst(pendingRewards?.count ?? 0))
        guard rewards.count <= 1 else { return .failure(.requestConflict) }
        staged.world.scavengerHuntPendingRewards = pendingRewards
        staged.world.visitorInventory = world.visitorInventory
        let reply = RemoteResidentInstructionReply(
            requestID: request.requestID, sourceID: sourceID,
            destinationID: request.destinationID, residentID: request.residentID,
            outcome: outcome, rewardItems: [], rewards: rewards
        )
        guard reply.isValid else { return .failure(.invalidRequest) }
        staged.world.receivedRemoteResidentInstructions =
            (staged.world.receivedRemoteResidentInstructions ?? []) +
            [.init(sourceID: sourceID, request: request, reply: reply)]
        if reply.wasQueuedUntilBusStop {
            guard let index = staged.world.people.firstIndex(where: { $0.id == request.residentID }),
                  staged.world.people[index].residentBusTrip?.pendingInstruction != nil else {
                return .failure(.requestConflict)
            }
            staged.world.people[index].residentBusTrip?.pendingRemoteRequestID = request.requestID
        }
        world = staged.world
        return .success(reply)
    }

    func completeDeferredRemoteResidentInstruction(
        requestID: UUID, residentID: ID, previousRewards: [ScavengerHuntPendingReward]?
    ) -> Bool {
        var records = world.receivedRemoteResidentInstructions ?? []
        let matches = records.indices.filter {
            records[$0].request.requestID == requestID && records[$0].request.residentID == residentID
        }
        let pending = world.scavengerHuntPendingRewards ?? []
        let previous = previousRewards ?? []
        guard matches.count == 1, let index = matches.first, records[index].reply.wasQueuedUntilBusStop,
              records[index].deferredReward == nil, pending.count >= previous.count,
              Array(pending.prefix(previous.count)) == previous,
              pending.count <= previous.count + 1 else { return false }
        if let reward = pending.dropFirst(previous.count).first {
            let delivery = DeferredRemoteResidentReward(reply: records[index].reply, reward: reward)
            guard delivery.isValid else { return false }
            records[index].deferredReward = reward
            world.receivedRemoteResidentInstructions = records
            world.scavengerHuntPendingRewards = previousRewards
        }
        return true
    }

    public var pendingDeferredRemoteResidentRewards: [DeferredRemoteResidentReward] {
        (world.receivedRemoteResidentInstructions ?? []).compactMap { record in
            guard let reward = record.deferredReward,
                  !(record.settledRewardQuestIDs ?? []).contains(reward.questID) else { return nil }
            return DeferredRemoteResidentReward(reply: record.reply, reward: reward)
        }
    }

    public func receiveDeferredRemoteResidentReward(
        _ delivery: DeferredRemoteResidentReward, sourceID: String
    ) -> Result<Void, RemoteResidentInstructionDeliveryError> {
        guard delivery.isValid, delivery.reply.destinationID == sourceID else {
            return .failure(.invalidRequest)
        }
        let received = (world.receivedDeferredRemoteResidentRewards ?? []).filter {
            $0.reply.requestID == delivery.reply.requestID
        }
        guard received.count <= 1 else { return .failure(.requestConflict) }
        if let existing = received.first {
            return existing == delivery ? .success(()) : .failure(.requestConflict)
        }
        let staged = GameEngine(projecting: world)
        if case .failure(let error) = staged.receiveRemoteResidentInstructionReply(delivery.reply, sourceID: sourceID) {
            return .failure(error)
        }
        let reward = delivery.reward
        guard let inventory = staged.world.visitorInventory, staged.scavengerAllocatorIsValid(),
              Set(inventory.map(\.id)).count == inventory.count,
              Set(inventory.map(\.id)).isDisjoint(
                with: (staged.world.scavengerHuntPendingRewards ?? []).flatMap { $0.items.map(\.id) }
              ),
              let count = ID(exactly: reward.quantity),
              count < ID.max, staged.world.nextID > 0, staged.world.nextID <= ID.max - count - 1 else {
            return .failure(.inventoryUnavailable)
        }
        let localQuestID = staged.world.nextID
        let items = reward.items.enumerated().map { index, item in
            VisitorItem(id: localQuestID + 1 + ID(index), kind: item.kind,
                        foodKind: item.foodKind, foodPoints: item.foodPoints,
                        craftedSubtype: item.craftedSubtype)
        }
        staged.world.scavengerHuntPendingRewards = (staged.world.scavengerHuntPendingRewards ?? []) +
            [.init(questID: localQuestID, kind: reward.kind, quantity: reward.quantity, items: items)]
        staged.world.pendingRemoteScavengerHuntSearchSettlements =
            (staged.world.pendingRemoteScavengerHuntSearchSettlements ?? []) + [
                .init(localRewardQuestID: localQuestID,
                      settlement: .init(requestID: delivery.reply.requestID, sourceID: delivery.reply.sourceID,
                                        destinationID: delivery.reply.destinationID,
                                        searchItemID: delivery.reply.residentID, questID: reward.questID,
                                        origin: .residentInstruction))
            ]
        staged.world.nextID += count + 1
        staged.world.receivedDeferredRemoteResidentRewards =
            (staged.world.receivedDeferredRemoteResidentRewards ?? []) + [delivery]
        world = staged.world
        return .success(())
    }

    public func receiveRemoteResidentInstructionReply(
        _ reply: RemoteResidentInstructionReply,
        sourceID: String
    ) -> Result<Void, RemoteResidentInstructionDeliveryError> {
        guard reply.isValid, reply.destinationID == sourceID else {
            return .failure(.invalidRequest)
        }
        let completed = (world.completedRemoteResidentInstructions ?? []).filter {
            $0.requestID == reply.requestID
        }
        guard completed.count <= 1 else { return .failure(.requestConflict) }
        if let existing = completed.first {
            return existing == reply ? .success(()) : .failure(.requestConflict)
        }
        guard let request = (world.pendingRemoteResidentInstructions ?? []).first(where: {
            $0.requestID == reply.requestID
        }), request.destinationID == sourceID, request.sourceID == reply.sourceID,
        request.residentID == reply.residentID, reply.matches(request) else {
            return .failure(.invalidRequest)
        }
        if let reward = reply.rewards?.first {
            guard let inventory = world.visitorInventory, scavengerAllocatorIsValid(),
                  Set(inventory.map(\.id)).count == inventory.count,
                  Set(inventory.map(\.id)).isDisjoint(
                    with: (world.scavengerHuntPendingRewards ?? []).flatMap { $0.items.map(\.id) }
                  ),
                  let count = ID(exactly: reward.quantity),
                  count < ID.max, world.nextID > 0, world.nextID <= ID.max - count - 1 else {
                return .failure(.inventoryUnavailable)
            }
            let localQuestID = world.nextID
            let items = reward.items.enumerated().map { index, item in
                VisitorItem(id: localQuestID + 1 + ID(index), kind: item.kind,
                            foodKind: item.foodKind, foodPoints: item.foodPoints,
                            craftedSubtype: item.craftedSubtype)
            }
            world.scavengerHuntPendingRewards = (world.scavengerHuntPendingRewards ?? []) +
                [.init(questID: localQuestID, kind: reward.kind, quantity: reward.quantity, items: items)]
            world.pendingRemoteScavengerHuntSearchSettlements =
                (world.pendingRemoteScavengerHuntSearchSettlements ?? []) + [
                    .init(localRewardQuestID: localQuestID,
                          settlement: .init(requestID: reply.requestID, sourceID: reply.sourceID,
                                            destinationID: reply.destinationID,
                                            searchItemID: reply.residentID, questID: reward.questID,
                                            origin: .residentInstruction))
                ]
            world.nextID += count + 1
        }
        if !reply.rewardItems.isEmpty {
            guard var inventory = world.visitorInventory else {
                return .failure(.inventoryUnavailable)
            }
            guard let reservation = reserveVisitorItemIDs(nextID: world.nextID,
                                                          count: reply.rewardItems.count),
                  !inventory.count.addingReportingOverflow(reply.rewardItems.count).overflow else {
                return .failure(.arithmeticOverflow)
            }
            let items = reply.rewardItems.enumerated().map { index, item in
                VisitorItem(id: reservation.start + ID(index), kind: item.kind,
                            foodKind: item.foodKind, foodPoints: item.foodPoints,
                            craftedSubtype: item.craftedSubtype)
            }
            inventory.append(contentsOf: items)
            world.visitorInventory = inventory
            world.nextID = reservation.end
        }
        world.pendingRemoteResidentInstructions?.removeAll { $0.requestID == reply.requestID }
        world.completedRemoteResidentInstructions =
            (world.completedRemoteResidentInstructions ?? []) + [reply]
        return .success(())
    }

    func settleRemoteResidentInstructionReward(
        _ settlement: RemoteScavengerHuntSearchSettlement, sourceID: String
    ) -> Result<Void, RemoteScavengerHuntSearchError> {
        var records = world.receivedRemoteResidentInstructions ?? []
        let indices = records.indices.filter {
            records[$0].sourceID == sourceID && records[$0].request.requestID == settlement.requestID
        }
        guard indices.count == 1, let index = indices.first else { return .failure(.requestConflict) }
        var record = records[index]
        guard record.request.destinationID == settlement.destinationID,
              record.request.residentID == settlement.searchItemID,
              let reward = record.deferredReward ?? record.reply.rewards?.first,
              reward.questID == settlement.questID else {
            return .failure(.requestConflict)
        }
        if (record.settledRewardQuestIDs ?? []).contains(reward.questID) { return .success(()) }
        if var hunt = world.scavengerHuntState,
           let questIndex = hunt.quests.firstIndex(where: { $0.id == reward.questID }) {
            let quest = hunt.quests[questIndex]
            let key: String
            switch record.request.instruction {
            case .goHome: key = "goHome"
            case .work(let option): key = option.scavengerTargetKey
            }
            guard quest.kind == .doAction, quest.targetID == record.request.residentID,
                  quest.targetKey == key, quest.itemKind == nil,
                  quest.rewardKind == reward.kind, quest.rewardQuantity == reward.quantity else {
                return .failure(.requestConflict)
            }
            hunt.quests[questIndex].isCompleted = true
            hunt.quests[questIndex].rewardGranted = true
            world.scavengerHuntState = hunt
        }
        record.settledRewardQuestIDs = (record.settledRewardQuestIDs ?? []) + [reward.questID]
        records[index] = record
        world.receivedRemoteResidentInstructions = records
        return .success(())
    }
}

private extension Result {
    var failure: Failure? {
        guard case .failure(let error) = self else { return nil }
        return error
    }
}
