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
        let foods = world.coops[c].foodInventory ?? FoodInventory(amounts: stock > 0
            ? [FoodAmount(kind: .chickenLegs, quantity: stock)] : [])
        guard stock >= 0, foods.isValid, foods.total == stock,
              foods.amounts.allSatisfy({ $0.kind == .chickenLegs }),
              foods.quantity(of: .chickenLegs) == stock else { return .failure(.invalidOffer) }
        guard quantity <= stock else { return .failure(.invalidQuantity) }
        guard world.nextID > 0, let count = ID(exactly: quantity),
              world.nextID <= ID.max - count,
              !inventory.count.addingReportingOverflow(quantity).overflow else {
            return .failure(.arithmeticOverflow)
        }
        let items = (0..<quantity).map {
            VisitorItem(id: world.nextID + ID($0), kind: .food, foodKind: .chickenLegs)
        }
        world.nextID += count
        guard takeCoopFood(quantity, kind: .chickenLegs, coop: c) else {
            return .failure(.invalidOffer)
        }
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
        guard items.allSatisfy({ $0.kind == .food && ($0.foodKind == .chickenLegs || $0.foodKind == nil) }) else {
            return .failure(.invalidOffer)
        }
        let stock = world.coops[c].foodStock ?? 0
        let (updated, overflow) = stock.addingReportingOverflow(items.count)
        guard stock >= 0, !overflow else { return .failure(.arithmeticOverflow) }
        guard addCoopFood(items.count, kind: .chickenLegs, coop: c),
              world.coops[c].foodStock == updated else { return .failure(.invalidOffer) }
        world.visitorInventory = inventory.filter { !ids.contains($0.id) }
        return .success(())
    }
}
