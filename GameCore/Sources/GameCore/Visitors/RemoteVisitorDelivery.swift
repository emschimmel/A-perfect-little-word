import Foundation

struct RemoteVisitorGatheringTarget: Codable, Equatable, Sendable {
    let destinationID: String
    let objectID: ID
    let kind: GatherableKind

    var isValid: Bool {
        !destinationID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            objectID > 0 && kind != .wildAnimal
    }
}

struct RemoteVisitorCraftingTarget: Codable, Equatable, Sendable {
    let destinationID: String
    var requestID: UUID? = nil
    var visitorID: String? = nil

    var isValid: Bool {
        guard !destinationID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        if requestID == nil && visitorID == nil { return true }
        guard requestID != nil, let visitorID,
              !visitorID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        return visitorID != destinationID
    }
}

func remoteVisitorItemsAreValid(_ items: [VisitorItem]) -> Bool {
    !items.isEmpty && Set(items.map(\.id)).count == items.count &&
        items.allSatisfy { item in
            guard item.id > 0,
                  item.craftedSubtype == nil || item.craftedSubtype?.itemKind == item.kind else {
                return false
            }
            if item.kind == .food {
                let foodKind = item.foodKind ?? .bread
                return (item.foodPoints ?? 1) == foodKind.pointsPerItem
            }
            return item.foodKind == nil && item.foodPoints == nil
        }
}

public enum RemoteVisitorAcquisition: Codable, Equatable, Sendable {
    case purchase(marketID: ID, stall: Int, sellerID: ID, item: VisitorItemKind,
                  price: Int, quantity: Int, subtype: CraftedProductSubtype?,
                  foodKind: FoodKind?, expectedDay: Int? = nil)
    case houseStock(houseID: ID, kind: VisitorItemKind, quantity: Int,
                    foodKind: FoodKind?, subtype: CraftedProductSubtype?)
    case houseDeposit(houseID: ID, items: [VisitorItem])
    case coopStock(coopID: ID, quantity: Int)
    case coopDeposit(coopID: ID, items: [VisitorItem])
    case residentGift(residentID: ID, items: [VisitorItem])
    case gathering(objectID: ID, kind: GatherableKind)
    case crafting(buildingID: ID, product: VisitorCraftingProduct, skillLevel: Int,
                  buildingLevel: Int, castleLevel: Int, inputs: [VisitorItem])

    fileprivate var isValid: Bool {
        switch self {
        case let .purchase(marketID, stall, sellerID, item, price, quantity, subtype, foodKind, expectedDay):
            return marketID > 0 && stall >= 0 && sellerID > 0 && price > 0 && quantity > 0 &&
                (subtype == nil || subtype?.itemKind == item) &&
                (foodKind == nil || item == .food) && (expectedDay.map { $0 > 0 } ?? true)
        case let .houseStock(houseID, kind, quantity, foodKind, subtype):
            return houseID > 0 && quantity > 0 && (kind == .food || foodKind == nil) &&
                (subtype == nil || subtype?.itemKind == kind)
        case let .houseDeposit(houseID, items):
            return houseID > 0 && remoteVisitorItemsAreValid(items)
        case let .coopStock(coopID, quantity):
            return coopID > 0 && quantity > 0
        case let .coopDeposit(coopID, items):
            return coopID > 0 && remoteVisitorItemsAreValid(items) &&
                items.allSatisfy { $0.kind == .food && $0.foodKind == .chickenLegs }
        case let .residentGift(residentID, items):
            return residentID > 0 && remoteVisitorItemsAreValid(items)
        case let .gathering(objectID, kind):
            return objectID > 0 && kind != .wildAnimal
        case let .crafting(buildingID, product, skillLevel, buildingLevel, castleLevel, inputs):
            return buildingID > 0 &&
                (product.minimumSkill...Balance.maximumWorkSkill).contains(skillLevel) &&
                (1...Balance.maximumProductionBuildingLevel).contains(buildingLevel) &&
                castleLevel >= Balance.starterLevel &&
                remoteVisitorItemsAreValid(inputs)
        }
    }

    fileprivate func matches(_ items: [VisitorItem]) -> Bool {
        guard isValid else { return false }
        switch self {
        case let .purchase(_, _, _, kind, _, quantity, subtype, foodKind, _):
            return items.count == quantity && items.allSatisfy {
                $0.kind == kind && (subtype == nil || $0.craftedSubtype == subtype) &&
                    (foodKind == nil || $0.foodKind == foodKind)
            }
        case let .houseStock(_, kind, quantity, foodKind, subtype):
            guard items.allSatisfy({
                $0.kind == kind && (foodKind == nil || $0.foodKind == foodKind) &&
                    (subtype == nil || $0.craftedSubtype == subtype)
            }) else { return false }
            if kind != .food { return items.count == quantity }
            var points = 0
            for item in items {
                let (total, overflow) = points.addingReportingOverflow(item.foodPoints ?? 0)
                guard !overflow else { return false }
                points = total
            }
            return points == quantity
        case let .houseDeposit(_, depositedItems):
            return items == depositedItems
        case let .coopStock(_, quantity):
            return items.count == quantity && items.allSatisfy {
                $0.kind == .food && $0.foodKind == .chickenLegs
            }
        case let .coopDeposit(_, depositedItems):
            return items == depositedItems
        case .residentGift:
            return items.allSatisfy { $0.kind == .food } && items.allSatisfy {
                remoteVisitorItemsAreValid([$0])
            }
        case let .gathering(_, kind):
            let itemKind: VisitorItemKind
            switch kind {
            case .tree: itemKind = .wood
            case .iron: itemKind = .iron
            case .stone: itemKind = .stone
            case .plant: itemKind = .food
            case .wildAnimal: return false
            }
            let (bonus, overflow) = Balance.visitorGatheringYield.multipliedReportingOverflow(
                by: Balance.scavengerCollectBonusMultiplier)
            let (maximum, maximumOverflow) = Balance.visitorGatheringYield.addingReportingOverflow(bonus)
            guard !overflow, !maximumOverflow,
                  remoteVisitorItemsAreValid(items),
                  items.filter({ $0.kind == itemKind }).count >= Balance.visitorGatheringYield,
                  items.filter({ $0.kind == itemKind }).count <= maximum else { return false }
            switch kind {
            case .tree:
                let fruit = items.filter { $0.kind == .food }
                return items.count == items.filter({ $0.kind == itemKind }).count + fruit.count &&
                    fruit.count <= 1 &&
                    fruit.allSatisfy { $0.foodKind == .apple || $0.foodKind == .pear }
            case .plant:
                return items.allSatisfy { $0.kind == .food && $0.foodKind == .vegetables } &&
                    items.count <= maximum
            case .iron, .stone:
                return items.count == items.filter { $0.kind == itemKind }.count
            case .wildAnimal:
                return false
            }
        case let .crafting(_, product, _, _, _, _):
            return items.count == 1 && items[0].kind == product.itemKind &&
                items[0].craftedSubtype == product.craftedSubtype
        }
    }

