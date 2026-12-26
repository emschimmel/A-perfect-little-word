extension GameEngine {
    /// Stage the entire transfer on a copy: overflow must never partially
    /// consume the visitor's inventory or duplicate a resident's gifts.
    func houseByAddingVisitorGifts(_ gifts: [VisitorItem], to original: World.House) -> World.House? {
        var house = original
        func addOne(_ amount: inout Int) -> Bool {
            guard amount >= 0 else { return false }
            let (next, overflow) = amount.addingReportingOverflow(1)
            guard !overflow else { return false }
            amount = next
            return true
        }
        for gift in gifts {
            switch gift.kind {
            case .food:
                let kind = gift.foodKind ?? .bread
                let points = gift.foodPoints ?? 1
                guard points == kind.pointsPerItem else { return nil }
                guard var foods = (house.foodInventory ?? .distributed(house.food))
                        .reconciled(to: house.food),
                      foods.add(points, of: kind), house.food >= 0 else { return nil }
                let (total, overflow) = house.food.addingReportingOverflow(points)
                guard !overflow else { return nil }
                house.food = total
                house.foodInventory = foods
            case .wood: guard addOne(&house.wood) else { return nil }
            case .iron: guard addOne(&house.iron) else { return nil }
            case .stone: guard addOne(&house.stone) else { return nil }
            case .bricks: guard addOne(&house.bricks) else { return nil }
            case .nails: guard addOne(&house.nails) else { return nil }
            case .wool:
                var wool = house.wool ?? 0
                guard addOne(&wool) else { return nil }
                house.wool = wool
            case .shovel, .pencil, .pickaxe, .gun:
                guard let tool = World.ToolKind(rawValue: gift.kind.rawValue),
                      !house.tools.count.addingReportingOverflow(1).overflow else { return nil }
                house.tools.append(tool)
            case .fence, .grindingStone:
                guard let item = World.FarmItem(rawValue: gift.kind.rawValue),
                      !(house.farmItems ?? []).count.addingReportingOverflow(1).overflow else { return nil }
                house.farmItems = (house.farmItems ?? []) + [item]
            case .furniture, .woodDecoration, .ironDecoration, .stoneDecoration:
                guard let product = World.SoldProduct(rawValue: gift.kind.rawValue),
                      gift.craftedSubtype == nil || gift.craftedSubtype?.itemKind == gift.kind,
                      addOne(&house.goods) else { return nil }
                let subtype = gift.craftedSubtype ?? CraftedProductSubtype.defaultSubtype(for: product)
                var amounts = house.identifiedGoods ?? []
                if let index = amounts.firstIndex(where: { $0.product == product && $0.subtype == subtype }) {
                    guard addOne(&amounts[index].quantity) else { return nil }
                } else {
                    amounts.append(.init(product: product, quantity: 1, subtype: subtype))
                }
                house.identifiedGoods = amounts
                _ = house.registerLuxuryAdditions(1) // D-717
            }
        }
        return house
    }

    /// Called on existing carried-stock delivery or on death (D-364).
    /// A failed transfer leaves both household and carried gifts unchanged.
    @discardableResult
    func deliverVisitorGifts(for personIndex: Int, to houseID: ID?) -> Bool {
        let gifts = world.people[personIndex].carriedVisitorGifts ?? []
        guard !gifts.isEmpty else { return true }
        guard let h = world.houses.firstIndex(where: { $0.id == houseID }),
              let updated = houseByAddingVisitorGifts(gifts, to: world.houses[h]) else {
            world.simulationError = "Cannot deliver visitor gifts for resident \(world.people[personIndex].id): household missing or inventory overflow"
            return false
        }
        let oldLevel = world.houses[h].level
        world.houses[h] = updated
        if updated.level > oldLevel { resolveLuxuryHouseUpgradeCollision(houseID: updated.id) } // D-314/D-717
        world.people[personIndex].carriedVisitorGifts = nil
        return true
    }
}
