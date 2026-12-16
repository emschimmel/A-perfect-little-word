public struct VisitorHouseStock: Codable, Hashable, Sendable {
    public struct Amount: Codable, Hashable, Sendable {
        public let kind: VisitorItemKind
        public let quantity: Int
    }
    public let amounts: [Amount]
    public let unidentifiedGoods: Int

    public func quantity(of kind: VisitorItemKind) -> Int {
        amounts.first(where: { $0.kind == kind })?.quantity ?? 0
    }
}

extension World.House {
    var visitorStock: VisitorHouseStock? {
        let house = self
        var counts: [VisitorItemKind: Int] = [
            .food: house.food, .wood: house.wood, .iron: house.iron, .stone: house.stone,
            .bricks: house.bricks, .nails: house.nails
        ]
        for tool in house.tools {
            guard let kind = VisitorItemKind(rawValue: tool.rawValue) else { continue }
            counts[kind, default: 0] += 1
        }
        for item in house.farmItems ?? [] {
            guard let kind = VisitorItemKind(rawValue: item.rawValue) else { continue }
            counts[kind, default: 0] += 1
        }
        var remaining = house.goods
        for item in house.identifiedGoods ?? [] where item.quantity > 0 {
            guard let kind = VisitorItemKind(rawValue: item.product.rawValue),
                  [.furniture, .woodDecoration, .ironDecoration, .stoneDecoration].contains(kind),
                  remaining >= item.quantity else { return nil }
            let (total, overflow) = counts[kind, default: 0].addingReportingOverflow(item.quantity)
            guard !overflow else { return nil }
            counts[kind] = total
            remaining -= item.quantity
        }
        guard remaining >= 0, counts.values.allSatisfy({ $0 >= 0 }) else {
            return nil
        }
        return VisitorHouseStock(amounts: VisitorItemKind.allCases.compactMap { kind in
            guard let count = counts[kind], count > 0 else { return nil }
            return .init(kind: kind, quantity: count)
        }, unidentifiedGoods: remaining)
    }
}

extension GameEngine {
    @discardableResult
    public func visitorTakeHouseStock(houseID: ID, kind: VisitorItemKind,
                                      quantity: Int) -> Result<Void, VisitorCommerceError> {
        guard quantity > 0 else { return .failure(.invalidQuantity) }
        guard let inventory = world.visitorInventory else { return .failure(.inventoryUnavailable) }
        guard let h = world.houses.firstIndex(where: { $0.id == houseID }) else {
            return .failure(.householdNotFound)
        }
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let stock = world.houses[h].visitorStock else { return .failure(.invalidOffer) }
        guard quantity <= stock.quantity(of: kind) else { return .failure(.invalidQuantity) }
        guard world.nextID > 0, let count = ID(exactly: quantity),
              world.nextID <= ID.max - count,
              !inventory.count.addingReportingOverflow(quantity).overflow else {
            return .failure(.arithmeticOverflow)
        }
        var house = world.houses[h]
        switch kind {
        case .food: house.food -= quantity
        case .wood: house.wood -= quantity
        case .iron: house.iron -= quantity
        case .stone: house.stone -= quantity
        case .bricks: house.bricks -= quantity
        case .nails: house.nails -= quantity
        case .shovel, .pencil, .pickaxe, .gun:
            var left = quantity
            house.tools.removeAll { item in
                guard left > 0, item.rawValue == kind.rawValue else { return false }
                left -= 1
                return true
            }
        case .fence, .grindingStone:
            var left = quantity
            var items = house.farmItems ?? []
            items.removeAll { item in
                guard left > 0, item.rawValue == kind.rawValue else { return false }
                left -= 1
                return true
            }
            house.farmItems = items
        case .furniture, .woodDecoration, .ironDecoration, .stoneDecoration:
            var left = quantity
            var items = house.identifiedGoods ?? []
            for index in items.indices where items[index].product.rawValue == kind.rawValue && left > 0 {
                let taken = min(left, items[index].quantity)
                items[index].quantity -= taken
                left -= taken
            }
            items.removeAll { $0.quantity == 0 }
            house.identifiedGoods = items
            house.goods -= quantity
        }
        let items = (0..<quantity).map { VisitorItem(id: world.nextID + ID($0), kind: kind) }
        world.nextID += count
        world.houses[h] = house
        world.visitorInventory!.append(contentsOf: items)
        return .success(())
    }

    @discardableResult
    public func visitorDepositHouseStock(houseID: ID, itemIDs: [ID]) -> Result<Void, VisitorCommerceError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard !itemIDs.isEmpty, Set(itemIDs).count == itemIDs.count else { return .failure(.invalidQuantity) }
        guard let inventory = world.visitorInventory else { return .failure(.inventoryUnavailable) }
        guard let h = world.houses.firstIndex(where: { $0.id == houseID }) else {
            return .failure(.householdNotFound)
        }
        let ids = Set(itemIDs)
        let items = inventory.filter { ids.contains($0.id) }
        guard items.count == ids.count else { return .failure(.itemNotFound) }
        guard let updated = houseByAddingVisitorGifts(items, to: world.houses[h]) else {
            return .failure(.arithmeticOverflow)
        }
        world.houses[h] = updated
        world.visitorInventory = inventory.filter { !ids.contains($0.id) }
        return .success(())
    }
}