    fileprivate var reservedItems: [VisitorItem]? {
        switch self {
        case let .houseDeposit(_, items), let .coopDeposit(_, items), let .residentGift(_, items): items
        case .crafting(_, _, _, _, _, let inputs): inputs
        case .purchase, .houseStock, .coopStock, .gathering: nil
        }
    }

    fileprivate var permitsEmptyDelivery: Bool {
        if case .residentGift = self { return true }
        return false
    }
}

public struct RemoteVisitorAcquisitionRequest: Codable, Equatable, Sendable {
    public let requestID: UUID
    public let visitorID: String
    public let destinationID: String
    public let acquisition: RemoteVisitorAcquisition
}

public struct RemoteHouseStorageReaction: Codable, Equatable, Sendable {
    public let houseID: ID
    public let mood: MoodView
    public let residentCount: Int

    public var isValid: Bool {
        houseID > 0 && residentCount > 0 && (mood == .happy || mood == .angry)
    }
}

public struct RemoteVisitorDelivery: Codable, Equatable, Sendable {
    public let requestID: UUID
    public let visitorID: String
    public let acquisition: RemoteVisitorAcquisition
    public let items: [VisitorItem]
    public let rewards: [ScavengerHuntPendingReward]?
    public var storageReaction: RemoteHouseStorageReaction? = nil

    fileprivate var rewardsAreValid: Bool {
        if let storageReaction {
            guard storageReaction.isValid,
                  case .houseStock(let houseID, _, _, _, _) = acquisition,
                  storageReaction.houseID == houseID, storageReaction.mood == .angry else { return false }
        }
        guard let rewards else { return true }
        let allItems = items + rewards.flatMap(\.items)
        guard Set(allItems.map(\.id)).count == allItems.count,
              Set(rewards.map(\.questID)).count == rewards.count,
              rewards.allSatisfy({ reward in
                  reward.questID > 0 && reward.quantity > 0 && reward.items.count == reward.quantity &&
                      reward.items.allSatisfy { $0.kind == reward.kind } && remoteVisitorItemsAreValid(reward.items)
              }) else { return false }
        switch acquisition {
        case .residentGift(_, let gifts):
            return items.isEmpty && rewards.count <= Set(gifts.map(\.kind)).count &&
                rewards.allSatisfy { reward in
                    reward.kind == .food && reward.items.allSatisfy {
                        $0.kind == .food && $0.foodKind == .bread
                    }
                }
        case .gathering(_, let kind):
            let itemKind: VisitorItemKind
            switch kind {
            case .tree: itemKind = .wood
            case .iron: itemKind = .iron
            case .stone: itemKind = .stone
            case .plant: itemKind = .food
            case .wildAnimal: return false
            }
            let (bonus, overflow) = Balance.visitorGatheringYield.multipliedReportingOverflow(
                by: Balance.scavengerCollectBonusMultiplier)
            return !overflow && rewards.count <= 1 &&
                items.filter({ $0.kind == itemKind }).count == Balance.visitorGatheringYield &&
                rewards.allSatisfy { reward in
                    reward.kind == itemKind && reward.quantity == bonus &&
                        reward.items.allSatisfy {
                            $0.kind == itemKind && (kind != .plant || $0.foodKind == .vegetables)
                        }
                }
        default:
            return rewards.isEmpty
        }
    }
}

public struct RemoteVisitorRejection: Codable, Equatable, Sendable {
    public let requestID: UUID
    public let visitorID: String
    public let acquisition: RemoteVisitorAcquisition
    public let error: VisitorCommerceError

    public init(requestID: UUID, visitorID: String, acquisition: RemoteVisitorAcquisition,
                error: VisitorCommerceError) {
        self.requestID = requestID
        self.visitorID = visitorID
        self.acquisition = acquisition
        self.error = error
    }
}

struct RemoteVisitorDeliveryRecord: Codable, Sendable {
    var delivery: RemoteVisitorDelivery
    var acknowledged: Bool
    var settledRewardQuestIDs: [ID]? = nil
}

struct ReceivedVisitorDelivery: Codable, Sendable {
    var sourceID: String
    var delivery: RemoteVisitorDelivery
}

struct ReceivedVisitorRejection: Codable, Sendable {
    var sourceID: String
    var rejection: RemoteVisitorRejection
}

struct ReceivedRemoteVisitorDeposit: Codable, Equatable, Sendable {
    var sourceID: String
    var request: RemoteVisitorAcquisitionRequest
    var storageReaction: RemoteHouseStorageReaction? = nil
}

public enum RemoteVisitorDeliveryError: Error, Equatable, Sendable {
    case invalidRequest
    case requestConflict
    case deliveryNotFound
    case inventoryUnavailable
    case gameOver
    case simulationFailed
    case arithmeticOverflow
    case commerce(VisitorCommerceError)
}

