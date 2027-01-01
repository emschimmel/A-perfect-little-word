extension GameEngine {
    private static let foodCompositionSeed: UInt64 = 0x464F_4F44_5459_5045

    func migrateFoodInventories() {
        world.foodCompositionRNG = world.foodCompositionRNG ??
            SplitMix64(seed: world.seed ^ Self.foodCompositionSeed)

        for index in world.houses.indices {
            let house = world.houses[index]
            guard let inventory = migratedFoodInventory(
                house.foodInventory, total: house.food,
                offset: Int(truncatingIfNeeded: house.id), location: "house \(house.id)"
            ) else { return }
            world.houses[index].foodInventory = inventory
        }
        guard let queenInventory = migratedFoodInventory(
            world.queenFoodInventory, total: world.queenFood, location: "queen"
        ) else { return }
        world.queenFoodInventory = queenInventory

        for index in world.buildings.indices {
            guard [.farmPlants, .farmAnimals].contains(world.buildings[index].type) else { continue }
            let stock = world.buildings[index].farmStock ?? 0
            world.buildings[index].farmStock = stock
            let fallback = world.buildings[index].farmType?.foodKind ?? .bread
            guard let inventory = migratedFoodInventory(
                world.buildings[index].farmFoodInventory, total: stock,
                missingKind: fallback, location: "farm \(world.buildings[index].id)"
            ) else { return }
            world.buildings[index].farmFoodInventory = inventory
        }
        for index in world.coops.indices {
            let stock = world.coops[index].foodStock ?? 0
            guard let inventory = migratedFoodInventory(
                world.coops[index].foodInventory, total: stock,
                missingKind: .chickenLegs, location: "coop \(world.coops[index].buildingID)"
            ), inventory.amounts.allSatisfy({ $0.kind == .chickenLegs }) else {
                world.simulationError = "Invalid chicken-leg inventory in coop \(world.coops[index].buildingID)."
                return
            }
            world.coops[index].foodInventory = inventory
        }
        for index in world.people.indices {
            let person = world.people[index]
            if person.carriedResource == .food, person.carriedAmount > 0 {
                let fallback = carriedFoodKind(for: person) ?? .bread
                guard let inventory = migratedFoodInventory(
                    person.carriedFoodInventory, total: person.carriedAmount,
                    missingKind: fallback, location: "resident \(person.id)"
                ) else { return }
                world.people[index].carriedFoodInventory = inventory
            } else if person.carriedAmount == 0 || person.carriedResource != .food {
                world.people[index].carriedFoodInventory = nil
            }
            if var settlement = person.residentFarmSettlement {
                guard let inventory = migratedFoodInventory(
                    settlement.carriedFoodInventory, total: settlement.carriedFood,
                    offset: Int(truncatingIfNeeded: person.id), location: "resident settlement \(person.id)"
                ) else { return }
                settlement.carriedFoodInventory = inventory
                world.people[index].residentFarmSettlement = settlement
            }
            var properties = person.marketPropertyBundles
            for propertyIndex in properties.indices {
                var property = properties[propertyIndex]
                let food = property.goods.first(where: { $0.product == .food })?.quantity ?? 0
                if food > 0 {
                    guard let inventory = migratedFoodInventory(
                        property.foodInventory, total: food,
                        offset: Int(truncatingIfNeeded: person.id), location: "market property for resident \(person.id)"
                    ) else { return }
                    property.foodInventory = inventory
                }
                properties[propertyIndex] = property
            }
            world.people[index].marketPropertyBundles = properties
        }
        if var marketDays = world.marketDays {
            for dayIndex in marketDays.indices {
                for offerIndex in marketDays[dayIndex].offers.indices
                    where marketDays[dayIndex].offers[offerIndex].resource == .food {
                    let offer = marketDays[dayIndex].offers[offerIndex]
                    guard let food = migratedFoodInventory(
                        offer.foodInventory, total: offer.remaining,
                        offset: Int(truncatingIfNeeded: offer.sellerID), location: "market offer \(offer.sellerID)"
                    ) else { return }
                    marketDays[dayIndex].offers[offerIndex].foodInventory = food
                    marketDays[dayIndex].offers[offerIndex].foodKind =
                        food.amounts.count == 1 ? food.amounts.first?.kind : nil
                }
                let day = marketDays[dayIndex]
                if day.queenFood != 0 || day.queenFoodInventory != nil {
                    guard let queenInventory = migratedFoodInventory(
                        day.queenFoodInventory, total: day.queenFood,
                        location: "market-day queen stock"
                    ) else { return }
                    marketDays[dayIndex].queenFoodInventory = queenInventory
                }
            }
            world.marketDays = marketDays
        }
        func migrateItems(_ items: [VisitorItem]) -> [VisitorItem]? {
            var replacement: [Int: VisitorItem] = [:]
            var removed: Set<Int> = []
            for kind in [FoodKind.eggs, .apple, .pear] {
                let indices = items.indices.filter {
                    items[$0].kind == .food && items[$0].foodKind == kind &&
                        (items[$0].foodPoints ?? 1) == 1
                }
                for (offset, index) in indices.enumerated() {
                    let groupStart = (offset / kind.pointsPerItem) * kind.pointsPerItem
                    if groupStart + kind.pointsPerItem <= indices.count {
                        if offset == groupStart {
                            replacement[index] = VisitorItem(id: items[index].id, kind: .food,
                                                             foodKind: kind, foodPoints: kind.pointsPerItem)
                        } else {
                            removed.insert(index)
                        }
                    } else {
                        replacement[index] = VisitorItem(id: items[index].id, kind: .food,
                                                         foodKind: .bread, foodPoints: items[index].foodPoints)
                    }
                }
            }
            guard items.allSatisfy({ item in
                guard item.kind == .food, let kind = item.foodKind, kind.pointsPerItem > 1 else { return true }
                return (item.foodPoints ?? 1) == 1 || item.foodPoints == kind.pointsPerItem
            }) else { return nil }
            return items.indices.compactMap { removed.contains($0) ? nil : (replacement[$0] ?? items[$0]) }
        }
        if let inventory = world.visitorInventory {
            guard let migrated = migrateItems(inventory) else {
                world.simulationError = "Invalid saved visitor food item."
                return
            }
            world.visitorInventory = migrated
        }
        for index in world.people.indices {
            guard let gifts = world.people[index].carriedVisitorGifts else { continue }
            guard let migrated = migrateItems(gifts) else {
                world.simulationError = "Invalid saved visitor gift for resident \(world.people[index].id)."
                return
            }
            world.people[index].carriedVisitorGifts = migrated
        }
        if let rewards = world.scavengerHuntPendingRewards {
            var migrated: [ScavengerHuntPendingReward] = []
            for reward in rewards {
                guard reward.items.count == reward.quantity,
                      let items = migrateItems(reward.items) else {
                    world.simulationError = "Invalid saved scavenger reward food item."
                    return
                }
                migrated.append(.init(questID: reward.questID, kind: reward.kind,
                                      quantity: items.count, items: items))
                if items.count != reward.quantity,
                   let index = world.scavengerHuntState?.quests.firstIndex(where: { $0.id == reward.questID }) {
                    world.scavengerHuntState?.quests[index].rewardQuantity = items.count
                }
            }
            world.scavengerHuntPendingRewards = migrated
        }
        world.foodWholeItemMigrationVersion = 1
    }

    /// Recover saves stopped before the missing `farmStock` default was
    /// applied to already-typed legacy farms. Only clear the stored error
    /// when every farm's stock, inventory and claims are consistent.
    func recoverLegacyFarmStockFailure() {
        guard world.failure?.hasPrefix("Farm food inventory overflow at building ") == true else { return }
        let consistent = world.buildings.allSatisfy { building in
            guard [.farmPlants, .farmAnimals].contains(building.type) else { return true }
            guard let stock = building.farmStock, stock >= 0, stock < Int.max / 2,
                  let food = inventory(building.farmFoodInventory, total: stock,
                                       fallback: building.farmType?.foodKind ?? .bread),
                  food.total == stock else { return false }
            let claims = building.farmFoodClaims ?? []
            guard Set(claims.map(\.houseID)).count == claims.count else { return false }
            var unclaimed = food
            for claim in claims {
                guard claim.houseID > 0, claim.inventory.isValid else { return false }
                for entry in claim.inventory.amounts {
                    guard unclaimed.remove(entry.quantity, of: entry.kind) else { return false }
                }
            }
            let wool = building.farmWool ?? 0
            let remainder = building.farmWoolRemainder ?? 0
            return wool >= 0 && (0..<Balance.sheepFoodPerWool).contains(remainder)
        }
        guard consistent else { return }
        world.simulationError = nil
    }

    private func migratedFoodInventory(
        _ stored: FoodInventory?,
        total: Int,
        missingKind: FoodKind? = nil,
        offset: Int = 0,
        location: String
    ) -> FoodInventory? {
        guard total >= 0 else {
            world.simulationError = "Negative food total in \(location)."
            return nil
        }
        let candidate: FoodInventory?
        if let stored {
            candidate = stored.reconciled(to: total, addingMissingAs: missingKind ?? .bread)
        } else if let missingKind {
            candidate = FoodInventory(amounts: total > 0 ? [FoodAmount(kind: missingKind, quantity: total)] : [])
        } else {
            candidate = .distributed(total, offset: offset)
        }
        // Normalize older saves even when their earlier egg migration ran.
        guard let normalized = candidate?.normalizingLegacyWholeItems() else {
            world.simulationError = "Invalid food inventory in \(location)."
            return nil
        }
        return normalized
    }

    private func carriedFoodKind(for person: World.Person) -> FoodKind? {
        guard let job = person.job else { return nil }
        switch job.kind {
        case .hunting: return .meat
        case .plant: return .vegetables
        case .farm:
            return world.buildings.first(where: { $0.id == job.buildingID })?.farmType?.foodKind
        default: return nil
        }
    }

    private func inventory(_ stored: FoodInventory?, total: Int,
                          fallback: FoodKind = .bread, offset: Int = 0) -> FoodInventory? {
        guard total >= 0 else { return nil }
        if let stored {
            return stored.reconciled(to: total, addingMissingAs: fallback)
        }
        return .distributed(total, offset: offset)
    }

    func houseFoodInventory(at index: Int) -> FoodInventory? {
        guard world.houses.indices.contains(index) else { return nil }
        let house = world.houses[index]
        return inventory(house.foodInventory, total: house.food, offset: Int(truncatingIfNeeded: house.id))
    }

    func carriedFoodInventory(for personIndex: Int) -> FoodInventory? {
        guard world.people.indices.contains(personIndex) else { return nil }
        let person = world.people[personIndex]
        guard person.carriedAmount >= 0,
              person.carriedResource == .food || person.carriedAmount == 0 else { return nil }
        return inventory(person.carriedFoodInventory, total: person.carriedAmount,
                         offset: Int(truncatingIfNeeded: person.id))
    }

    @discardableResult
    func addCarriedFood(_ added: FoodInventory, to personIndex: Int) -> Bool {
        guard added.isValid, world.people.indices.contains(personIndex),
              let amount = Int(exactly: added.total),
              let carried = carriedFoodInventory(for: personIndex),
              !world.people[personIndex].carriedAmount.addingReportingOverflow(amount).overflow else { return false }
        var updated = carried
        guard updated.add(added) else { return false }
        world.people[personIndex].carriedResource = .food
        world.people[personIndex].carriedAmount += amount
        world.people[personIndex].carriedFoodInventory = updated
        return true
    }

    @discardableResult
    func addCarriedFood(_ amount: Int, of kind: FoodKind, to personIndex: Int) -> Bool {
        guard amount >= 0 else { return false }
        return addCarriedFood(FoodInventory(amounts: amount > 0
            ? [FoodAmount(kind: kind, quantity: amount)] : []), to: personIndex)
    }

    @discardableResult
    func addFood(_ amount: Int, of kind: FoodKind, toHouse index: Int) -> Bool {
        guard amount >= 0, world.houses.indices.contains(index),
              var stock = houseFoodInventory(at: index),
              !world.houses[index].food.addingReportingOverflow(amount).overflow,
              stock.add(amount, of: kind) else { return false }
        world.houses[index].food += amount
        world.houses[index].foodInventory = stock
        return true
    }

    @discardableResult
    func addFood(_ added: FoodInventory, toHouse index: Int) -> Bool {
        guard added.isValid, world.houses.indices.contains(index),
              var stock = houseFoodInventory(at: index),
              let amount = Int(exactly: added.total),
              !world.houses[index].food.addingReportingOverflow(amount).overflow,
              stock.add(added) else { return false }
        world.houses[index].food += amount
        world.houses[index].foodInventory = stock
        return true
    }

    @discardableResult
    func removeFood(_ amount: Int, of kind: FoodKind, fromHouse index: Int) -> Bool {
        guard amount >= 0, world.houses.indices.contains(index),
              world.houses[index].food >= amount,
              var stock = houseFoodInventory(at: index),
              stock.remove(amount, of: kind) else { return false }
        world.houses[index].food -= amount
        world.houses[index].foodInventory = stock
        return true
    }

    func consumeFood(_ amount: Int, fromHouse index: Int) -> FoodInventory? {
        guard amount >= 0, world.houses.indices.contains(index),
              world.houses[index].food >= amount,
              var stock = houseFoodInventory(at: index) else { return nil }
        var rng = world.foodCompositionRNG ?? SplitMix64(seed: world.seed ^ Self.foodCompositionSeed)
        guard let consumed = stock.consumeWholeItems(amount, using: &rng) else { return nil }
        world.houses[index].food -= consumed.total
        world.houses[index].foodInventory = stock
        world.foodCompositionRNG = rng
        return consumed
    }

    func consumeExactFood(_ amount: Int, fromHouse index: Int) -> FoodInventory? {
        guard amount >= 0, world.houses.indices.contains(index),
              world.houses[index].food >= amount,
              var stock = houseFoodInventory(at: index) else { return nil }
        var rng = world.foodCompositionRNG ?? SplitMix64(seed: world.seed ^ Self.foodCompositionSeed)
        guard let consumed = stock.transferWholeItems(amount, using: &rng) else { return nil }
        world.houses[index].food -= consumed.total
        world.houses[index].foodInventory = stock
        world.foodCompositionRNG = rng
        return consumed
    }

    @discardableResult
    func addFood(_ amount: Int, of kind: FoodKind) -> Bool {
        guard amount >= 0, var stock = inventory(world.queenFoodInventory, total: world.queenFood),
              !world.queenFood.addingReportingOverflow(amount).overflow,
              stock.add(amount, of: kind) else { return false }
        world.queenFood += amount
        world.queenFoodInventory = stock
        return true
    }

    func consumeQueenFood(_ amount: Int) -> FoodInventory? {
        guard amount >= 0, world.queenFood >= amount,
              var stock = inventory(world.queenFoodInventory, total: world.queenFood) else { return nil }
        var rng = world.foodCompositionRNG ?? SplitMix64(seed: world.seed ^ Self.foodCompositionSeed)
        guard let consumed = stock.consumeWholeItems(amount, using: &rng) else { return nil }
        world.queenFood -= consumed.total
        world.queenFoodInventory = stock
        world.foodCompositionRNG = rng
        return consumed
    }

    @discardableResult
    func addFood(_ added: FoodInventory) -> Bool {
        guard added.isValid, let amount = Int(exactly: added.total),
              var stock = inventory(world.queenFoodInventory, total: world.queenFood),
              !world.queenFood.addingReportingOverflow(amount).overflow,
              stock.add(added) else { return false }
        world.queenFood += amount
        world.queenFoodInventory = stock
        return true
    }

    @discardableResult
    func addFarmFood(_ amount: Int, building index: Int, person: Int) -> Bool {
        guard amount >= 0, world.buildings.indices.contains(index),
              world.people.indices.contains(person), let homeID = world.people[person].homeID,
              world.houses.contains(where: { $0.id == homeID }),
              let current = world.buildings[index].farmStock,
              farmCollectibleFood(building: index, houseID: homeID) != nil else { return false }
        let building = world.buildings[index]
        let oldRemainder = building.farmWoolRemainder ?? 0
        let oldWool = building.farmWool ?? 0
        guard oldWool >= 0, (0..<Balance.sheepFoodPerWool).contains(oldRemainder) else { return false }
        var wool = oldWool
        var remainder = oldRemainder
        if building.farmType == .sheep {
            let (total, overflow) = oldRemainder.addingReportingOverflow(amount)
            guard !overflow else { return false }
            let (newWool, woolOverflow) = oldWool.addingReportingOverflow(total / Balance.sheepFoodPerWool)
            guard !woolOverflow else { return false }
            wool = newWool
            remainder = total % Balance.sheepFoodPerWool
        }
        let kind = world.buildings[index].farmType?.foodKind ?? .bread
        guard var stock = inventory(world.buildings[index].farmFoodInventory, total: current, fallback: kind) else { return false }
        var claims = building.farmFoodClaims ?? []
        if let claim = claims.firstIndex(where: { $0.houseID == homeID }) {
            guard claims[claim].inventory.add(amount, of: kind) else { return false }
        } else if amount > 0 {
            claims.append(.init(houseID: homeID, inventory: FoodInventory(amounts: [.init(kind: kind, quantity: amount)])))
            claims.sort { $0.houseID < $1.houseID }
        }
        guard !current.addingReportingOverflow(amount).overflow,
              stock.add(amount, of: kind) else { return false }
        world.buildings[index].farmStock = current + amount
        world.buildings[index].farmFoodInventory = stock
        world.buildings[index].farmFoodClaims = claims
        world.buildings[index].farmWool = wool
        world.buildings[index].farmWoolRemainder = remainder
        return true
    }

    /// Old unclaimed stock keeps its previous next-farmer collection behavior.
    func farmCollectibleFood(building index: Int, houseID: ID) -> FoodInventory? {
        guard world.buildings.indices.contains(index),
              let amount = world.buildings[index].farmStock,
              var unclaimed = inventory(world.buildings[index].farmFoodInventory, total: amount,
                                        fallback: world.buildings[index].farmType?.foodKind ?? .bread) else { return nil }
        let claims = world.buildings[index].farmFoodClaims ?? []
        guard Set(claims.map(\.houseID)).count == claims.count else { return nil }
        var owned = FoodInventory()
        for claim in claims {
            guard claim.houseID > 0, claim.inventory.isValid else { return nil }
            for entry in claim.inventory.amounts {
                guard unclaimed.remove(entry.quantity, of: entry.kind) else { return nil }
            }
            if claim.houseID == houseID { owned = claim.inventory }
        }
        guard unclaimed.add(owned) else { return nil }
        return unclaimed
    }

    func collectFarmProduce(building index: Int, person: Int) -> Bool {
        guard world.buildings.indices.contains(index),
              world.people.indices.contains(person),
              let houseID = world.people[person].homeID,
              let amount = world.buildings[index].farmStock,
              var remaining = inventory(world.buildings[index].farmFoodInventory, total: amount,
                                        fallback: world.buildings[index].farmType?.foodKind ?? .bread),
              let collected = farmCollectibleFood(building: index, houseID: houseID) else { return false }
        for entry in collected.amounts {
            guard remaining.remove(entry.quantity, of: entry.kind) else { return false }
        }
        let wool = world.buildings[index].farmWool ?? 0
        let carried = world.people[person].carriedWool ?? 0
        guard wool >= 0, carried >= 0 else { return false }
        let (totalWool, overflow) = carried.addingReportingOverflow(wool)
        guard !overflow, addCarriedFood(collected, to: person) else { return false }
        world.buildings[index].farmStock = amount - collected.total
        world.buildings[index].farmFoodInventory = remaining
        world.buildings[index].farmFoodClaims?.removeAll { $0.houseID == houseID }
        world.buildings[index].farmWool = 0
        world.people[person].carriedWool = totalWool
        return true
    }

    @discardableResult
    func addCoopFood(_ amount: Int, kind: FoodKind = .chickenLegs, coop index: Int) -> Bool {
        guard amount >= 0, world.coops.indices.contains(index) else { return false }
        let current = world.coops[index].foodStock ?? 0
        var stock = inventory(world.coops[index].foodInventory, total: current, fallback: .chickenLegs) ?? FoodInventory()
        guard !current.addingReportingOverflow(amount).overflow,
              stock.add(amount, of: kind) else { return false }
        world.coops[index].foodStock = current + amount
        world.coops[index].foodInventory = stock
        return true
    }

    func takeCoopFood(_ amount: Int, kind: FoodKind, coop index: Int) -> Bool {
        guard amount >= 0, world.coops.indices.contains(index),
              let current = world.coops[index].foodStock, current >= amount,
              var stock = inventory(world.coops[index].foodInventory, total: current, fallback: .chickenLegs),
              stock.remove(amount, of: kind) else { return false }
        world.coops[index].foodStock = current - amount
        world.coops[index].foodInventory = stock
        return true
    }

}
