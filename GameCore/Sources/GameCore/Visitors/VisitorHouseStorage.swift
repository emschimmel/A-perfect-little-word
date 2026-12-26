public struct VisitorHouseStock: Codable, Hashable, Sendable {
    public struct Amount: Codable, Hashable, Sendable {
        public let kind: VisitorItemKind
        public let quantity: Int
    }
    public struct CraftedAmount: Codable, Hashable, Sendable {
        public let subtype: CraftedProductSubtype
        public let quantity: Int
    }
    public let amounts: [Amount]
    public let unidentifiedGoods: Int
    public let foodInventory: FoodInventory?
    public let craftedAmounts: [CraftedAmount]?

    public init(amounts: [Amount], unidentifiedGoods: Int, foodInventory: FoodInventory? = nil,
                craftedAmounts: [CraftedAmount]? = nil) {
        self.amounts = amounts
        self.unidentifiedGoods = unidentifiedGoods
        self.foodInventory = foodInventory
        self.craftedAmounts = craftedAmounts
    }

    public func quantity(of kind: VisitorItemKind) -> Int {
        amounts.first(where: { $0.kind == kind })?.quantity ?? 0
    }
}

extension World.House {
    var visitorStock: VisitorHouseStock? {
        let house = self
        var counts: [VisitorItemKind: Int] = [
            .food: house.food, .wood: house.wood, .iron: house.iron, .stone: house.stone,
            .bricks: house.bricks, .nails: house.nails, .wool: house.wool ?? 0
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
        let foods = (house.foodInventory ?? .distributed(house.food))
            .reconciled(to: house.food)
        guard let foods else { return nil }
        let craftedAmounts = CraftedProductSubtype.allCases.compactMap { subtype -> VisitorHouseStock.CraftedAmount? in
            let count = (house.identifiedGoods ?? []).filter { $0.subtype == subtype }.reduce(0) { $0 + $1.quantity }
            return count > 0 ? .init(subtype: subtype, quantity: count) : nil
        }
        return VisitorHouseStock(amounts: VisitorItemKind.allCases.compactMap { kind in
            guard let count = counts[kind], count > 0 else { return nil }
            return .init(kind: kind, quantity: count)
        }, unidentifiedGoods: remaining, foodInventory: foods, craftedAmounts: craftedAmounts)
    }
}

extension GameEngine {
    @discardableResult
    public func visitorTakeHouseStock(houseID: ID, kind: VisitorItemKind,
                                      quantity: Int, foodKind: FoodKind? = nil,
                                      craftedSubtype: CraftedProductSubtype? = nil) -> Result<Void, VisitorCommerceError> {
        guard quantity > 0 else { return .failure(.invalidQuantity) }
        guard let inventory = world.visitorInventory else { return .failure(.inventoryUnavailable) }
        guard let h = world.houses.firstIndex(where: { $0.id == houseID }) else {
            return .failure(.householdNotFound)
        }
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let stock = world.houses[h].visitorStock else { return .failure(.invalidOffer) }
        guard quantity <= stock.quantity(of: kind) else { return .failure(.invalidQuantity) }
        var house = world.houses[h]
        var selectedFoodInventory: FoodInventory?
        var updatedCompositionRNG: SplitMix64?
        var selectedSubtypes: [CraftedProductSubtype?] = []
        switch kind {
        case .food:
            guard var foods = houseFoodInventory(at: h) else { return .failure(.invalidOffer) }
            if let foodKind {
                guard quantity % foodKind.pointsPerItem == 0,
                      foods.remove(quantity, of: foodKind) else { return .failure(.invalidQuantity) }
                selectedFoodInventory = FoodInventory(amounts: quantity > 0
                    ? [FoodAmount(kind: foodKind, quantity: quantity)] : [])
            } else {
                var rng = world.foodCompositionRNG ?? SplitMix64(seed: world.seed ^ 0x464F_4F44_5459_5045)
                guard let removed = foods.transferWholeItems(quantity, using: &rng) else {
                    return .failure(.invalidQuantity)
                }
                selectedFoodInventory = removed
                updatedCompositionRNG = rng
            }
            house.food -= quantity
            house.foodInventory = foods
        case .wood: house.wood -= quantity
        case .iron: house.iron -= quantity
        case .stone: house.stone -= quantity
        case .bricks: house.bricks -= quantity
        case .nails: house.nails -= quantity
        case .wool: house.wool = (house.wool ?? 0) - quantity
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
            guard craftedSubtype == nil || craftedSubtype?.itemKind == kind else { return .failure(.invalidQuantity) }
            var left = quantity
            var items = house.identifiedGoods ?? []
            for index in items.indices where items[index].product.rawValue == kind.rawValue && left > 0 &&
                (craftedSubtype == nil || items[index].subtype == craftedSubtype) {
                let taken = min(left, items[index].quantity)
                items[index].quantity -= taken
                left -= taken
                selectedSubtypes.append(contentsOf: repeatElement(items[index].subtype, count: taken))
            }
            guard left == 0 else { return .failure(.invalidQuantity) }
            items.removeAll { $0.quantity == 0 }
            house.identifiedGoods = items
            house.goods -= quantity
            house.registerLuxuryRemovals(quantity) // D-717
        }
        let itemCount = selectedFoodInventory.map { food in
            food.amounts.reduce(0) { $0 + $1.quantity / $1.kind.pointsPerItem }
        } ?? quantity
        guard let count = ID(exactly: itemCount),
              visitorIDRangeAvailable(nextID: world.nextID, count: count),
              !inventory.count.addingReportingOverflow(itemCount).overflow else {
            return .failure(.arithmeticOverflow)
        }
        let items: [VisitorItem]
        if kind == .food, let selectedFoodInventory {
            var offset = 0
            items = selectedFoodInventory.amounts.flatMap { amount in
                let points = amount.kind.pointsPerItem
                return (0..<(amount.quantity / points)).map { _ in
                    defer { offset += 1 }
                    return VisitorItem(id: world.nextID + ID(offset), kind: .food, foodKind: amount.kind,
                                       foodPoints: points)
                }
            }
        } else {
            items = (0..<quantity).map {
                VisitorItem(id: world.nextID + ID($0), kind: kind,
                            craftedSubtype: selectedSubtypes.isEmpty ? nil : selectedSubtypes[$0])
            }
        }
        world.nextID += count
        world.houses[h] = house
        world.visitorInventory!.append(contentsOf: items)
        if let updatedCompositionRNG { world.foodCompositionRNG = updatedCompositionRNG }
        return .success(())
    }

    @discardableResult
    public func visitorDepositHouseStock(houseID: ID, itemIDs: [ID]) -> Result<Void, VisitorCommerceError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard validVisitorItemSelection(itemIDs) else { return .failure(.invalidQuantity) }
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
        let oldLevel = world.houses[h].level
        world.houses[h] = updated
        if updated.level > oldLevel { resolveLuxuryHouseUpgradeCollision(houseID: updated.id) } // D-314/D-717
        world.visitorInventory = inventory.filter { !ids.contains($0.id) }
        return .success(())
    }
}