public enum RemoteVisitorGiftStatus: Equatable, Sendable {
    case pending
    case delivered
    case rejected(VisitorCommerceError)
    case unknown
}

extension GameEngine {
    /// Persist the request before transmitting it, including across reconnects.
    public func queueRemoteVisitorAcquisition(
        requestID: UUID, visitorID: String, destinationID: String, acquisition: RemoteVisitorAcquisition
    ) -> Result<RemoteVisitorAcquisitionRequest, RemoteVisitorDeliveryError> {
        guard !visitorID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !destinationID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              visitorID != destinationID, acquisition.isValid else { return .failure(.invalidRequest) }
        let request = RemoteVisitorAcquisitionRequest(requestID: requestID, visitorID: visitorID,
                                                      destinationID: destinationID, acquisition: acquisition)
        let matches = (world.pendingVisitorAcquisitions ?? []).filter { $0.requestID == requestID }
        guard matches.count <= 1 else { return .failure(.requestConflict) }
        if let existing = matches.first {
            return existing == request ? .success(existing) : .failure(.requestConflict)
        }
        guard !(world.receivedVisitorDeliveries ?? []).contains(where: {
            $0.delivery.requestID == requestID
        }), !(world.receivedVisitorRejections ?? []).contains(where: {
            $0.rejection.requestID == requestID
        }), !(world.completedRemoteVisitorItemTransfers ?? []).contains(requestID) else {
            return .failure(.requestConflict)
        }
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let inventory = world.visitorInventory else { return .failure(.inventoryUnavailable) }
        if case let .gathering(objectID, kind) = acquisition {
            guard world.remoteVisitorGatheringTarget ==
                    RemoteVisitorGatheringTarget(destinationID: destinationID, objectID: objectID, kind: kind),
                  case .gathering(let action) = world.visitorAction,
                  action.objectID == objectID, action.kind == kind,
                  action.remainingMilliseconds == 0 else {
                return .failure(.invalidRequest)
            }
        }
        if case let .crafting(buildingID, product, skillLevel, buildingLevel, castleLevel, inputs) = acquisition {
            guard let target = world.remoteVisitorCraftingTarget,
                  target.isValid, target.destinationID == destinationID,
                  (target.requestID == nil || target.requestID == requestID),
                  (target.visitorID == nil || target.visitorID == visitorID),
                  case .crafting(let action) = world.visitorAction,
                  action.buildingID == buildingID, action.product == product,
                  action.skillLevel == skillLevel, action.buildingLevel == buildingLevel,
                  action.castleLevel == castleLevel, action.reservedInputs == inputs,
                  let duration = action.durationMinutes, action.elapsedWorkMinutes == duration,
                  validSingleItemCraft(action, inventory: inventory, allowCompleted: true) else {
                return .failure(.invalidRequest)
            }
        } else if let items = acquisition.reservedItems {
            let ids = Set(items.map(\.id))
            let selected = inventory.filter { ids.contains($0.id) }
            guard selected == items, selected.count == items.count else {
                return .failure(.invalidRequest)
            }
            world.visitorInventory = inventory.filter { !ids.contains($0.id) }
        }
        if case .gathering = acquisition {
            world.visitorAction = nil
            world.remoteVisitorGatheringTarget = nil
            visitorActionRunning = false
        } else if case .crafting = acquisition {
            world.visitorAction = nil
            world.remoteVisitorCraftingTarget = nil
            visitorActionRunning = false
        }
        world.pendingVisitorAcquisitions = (world.pendingVisitorAcquisitions ?? []) + [request]
        return .success(request)
    }

    public var pendingRemoteVisitorAcquisitions: [RemoteVisitorAcquisitionRequest] {
        world.pendingVisitorAcquisitions ?? []
    }

    public func remoteVisitorGiftStatus(
        requestID: UUID, destinationID: String
    ) -> RemoteVisitorGiftStatus {
        if (world.pendingVisitorAcquisitions ?? []).contains(where: {
            guard $0.requestID == requestID && $0.destinationID == destinationID,
                  case .residentGift = $0.acquisition else { return false }
            return true
        }) {
            return .pending
        }
        if (world.receivedVisitorDeliveries ?? []).contains(where: {
            guard $0.delivery.requestID == requestID && $0.sourceID == destinationID,
                  case .residentGift = $0.delivery.acquisition else { return false }
            return true
        }) {
            return .delivered
        }
        if let rejection = (world.receivedVisitorRejections ?? []).first(where: {
            guard $0.rejection.requestID == requestID && $0.sourceID == destinationID,
                  case .residentGift = $0.rejection.acquisition else { return false }
            return true
        }) {
            return .rejected(rejection.rejection.error)
        }
        return .unknown
    }

    public var remoteVisitorGatheringDestinationID: String? {
        world.remoteVisitorGatheringTarget?.destinationID
    }

    public var remoteVisitorCraftingDestinationID: String? {
        world.remoteVisitorCraftingTarget?.destinationID
    }

    func gatherForRemoteVisitor(objectID: ID, expectedKind: GatherableKind)
        -> Result<[VisitorItem], VisitorCommerceError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let inventory = world.visitorInventory else { return .failure(.inventoryUnavailable) }

