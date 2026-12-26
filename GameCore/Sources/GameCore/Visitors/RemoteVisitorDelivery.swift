import Foundation

public enum RemoteVisitorAcquisition: Codable, Equatable, Sendable {
    case purchase(marketID: ID, stall: Int, sellerID: ID, item: VisitorItemKind,
                  price: Int, quantity: Int, subtype: CraftedProductSubtype?)
    case houseStock(houseID: ID, kind: VisitorItemKind, quantity: Int,
                    foodKind: FoodKind?, subtype: CraftedProductSubtype?)

    fileprivate var isValid: Bool {
        switch self {
        case let .purchase(marketID, stall, sellerID, item, price, quantity, subtype):
            return marketID > 0 && stall >= 0 && sellerID > 0 && price > 0 && quantity > 0 &&
                (subtype == nil || subtype?.itemKind == item)
        case let .houseStock(houseID, kind, quantity, foodKind, subtype):
            return houseID > 0 && quantity > 0 && (kind == .food || foodKind == nil) &&
                (subtype == nil || subtype?.itemKind == kind)
        }
    }

    fileprivate func matches(_ items: [VisitorItem]) -> Bool {
        guard isValid else { return false }
        switch self {
        case let .purchase(_, _, _, kind, _, quantity, subtype):
            return items.count == quantity && items.allSatisfy {
                $0.kind == kind && (subtype == nil || $0.craftedSubtype == subtype)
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
        }
    }
}

public struct RemoteVisitorAcquisitionRequest: Codable, Equatable, Sendable {
    public let requestID: UUID
    public let visitorID: String
    public let destinationID: String
    public let acquisition: RemoteVisitorAcquisition
}

public struct RemoteVisitorDelivery: Codable, Equatable, Sendable {
    public let requestID: UUID
    public let visitorID: String
    public let acquisition: RemoteVisitorAcquisition
    public let items: [VisitorItem]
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
}

struct ReceivedVisitorDelivery: Codable, Sendable {
    var sourceID: String
    var delivery: RemoteVisitorDelivery
}

struct ReceivedVisitorRejection: Codable, Sendable {
    var sourceID: String
    var rejection: RemoteVisitorRejection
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
        }) else { return .failure(.requestConflict) }
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard world.visitorInventory != nil else { return .failure(.inventoryUnavailable) }
        world.pendingVisitorAcquisitions = (world.pendingVisitorAcquisitions ?? []) + [request]
        return .success(request)
    }

    public var pendingRemoteVisitorAcquisitions: [RemoteVisitorAcquisitionRequest] {
        world.pendingVisitorAcquisitions ?? []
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
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }

        let original = world
        world.visitorInventory = []
        let result: Result<Void, VisitorCommerceError>
        switch acquisition {
        case let .purchase(marketID, stall, sellerID, item, price, quantity, subtype):
            result = visitorBuy(marketID: marketID, stall: stall, sellerID: sellerID,
                                expectedItem: item, expectedPrice: price, quantity: quantity,
                                expectedSubtype: subtype).map { _ in () }
        case let .houseStock(houseID, kind, quantity, foodKind, subtype):
            result = visitorTakeHouseStock(houseID: houseID, kind: kind, quantity: quantity,
                                           foodKind: foodKind, craftedSubtype: subtype)
        }
        if case .failure(let error) = result {
            world = original
            let rejection = RemoteVisitorRejection(requestID: requestID, visitorID: visitorID,
                                                   acquisition: acquisition, error: error)
            world.remoteVisitorRejections = (world.remoteVisitorRejections ?? []) + [rejection]
            return .failure(.commerce(error))
        }
        guard let items = world.visitorInventory, !items.isEmpty, acquisition.matches(items) else {
            world = original
            return .failure(.invalidRequest)
        }
        if case let .houseStock(houseID, kind, quantity, _, _) = acquisition {
            _ = registerHouseStorageMoodReaction(houseID: houseID, kind: kind, quantity: quantity, take: true)
        }
        world.visitorInventory = original.visitorInventory
        let delivery = RemoteVisitorDelivery(requestID: requestID, visitorID: visitorID,
                                              acquisition: acquisition, items: items)
        world.remoteVisitorDeliveries = (world.remoteVisitorDeliveries ?? []) +
            [RemoteVisitorDeliveryRecord(delivery: delivery, acknowledged: false)]
        return .success(delivery)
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
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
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
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard var inventory = world.visitorInventory else { return .failure(.inventoryUnavailable) }
        guard !delivery.items.isEmpty, delivery.acquisition.matches(delivery.items),
              Set(delivery.items.map(\.id)).count == delivery.items.count,
              delivery.items.allSatisfy({ item in
                  guard item.id > 0,
                        item.craftedSubtype == nil || item.craftedSubtype?.itemKind == item.kind else { return false }
                  if item.kind == .food {
                      guard let food = item.foodKind else { return false }
                      return item.foodPoints == food.pointsPerItem
                  }
                  return item.foodKind == nil && item.foodPoints == nil
              }) else { return .failure(.invalidRequest) }
        guard let reservation = reserveVisitorItemIDs(nextID: world.nextID, count: delivery.items.count),
              !inventory.count.addingReportingOverflow(delivery.items.count).overflow else {
            return .failure(.arithmeticOverflow)
        }
        let items = delivery.items.enumerated().map { index, item in
            VisitorItem(id: reservation.start + ID(index), kind: item.kind, foodKind: item.foodKind,
                        foodPoints: item.foodPoints, craftedSubtype: item.craftedSubtype)
        }
        inventory.append(contentsOf: items)
        world.visitorInventory = inventory
        world.nextID = reservation.end
        world.pendingVisitorAcquisitions?.removeAll { $0.requestID == delivery.requestID }
        world.receivedVisitorDeliveries = (world.receivedVisitorDeliveries ?? []) +
            [ReceivedVisitorDelivery(sourceID: sourceID, delivery: delivery)]
        return .success(())
    }

    /// Retain the acknowledged record so a repeated request cannot execute twice.
    public func acknowledgeRemoteVisitorDelivery(
        requestID: UUID, visitorID: String
    ) -> Result<Void, RemoteVisitorDeliveryError> {
        let indices = (world.remoteVisitorDeliveries ?? []).indices.filter {
            world.remoteVisitorDeliveries?[$0].delivery.requestID == requestID
        }
        guard indices.count <= 1 else { return .failure(.requestConflict) }
        guard let index = indices.first else { return .failure(.deliveryNotFound) }
        guard world.remoteVisitorDeliveries?[index].delivery.visitorID == visitorID else {
            return .failure(.requestConflict)
        }
        world.remoteVisitorDeliveries?[index].acknowledged = true
        return .success(())
    }
}
