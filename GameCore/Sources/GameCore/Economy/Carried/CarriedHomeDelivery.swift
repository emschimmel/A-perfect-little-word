extension GameEngine {
    /// Validate and deliver job-dependent and separately typed carried stock
    /// together. The caller operates on an isolated arrival transaction.
    func deliverOrdinaryCarriedProperty(_ i: Int, houseIndex h: Int) -> Bool {
        let person = world.people[i]
        var house = world.houses[h]
        func add(_ value: inout Int, _ amount: Int) -> Bool {
            guard value >= 0, amount >= 0 else { return false }
            let (next, overflow) = value.addingReportingOverflow(amount)
            guard !overflow else { return false }
            value = next
            return true
        }
        func addProduct(_ product: World.SoldProduct, _ amount: Int,
                        subtype suppliedSubtype: CraftedProductSubtype? = nil) -> Bool {
            if product == .nails { return add(&house.nails, amount) }
            guard add(&house.goods, amount) else { return false }
            let subtype = suppliedSubtype ?? CraftedProductSubtype.defaultSubtype(for: product)
            var identified = house.identifiedGoods ?? []
            if let index = identified.firstIndex(where: { $0.product == product && $0.subtype == subtype }) {
                guard add(&identified[index].quantity, amount) else { return false }
            } else if amount > 0 {
                identified.append(.init(product: product, quantity: amount, subtype: subtype))
            }
            house.identifiedGoods = identified
            return true
        }
        func addTools(_ tool: World.ToolKind, _ amount: Int) -> Bool {
            guard amount >= 0, !house.tools.count.addingReportingOverflow(amount).overflow else { return false }
            house.tools.append(contentsOf: repeatElement(tool, count: amount))
            return true
        }
        func addFarmItems(_ item: World.FarmItem, _ amount: Int) -> Bool {
            var items = house.farmItems ?? []
            guard amount >= 0, !items.count.addingReportingOverflow(amount).overflow else { return false }
            items.append(contentsOf: repeatElement(item, count: amount))
            house.farmItems = items
            return true
        }
        let amount = person.carriedAmount
        guard amount >= 0 else { return false }
        switch person.carriedResource {
        case .food:
            guard var foods = (house.foodInventory ?? .distributed(house.food))
                    .reconciled(to: house.food),
                  let carried = carriedFoodInventory(for: i),
                  foods.add(carried), add(&house.food, amount) else { return false }
            house.foodInventory = foods
        case .wood: guard add(&house.wood, amount) else { return false }
        case .iron: guard add(&house.iron, amount) else { return false }
        case .stone: guard add(&house.stone, amount) else { return false }
        case .luxury:
            if let item = person.job?.productFarmItem {
                guard addFarmItems(item, amount) else { return false }
            } else if let tool = person.job?.productTool {
                guard addTools(tool, amount) else { return false }
            } else if let product = person.job?.product {
                guard product == .bricks ? add(&house.bricks, amount) : addProduct(product, amount) else { return false }
            } else if person.job?.kind == .craftIron && (person.job?.skill ?? 0) >= Balance.nailsMinimumSkill {
                guard add(&house.nails, amount) else { return false }
            } else if person.job?.kind == .craftStone && (person.job?.skill ?? 0) >= Balance.brickCraftMinimumSkill {
                guard add(&house.bricks, amount) else { return false }
            } else {
                guard add(&house.goods, amount) else { return false }
            }
        case nil: guard amount == 0 else { return false }
        }
        if let fruit = person.carriedFruit {
            guard fruit.isValid,
                  fruit.amounts.allSatisfy({ [.apple, .pear].contains($0.kind) &&
                      $0.quantity % Balance.fruitFoodPoints == 0 }),
                  var foods = (house.foodInventory ?? .distributed(house.food)).reconciled(to: house.food),
                  foods.add(fruit), add(&house.food, fruit.total) else { return false }
            house.foodInventory = foods
        }
        guard add(&house.bricks, person.carriedBricks),
              add(&house.wood, person.carriedUpgradeWood ?? 0),
              add(&house.iron, person.carriedUpgradeIron ?? 0),
              add(&house.stone, person.carriedCraftStone ?? 0),
              !house.tools.count.addingReportingOverflow(person.carriedTools.count).overflow
        else { return false }
        var wool = house.wool ?? 0
        guard add(&wool, person.carriedWool ?? 0) else { return false }
        house.wool = wool
        house.tools.append(contentsOf: person.carriedTools)
        var items = house.farmItems ?? []
        let carriedItems = person.carriedFarmItems ?? []
        guard !items.count.addingReportingOverflow(carriedItems.count).overflow else { return false }
        items.append(contentsOf: carriedItems)
        house.farmItems = items
        for item in person.carriedProducts ?? [] {
            guard item.quantity > 0, addProduct(item.product, item.quantity, subtype: item.subtype) else { return false }
        }
        world.houses[h] = house
        world.people[i].carriedResource = nil
        world.people[i].carriedAmount = 0
        world.people[i].carriedFoodInventory = nil
        world.people[i].carriedWool = nil
        world.people[i].carriedFruit = nil
        world.people[i].carriedTools = []
        world.people[i].carriedBricks = 0
        world.people[i].carriedUpgradeWood = nil
        world.people[i].carriedUpgradeIron = nil
        world.people[i].carriedCraftStone = nil
        world.people[i].carriedFarmItems = nil
        world.people[i].carriedProducts = nil
        return true
    }
}