        let itemKind: VisitorItemKind
        switch expectedKind {
        case .tree: itemKind = .wood
        case .iron: itemKind = .iron
        case .stone: itemKind = .stone
        case .plant: itemKind = .food
        case .wildAnimal: return .failure(.invalidOffer)
        }
        let objectIndex: Int
        switch validateUniqueExistingID(objectID, in: world.gatherables, label: \.id) {
        case .failure: return .failure(.offerUnavailable)
        case .success(let found): objectIndex = found
        }
        guard world.gatherables[objectIndex].kind.rawValue == expectedKind.rawValue else {
            return .failure(.offerUnavailable)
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
        guard questIndices.count <= 1 else { return .failure(.scavengerRewardUnavailable) }
        if let index = questIndices.first, let quest = huntDay?.quests[index] {
            guard quest.id > 0, quest.id < world.nextID,
                  quest.itemKind == itemKind, quest.searchItemID == nil,
                  !quest.rewardGranted, quest.rewardKind == nil, quest.rewardQuantity == nil else {
                return .failure(.scavengerRewardUnavailable)
            }
        }

        let (bonus, bonusOverflow) = Balance.visitorGatheringYield.multipliedReportingOverflow(
            by: questIndices.isEmpty ? 0 : Balance.scavengerCollectBonusMultiplier)
        let (total, totalOverflow) = Balance.visitorGatheringYield.addingReportingOverflow(bonus)
        let fruitKind = expectedKind == .tree ? world.gatherables[objectIndex].fruitTree?.foodKind : nil
        let (allocated, allocatedOverflow) = total.addingReportingOverflow(fruitKind == nil ? 0 : 1)
        guard !bonusOverflow, !totalOverflow, !allocatedOverflow,
              let reservedCount = reserveVisitorItemIDCount(nextID: world.nextID, count: allocated) else {
            return .failure(.arithmeticOverflow)
        }
        guard validateInventoryIDs(inventory, nextID: world.nextID),
              validateVisitorInventoryIsolation(world: world, inventory: inventory) == nil else {
            return .failure(.invalidOffer)
        }

        var items = (0..<Balance.visitorGatheringYield).map {
            VisitorItem(id: world.nextID + ID($0), kind: itemKind,
                        foodKind: expectedKind == .plant ? .vegetables : nil)
        }
        if let index = questIndices.first {
            let reward = (0..<bonus).map {
                VisitorItem(id: world.nextID + ID(Balance.visitorGatheringYield + $0), kind: itemKind,
                            foodKind: expectedKind == .plant ? .vegetables : nil)
            }
            huntDay?.quests[index].rewardKind = itemKind
            huntDay?.quests[index].rewardQuantity = bonus
            let questID = huntDay!.quests[index].id
            world.scavengerHuntPendingRewards = (world.scavengerHuntPendingRewards ?? []) +
                [.init(questID: questID, kind: itemKind, quantity: bonus, items: reward)]
        }
        if let fruitKind {
            items.append(VisitorItem(id: world.nextID + ID(total), kind: .food, foodKind: fruitKind,
                                     foodPoints: Balance.fruitFoodPoints))
        }

        world.nextID += reservedCount
        if !questIndices.isEmpty { world.scavengerHuntState = huntDay }
        removeGatherable(at: objectIndex)
        return .success(items)
    }

    /// The caller must persist the resulting world before sending the delivery.
    public func prepareRemoteVisitorDelivery(
        requestID: UUID, visitorID: String, acquisition: RemoteVisitorAcquisition
    ) -> Result<RemoteVisitorDelivery, RemoteVisitorDeliveryError> {
        guard !visitorID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, acquisition.isValid else {
            return .failure(.invalidRequest)
        }
        let matches = (world.remoteVisitorDeliveries ?? []).filter { $0.delivery.requestID == requestID }
        guard matches.count <= 1 else { return .failure(.requestConflict) }
        if let existing = matches.first?.delivery {
            guard existing.visitorID == visitorID, existing.acquisition == acquisition else {
                return .failure(.requestConflict)
            }
            return .success(existing)
        }
        let rejections = (world.remoteVisitorRejections ?? []).filter { $0.requestID == requestID }
        guard rejections.count <= 1 else { return .failure(.requestConflict) }
        if let rejection = rejections.first {
            guard rejection.visitorID == visitorID, rejection.acquisition == acquisition else {
                return .failure(.requestConflict)
            }
            return .failure(.commerce(rejection.error))
        }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        if world.gameOver {
            let rejection = RemoteVisitorRejection(requestID: requestID, visitorID: visitorID,
                                                   acquisition: acquisition, error: .gameOver)
            world.remoteVisitorRejections = (world.remoteVisitorRejections ?? []) + [rejection]
            return .failure(.commerce(.gameOver))
        }

        let original = world
        let pendingBefore = world.scavengerHuntPendingRewards ?? []
        world.visitorInventory = []
        let result: Result<Void, VisitorCommerceError>
        switch acquisition {
        case let .purchase(marketID, stall, sellerID, item, price, quantity, subtype, foodKind, expectedDay):
            if let expectedDay, expectedDay != world.day {
                result = .failure(.offerUnavailable)
            } else if expectedDay != nil,
                      case .success(let offers) = visitorMarketOffers(marketID: marketID),
                      !offers.contains(where: {
                          $0.stall == stall && $0.sellerID == sellerID && $0.item == item &&
                              $0.price == price && $0.craftedSubtype == subtype
                      }) {
                result = .failure(.offerUnavailable)
            } else {
                result = visitorBuy(marketID: marketID, stall: stall, sellerID: sellerID,
                                    expectedItem: item, expectedPrice: price, quantity: quantity,
                                    expectedSubtype: subtype, expectedFoodKind: foodKind).map { _ in () }
            }
        case let .houseStock(houseID, kind, quantity, foodKind, subtype):
            result = visitorTakeHouseStock(houseID: houseID, kind: kind, quantity: quantity,
                                           foodKind: foodKind, craftedSubtype: subtype)
        case .houseDeposit:
            result = .failure(.invalidOffer)
        case let .coopStock(coopID, quantity):
            result = visitorTakeCoopFood(coopID: coopID, quantity: quantity)
        case .coopDeposit:
            result = .failure(.invalidOffer)
        case let .residentGift(residentID, gifts):
            switch applyRemoteVisitorGift(residentID: residentID, gifts: gifts) {
            case .success:
                result = .success(())
            case .failure(let error):
                result = .failure(error)
            }
        case let .gathering(objectID, kind):
            result = gatherForRemoteVisitor(objectID: objectID, expectedKind: kind).map { items in
                world.visitorInventory = items
                return ()
            }
        case let .crafting(buildingID, product, skillLevel, buildingLevel, castleLevel, inputs):
            result = craftForRemoteVisitor(buildingID: buildingID, product: product,
                                           skillLevel: skillLevel, buildingLevel: buildingLevel,
                                           castleLevel: castleLevel, inputs: inputs).map { items in
                world.visitorInventory = items
                return ()
            }
        }
        if case .failure(let error) = result {
            world = original
            let rejection = RemoteVisitorRejection(requestID: requestID, visitorID: visitorID,
                                                   acquisition: acquisition, error: error)
            world.remoteVisitorRejections = (world.remoteVisitorRejections ?? []) + [rejection]
            return .failure(.commerce(error))
        }
        guard let items = world.visitorInventory,
              (!items.isEmpty || acquisition.permitsEmptyDelivery),
              acquisition.matches(items) else {
            world = original
            return .failure(.invalidRequest)
        }
        let pendingAfter = world.scavengerHuntPendingRewards ?? []
        guard pendingAfter.count >= pendingBefore.count,
              Array(pendingAfter.prefix(pendingBefore.count)) == pendingBefore else {
            world = original
            return .failure(.invalidRequest)
        }
        let rewards = Array(pendingAfter.dropFirst(pendingBefore.count))
        world.scavengerHuntPendingRewards = original.scavengerHuntPendingRewards
        let storageReaction: RemoteHouseStorageReaction?
        if case let .houseStock(houseID, kind, quantity, _, _) = acquisition {
            let mood = registerHouseStorageMoodReaction(houseID: houseID, kind: kind, quantity: quantity, take: true)
            storageReaction = remoteHouseStorageReaction(houseID: houseID, mood: mood)
        } else {
            storageReaction = nil
        }
        world.visitorInventory = original.visitorInventory
        let delivery = RemoteVisitorDelivery(requestID: requestID, visitorID: visitorID,
                                              acquisition: acquisition, items: items, rewards: rewards,
                                              storageReaction: storageReaction)
        guard delivery.rewardsAreValid else {
            world = original
            return .failure(.invalidRequest)
        }
        world.remoteVisitorDeliveries = (world.remoteVisitorDeliveries ?? []) +
            [RemoteVisitorDeliveryRecord(delivery: delivery, acknowledged: false)]
        return .success(delivery)
    }

