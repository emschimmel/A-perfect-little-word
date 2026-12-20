extension GameEngine {
    @discardableResult
    public func visitorTakeCoopFood(coopID: ID, quantity: Int) -> Result<Void, VisitorCommerceError> {
        guard quantity > 0 else { return .failure(.invalidQuantity) }
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let inventory = world.visitorInventory else { return .failure(.inventoryUnavailable) }
        guard let c = world.coops.firstIndex(where: { $0.buildingID == coopID }),
              world.buildings.contains(where: { $0.id == coopID && $0.type == .chickenCoop }) else {
            return .failure(.invalidOffer)
        }
        let stock = world.coops[c].foodStock ?? 0
        guard stock >= 0 else { return .failure(.invalidOffer) }
        guard quantity <= stock else { return .failure(.invalidQuantity) }
        guard world.nextID > 0, let count = ID(exactly: quantity),
              world.nextID <= ID.max - count,
              !inventory.count.addingReportingOverflow(quantity).overflow else {
            return .failure(.arithmeticOverflow)
        }
        let items = (0..<quantity).map { VisitorItem(id: world.nextID + ID($0), kind: .food) }
        world.nextID += count
        world.coops[c].foodStock = stock - quantity
        world.visitorInventory!.append(contentsOf: items)
        return .success(())
    }

    @discardableResult
    public func visitorDepositCoopFood(coopID: ID, itemIDs: [ID]) -> Result<Void, VisitorCommerceError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard !itemIDs.isEmpty, Set(itemIDs).count == itemIDs.count else { return .failure(.invalidQuantity) }
        guard let inventory = world.visitorInventory else { return .failure(.inventoryUnavailable) }
        guard let c = world.coops.firstIndex(where: { $0.buildingID == coopID }),
              world.buildings.contains(where: { $0.id == coopID && $0.type == .chickenCoop }) else {
            return .failure(.invalidOffer)
        }
        let ids = Set(itemIDs)
        let items = inventory.filter { ids.contains($0.id) }
        guard items.count == ids.count else { return .failure(.itemNotFound) }
        guard items.allSatisfy({ $0.kind == .food }) else { return .failure(.invalidOffer) }
        let stock = world.coops[c].foodStock ?? 0
        let (updated, overflow) = stock.addingReportingOverflow(items.count)
        guard stock >= 0, !overflow else { return .failure(.arithmeticOverflow) }
        world.coops[c].foodStock = updated
        world.visitorInventory = inventory.filter { !ids.contains($0.id) }
        return .success(())
    }
}