    private func applyRemoteVisitorGift(
        residentID: ID, gifts: [VisitorItem]
    ) -> Result<Void, VisitorCommerceError> {
        guard let personIndex = world.people.firstIndex(where: { $0.id == residentID }) else {
            return .failure(.residentNotFound)
        }
        let resident = world.people[personIndex]
        guard !resident.isDead else { return .failure(.residentDead) }
        guard let houseIndex = world.houses.firstIndex(where: { $0.id == resident.homeID }) else {
            return .failure(.householdNotFound)
        }

        if resident.position == nil && resident.journey == nil {
            guard let updatedHouse = houseByAddingVisitorGifts(gifts, to: world.houses[houseIndex]) else {
                return .failure(.arithmeticOverflow)
            }
            let oldLevel = world.houses[houseIndex].level
            world.houses[houseIndex] = updatedHouse
            if updatedHouse.level > oldLevel {
                resolveLuxuryHouseUpgradeCollision(houseID: updatedHouse.id)
            }
        } else {
            guard let reservation = reserveVisitorItemIDs(nextID: world.nextID, count: gifts.count) else {
                return .failure(.arithmeticOverflow)
            }
            let carriedGifts = gifts.enumerated().map { index, item in
                VisitorItem(id: reservation.start + ID(index), kind: item.kind,
                            foodKind: item.foodKind, foodPoints: item.foodPoints,
                            craftedSubtype: item.craftedSubtype)
            }
            world.nextID = reservation.end
            world.people[personIndex].carriedVisitorGifts =
                (world.people[personIndex].carriedVisitorGifts ?? []) + carriedGifts
        }

        let giftedKinds = Set(gifts.map(\.kind))
        for kind in VisitorItemKind.allCases where giftedKinds.contains(kind) {
            if case .failure = completeScavengerAction(targetID: residentID, key: "gift", itemKind: kind) {
                return .failure(.scavengerRewardUnavailable)
            }
        }
        registerMoodBoost(personID: residentID)
        return .success(())
    }

    public func pendingRemoteVisitorDeliveries(visitorID: String) -> [RemoteVisitorDelivery] {
        (world.remoteVisitorDeliveries ?? []).filter {
            !$0.acknowledged && $0.delivery.visitorID == visitorID
        }.map(\.delivery)
    }

    /// Persist the rejection before treating the visitor's request as finished.
    public func receiveRemoteVisitorRejection(
        _ rejection: RemoteVisitorRejection, sourceID: String, visitorID: String
    ) -> Result<Void, RemoteVisitorDeliveryError> {
        guard !sourceID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !visitorID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              sourceID != visitorID, rejection.visitorID == visitorID else {
            return .failure(.invalidRequest)
        }
        let matches = (world.receivedVisitorRejections ?? []).filter {
            $0.sourceID == sourceID && $0.rejection.requestID == rejection.requestID
        }
        guard matches.count <= 1 else { return .failure(.requestConflict) }
        if let existing = matches.first {
            return existing.rejection == rejection ? .success(()) : .failure(.requestConflict)
        }
        guard !(world.receivedVisitorDeliveries ?? []).contains(where: {
            $0.sourceID == sourceID && $0.delivery.requestID == rejection.requestID
        }) else { return .failure(.requestConflict) }
        let pending = (world.pendingVisitorAcquisitions ?? []).filter { $0.requestID == rejection.requestID }
        guard pending.count == 1, let request = pending.first, request.destinationID == sourceID,
              request.visitorID == visitorID, request.acquisition == rejection.acquisition else {
            return .failure(.invalidRequest)
        }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        if let items = rejection.acquisition.reservedItems {
            guard var inventory = world.visitorInventory else { return .failure(.inventoryUnavailable) }
            let reservedIDs = Set(items.map(\.id))
            guard inventory.allSatisfy({ !reservedIDs.contains($0.id) }),
                  !inventory.count.addingReportingOverflow(items.count).overflow else {
                return .failure(.requestConflict)
            }
            inventory.append(contentsOf: items)
            world.visitorInventory = inventory
        }
        world.pendingVisitorAcquisitions?.removeAll { $0.requestID == rejection.requestID }
        world.receivedVisitorRejections = (world.receivedVisitorRejections ?? []) +
            [ReceivedVisitorRejection(sourceID: sourceID, rejection: rejection)]
        return .success(())
    }

    /// Persist the visitor's receipt before acknowledging it at the source.
    public func receiveRemoteVisitorDelivery(
        _ delivery: RemoteVisitorDelivery, sourceID: String, visitorID: String
    ) -> Result<Void, RemoteVisitorDeliveryError> {
        guard !sourceID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !visitorID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              sourceID != visitorID, delivery.visitorID == visitorID else {
            return .failure(.invalidRequest)
        }
        let matches = (world.receivedVisitorDeliveries ?? []).filter {
            $0.sourceID == sourceID && $0.delivery.requestID == delivery.requestID
        }
        guard matches.count <= 1 else { return .failure(.requestConflict) }
        if let existing = matches.first {
            return existing.delivery == delivery ? .success(()) : .failure(.requestConflict)
        }
        guard !(world.receivedVisitorRejections ?? []).contains(where: {
            $0.sourceID == sourceID && $0.rejection.requestID == delivery.requestID
        }) else { return .failure(.requestConflict) }
        let pending = (world.pendingVisitorAcquisitions ?? []).filter {
            $0.requestID == delivery.requestID
        }
        guard pending.count == 1, let request = pending.first,
              request.destinationID == sourceID, request.visitorID == visitorID,
              request.acquisition == delivery.acquisition else { return .failure(.invalidRequest) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard var inventory = world.visitorInventory else { return .failure(.inventoryUnavailable) }
        guard (!delivery.items.isEmpty || delivery.acquisition.permitsEmptyDelivery),
              delivery.rewardsAreValid,
              delivery.acquisition.matches(delivery.items),
              Set(delivery.items.map(\.id)).count == delivery.items.count,
              delivery.items.allSatisfy({ item in
                  guard item.id > 0,
                        item.craftedSubtype == nil || item.craftedSubtype?.itemKind == item.kind else { return false }
                  if item.kind == .food {
                      let food = item.foodKind ?? .bread
                      return (item.foodPoints ?? 1) == food.pointsPerItem
                  }
                  return item.foodKind == nil && item.foodPoints == nil
              }) else { return .failure(.invalidRequest) }
        var updatedSkillProgress: VisitorSkillProgress?
        if case let .gathering(_, kind) = delivery.acquisition {
            let skill: Skill?
            switch kind {
            case .tree: skill = .woodGathering
            case .iron: skill = .ironGathering
            case .stone: skill = .stoneGathering
            case .plant, .wildAnimal: skill = nil
            }
            if let skill {
                var progress = world.visitorSkillProgress ?? VisitorSkillProgress()
                guard progress.award(skill: skill, items: Balance.visitorGatheringYield,
                                    xpPerItem: Balance.visitorGatheringXPPerItem) else {
                    return .failure(.invalidRequest)
                }
                updatedSkillProgress = progress
            }
        } else if case let .crafting(_, product, _, _, _, _) = delivery.acquisition {
            var progress = world.visitorSkillProgress ?? VisitorSkillProgress()
            guard progress.award(skill: product.visitorSkill, items: 1,
                                 xpPerItem: product.minimumSkill) else {
                return .failure(.invalidRequest)
            }
            updatedSkillProgress = progress
        }
        let rewards = delivery.rewards ?? []
        if !rewards.isEmpty {
            guard scavengerAllocatorIsValid(),
                  Set(inventory.map(\.id)).count == inventory.count,
                  Set(inventory.map(\.id)).isDisjoint(
                    with: (world.scavengerHuntPendingRewards ?? []).flatMap { $0.items.map(\.id) }
                  ) else { return .failure(.invalidRequest) }
        }
        var allocatedCount = delivery.items.count
        for reward in rewards {
            let (withQuest, overflowQuest) = allocatedCount.addingReportingOverflow(1)
            let (total, overflowItems) = withQuest.addingReportingOverflow(reward.quantity)
            guard !overflowQuest, !overflowItems else { return .failure(.arithmeticOverflow) }
            allocatedCount = total
        }
        let reservation = allocatedCount == 0
            ? VisitorIDReservation(start: world.nextID, count: 0)
            : reserveVisitorItemIDs(nextID: world.nextID, count: allocatedCount)
        guard let reservation,
              !inventory.count.addingReportingOverflow(delivery.items.count).overflow else {
            return .failure(.arithmeticOverflow)
        }
        let items = delivery.items.enumerated().map { index, item in
            VisitorItem(id: reservation.start + ID(index), kind: item.kind, foodKind: item.foodKind,
                        foodPoints: item.foodPoints, craftedSubtype: item.craftedSubtype)
        }
        var offset = delivery.items.count
        var pendingRewards = world.scavengerHuntPendingRewards ?? []
        var pendingSettlements = world.pendingRemoteScavengerHuntSearchSettlements ?? []
        let targetID: ID?
        switch delivery.acquisition {
        case .residentGift(let residentID, _): targetID = residentID
        case .gathering(let objectID, _): targetID = objectID
        default: targetID = nil
        }
        for reward in rewards {
            guard let targetID else { return .failure(.invalidRequest) }
            let localQuestID = reservation.start + ID(offset)
            offset += 1
            let rewardItems = reward.items.enumerated().map { index, item in
                VisitorItem(id: reservation.start + ID(offset + index), kind: item.kind,
                            foodKind: item.foodKind, foodPoints: item.foodPoints,
                            craftedSubtype: item.craftedSubtype)
            }
            offset += reward.quantity
            pendingRewards.append(.init(questID: localQuestID, kind: reward.kind,
                                        quantity: reward.quantity, items: rewardItems))
            pendingSettlements.append(.init(
                localRewardQuestID: localQuestID,
                settlement: .init(requestID: delivery.requestID, sourceID: visitorID,
                                  destinationID: sourceID, searchItemID: targetID,
                                  questID: reward.questID, origin: .visitorDelivery)))
        }
        inventory.append(contentsOf: items)
        world.visitorInventory = inventory
        if !rewards.isEmpty {
            world.scavengerHuntPendingRewards = pendingRewards
            world.pendingRemoteScavengerHuntSearchSettlements = pendingSettlements
        }
        if let updatedSkillProgress { world.visitorSkillProgress = updatedSkillProgress }
        world.nextID = reservation.end
        world.pendingVisitorAcquisitions?.removeAll { $0.requestID == delivery.requestID }
        world.receivedVisitorDeliveries = (world.receivedVisitorDeliveries ?? []) +
            [ReceivedVisitorDelivery(sourceID: sourceID, delivery: delivery)]
        return .success(())
    }

    func settleRemoteVisitorDeliveryReward(
        _ settlement: RemoteScavengerHuntSearchSettlement, sourceID: String
    ) -> Result<Void, RemoteScavengerHuntSearchError> {
        var records = world.remoteVisitorDeliveries ?? []
        let indices = records.indices.filter {
            records[$0].delivery.requestID == settlement.requestID &&
                records[$0].delivery.visitorID == sourceID
        }
        guard indices.count == 1, let index = indices.first else { return .failure(.requestConflict) }
        var record = records[index]
        guard let reward = record.delivery.rewards?.first(where: { $0.questID == settlement.questID }) else {
            return .failure(.requestConflict)
        }
        let targetID: ID
        switch record.delivery.acquisition {
        case .residentGift(let id, _), .gathering(let id, _): targetID = id
        default: return .failure(.requestConflict)
        }
        guard targetID == settlement.searchItemID else { return .failure(.requestConflict) }
        if (record.settledRewardQuestIDs ?? []).contains(reward.questID) { return .success(()) }
        if var hunt = world.scavengerHuntState,
           let questIndex = hunt.quests.firstIndex(where: { $0.id == reward.questID }) {
            let quest = hunt.quests[questIndex]
            let matches: Bool
            switch record.delivery.acquisition {
            case .residentGift(_, let items):
                matches = quest.kind == .doAction && quest.targetID == targetID &&
                    quest.targetKey == "gift" && items.contains { $0.kind == quest.itemKind }
            case .gathering:
                matches = quest.kind == .collect && (quest.targetID == nil || quest.targetID == targetID) &&
                    quest.itemKind == reward.kind
            default:
                matches = false
            }
            guard matches, quest.rewardKind == reward.kind, quest.rewardQuantity == reward.quantity else {
                return .failure(.requestConflict)
            }
            hunt.quests[questIndex].isCompleted = true
            hunt.quests[questIndex].rewardGranted = true
            world.scavengerHuntState = hunt
        }
        record.settledRewardQuestIDs = (record.settledRewardQuestIDs ?? []) + [reward.questID]
        records[index] = record
        world.remoteVisitorDeliveries = records
        return .success(())
    }

    /// Retain the acknowledged record so a repeated request cannot execute twice.
    public func acknowledgeRemoteVisitorDelivery(
        requestID: UUID, sourceID: String, localID: String
    ) -> Result<Void, RemoteVisitorDeliveryError> {
        guard !sourceID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !localID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              sourceID != localID else { return .failure(.invalidRequest) }
        let indices = (world.remoteVisitorDeliveries ?? []).indices.filter {
            world.remoteVisitorDeliveries?[$0].delivery.requestID == requestID
        }
        guard indices.count <= 1 else { return .failure(.requestConflict) }
        if let index = indices.first {
            guard world.remoteVisitorDeliveries?[index].delivery.visitorID == sourceID else {
                return .failure(.requestConflict)
            }
            world.remoteVisitorDeliveries?[index].acknowledged = true
            return .success(())
        }

        if (world.completedRemoteVisitorItemTransfers ?? []).contains(requestID) {
            return .success(())
        }
        let requests = (world.pendingVisitorAcquisitions ?? []).filter {
            $0.requestID == requestID
        }
        guard requests.count == 1, let request = requests.first,
              request.visitorID == localID, request.destinationID == sourceID,
              request.acquisition.reservedItems != nil else {
            return .failure(.deliveryNotFound)
        }
        world.pendingVisitorAcquisitions?.removeAll { $0.requestID == requestID }
        world.completedRemoteVisitorItemTransfers =
            (world.completedRemoteVisitorItemTransfers ?? []) + [requestID]
        return .success(())
    }

    /// Apply a visitor-owned deposit once and persist its receipt before acknowledging it.
    public func receiveRemoteVisitorHouseDeposit(
        _ request: RemoteVisitorAcquisitionRequest, sourceID: String, visitorID: String
    ) -> Result<RemoteHouseStorageReaction?, RemoteVisitorDeliveryError> {
        guard !sourceID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !visitorID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              sourceID == visitorID, request.visitorID == visitorID,
              request.destinationID != sourceID, request.acquisition.isValid else {
            return .failure(.invalidRequest)
        }
        let items: [VisitorItem]
        switch request.acquisition {
        case .houseDeposit(_, let deposit), .coopDeposit(_, let deposit):
            items = deposit
        default:
            return .failure(.invalidRequest)
        }
        let receipts = (world.receivedRemoteVisitorDeposits ?? []).filter {
            $0.sourceID == sourceID && $0.request.requestID == request.requestID
        }
        guard receipts.count <= 1 else { return .failure(.requestConflict) }
        if let existing = receipts.first {
            return existing.request == request ? .success(existing.storageReaction) : .failure(.requestConflict)
        }
        let rejections = (world.remoteVisitorRejections ?? []).filter { $0.requestID == request.requestID }
        guard rejections.count <= 1 else { return .failure(.requestConflict) }
        if let rejection = rejections.first {
            guard rejection.visitorID == visitorID, rejection.acquisition == request.acquisition else {
                return .failure(.requestConflict)
            }
            return .failure(.commerce(rejection.error))
        }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        func reject(_ error: VisitorCommerceError) -> Result<RemoteHouseStorageReaction?, RemoteVisitorDeliveryError> {
            let rejection = RemoteVisitorRejection(requestID: request.requestID, visitorID: visitorID,
                                                   acquisition: request.acquisition, error: error)
            world.remoteVisitorRejections = (world.remoteVisitorRejections ?? []) + [rejection]
            return .failure(.commerce(error))
        }
        if world.gameOver { return reject(.gameOver) }
        var priorItemIDs = Set<ID>()
        for receipt in world.receivedRemoteVisitorDeposits ?? [] {
            guard receipt.sourceID == sourceID else { continue }
            switch receipt.request.acquisition {
            case .houseDeposit(_, let priorItems), .coopDeposit(_, let priorItems):
                priorItemIDs.formUnion(priorItems.map(\.id))
            default:
                continue
            }
        }
        guard items.allSatisfy({ !priorItemIDs.contains($0.id) }) else {
            return .failure(.requestConflict)
        }
        let storageReaction: RemoteHouseStorageReaction?
        switch request.acquisition {
        case .houseDeposit(let houseID, _):
            guard let houseIndex = world.houses.firstIndex(where: { $0.id == houseID }) else {
                return reject(.householdNotFound)
            }
            guard let updatedHouse = houseByAddingVisitorGifts(items, to: world.houses[houseIndex]) else {
                return reject(.arithmeticOverflow)
            }
            let oldLevel = world.houses[houseIndex].level
            world.houses[houseIndex] = updatedHouse
            if updatedHouse.level > oldLevel {
                resolveLuxuryHouseUpgradeCollision(houseID: updatedHouse.id)
            }
            let mood = registerHouseStorageMoodReaction(houseID: houseID, kind: items[0].kind,
                                                        quantity: items.count, take: false)
            storageReaction = remoteHouseStorageReaction(houseID: houseID, mood: mood)
        case .coopDeposit(let coopID, _):
            let original = world
            world.visitorInventory = items
            switch visitorDepositCoopFood(coopID: coopID, itemIDs: items.map(\.id)) {
            case .success:
                world.visitorInventory = original.visitorInventory
            case .failure(let error):
                world = original
                return reject(error)
            }
            storageReaction = nil
        default:
            return .failure(.invalidRequest)
        }
        world.receivedRemoteVisitorDeposits = (world.receivedRemoteVisitorDeposits ?? []) +
            [.init(sourceID: sourceID, request: request, storageReaction: storageReaction)]
        return .success(storageReaction)
    }

    private func remoteHouseStorageReaction(houseID: ID, mood: MoodView?) -> RemoteHouseStorageReaction? {
        guard let mood, let house = world.houses.first(where: { $0.id == houseID }) else { return nil }
        let count = world.people.filter {
            !$0.isDead && $0.homeID == houseID && ($0.position == nil || $0.position == house.position)
        }.count
        guard count > 0 else { return nil }
        return RemoteHouseStorageReaction(houseID: houseID, mood: mood, residentCount: count)
    }

    public func cancelRemoteVisitorAcquisition(
        requestID: UUID, visitorID: String
    ) -> Result<Void, RemoteVisitorDeliveryError> {
        let requests = (world.pendingVisitorAcquisitions ?? []).filter {
            $0.requestID == requestID
        }
        guard requests.count == 1, let request = requests.first,
              request.visitorID == visitorID else { return .failure(.invalidRequest) }
        if case .crafting = request.acquisition {
            // The input items remain reserved by the saved crafting action.
        } else if let items = request.acquisition.reservedItems {
            guard var inventory = world.visitorInventory else {
                return .failure(.inventoryUnavailable)
            }
            let reservedIDs = Set(items.map(\.id))
            guard inventory.allSatisfy({ !reservedIDs.contains($0.id) }),
                  !inventory.count.addingReportingOverflow(items.count).overflow else {
                return .failure(.requestConflict)
            }
            inventory.append(contentsOf: items)
            world.visitorInventory = inventory
        }
        if case let .gathering(objectID, kind) = request.acquisition {
            guard world.remoteVisitorGatheringTarget == nil, world.visitorAction == nil else {
                return .failure(.requestConflict)
            }
            world.remoteVisitorGatheringTarget = .init(destinationID: request.destinationID,
                                                       objectID: objectID, kind: kind)
            world.visitorAction = .gathering(.init(objectID: objectID, kind: kind,
                remainingMilliseconds: 0))
            visitorActionRunning = false
        } else if case let .crafting(buildingID, product, skillLevel, buildingLevel, castleLevel, inputs) =
                    request.acquisition {
            guard world.remoteVisitorCraftingTarget == nil, world.visitorAction == nil,
                  let quote = singleItemCraftQuote(product: product, skill: skillLevel,
                                                  buildingLevel: buildingLevel,
                                                  castleLevel: castleLevel) else {
                return .failure(.requestConflict)
            }
            var action = VisitorCraftingAction(buildingID: buildingID, product: product,
                buildingLevel: buildingLevel, castleLevel: castleLevel, reservedInputs: inputs)
            action.skillLevel = skillLevel
            action.elapsedWorkMinutes = quote.durationMinutes
            action.durationMinutes = quote.durationMinutes
            action.requiresNail = quote.requiredNails > 0
            world.remoteVisitorCraftingTarget =
                RemoteVisitorCraftingTarget(destinationID: request.destinationID)
            world.visitorAction = .crafting(action)
            visitorActionRunning = false
        }
        world.pendingVisitorAcquisitions?.removeAll { $0.requestID == requestID }
        return .success(())
    }
}
