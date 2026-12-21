extension GameEngine {
    func migrateCraftedSubtypes() {
        func migrate(_ values: [World.ProductSalesDay.Amount]) -> [World.ProductSalesDay.Amount]? {
            var result: [World.ProductSalesDay.Amount] = []
            for value in values {
                guard value.quantity >= 0, value.subtype == nil || value.subtype?.category == value.product else {
                    return nil
                }
                guard value.quantity > 0 else { continue }
                let allocations: [World.ProductSalesDay.Amount]
                if value.subtype == nil,
                   let split = CraftedProductSubtype.legacyAllocation(category: value.product, quantity: value.quantity) {
                    allocations = split.map { .init(product: value.product, quantity: $0.quantity, subtype: $0.subtype) }
                } else {
                    allocations = [value]
                }
                for item in allocations {
                    if let i = result.firstIndex(where: { $0.product == item.product && $0.subtype == item.subtype }) {
                        let (quantity, overflow) = result[i].quantity.addingReportingOverflow(item.quantity)
                        guard !overflow else { return nil }
                        result[i].quantity = quantity
                    } else {
                        result.append(item)
                    }
                }
            }
            return result
        }
        func visitor(_ items: [VisitorItem]) -> [VisitorItem]? {
            var result: [VisitorItem] = []
            for item in items {
                if let subtype = item.craftedSubtype {
                    guard subtype.itemKind == item.kind else { return nil }
                    result.append(item)
                } else if let product = World.SoldProduct(rawValue: item.kind.rawValue),
                          let choice = CraftedProductSubtype.defaultSubtype(for: product) {
                    result.append(VisitorItem(id: item.id, kind: item.kind, craftedSubtype: choice))
                } else {
                    result.append(item)
                }
            }
            return result
        }
        var updated = world
        for i in updated.houses.indices {
            if let stock = updated.houses[i].identifiedGoods {
                guard let migrated = migrate(stock) else { world.simulationError = "Invalid crafted household inventory."; return }
                updated.houses[i].identifiedGoods = migrated
            }
        }
        if let stock = updated.queenIdentifiedGoods {
            guard let migrated = migrate(stock) else { world.simulationError = "Invalid crafted queen inventory."; return }
            updated.queenIdentifiedGoods = migrated
        }
        if let items = updated.visitorInventory {
            guard let migrated = visitor(items) else { world.simulationError = "Invalid crafted visitor inventory."; return }
            updated.visitorInventory = migrated
        }
        if let rewards = updated.scavengerHuntPendingRewards {
            var migrated: [ScavengerHuntPendingReward] = []
            for reward in rewards {
                guard let items = visitor(reward.items), items.count == reward.quantity else {
                    world.simulationError = "Invalid crafted scavenger reward."; return
                }
                migrated.append(.init(questID: reward.questID, kind: reward.kind,
                                      quantity: reward.quantity, items: items))
            }
            updated.scavengerHuntPendingRewards = migrated
        }
        for i in updated.people.indices {
            if let items = updated.people[i].carriedProducts {
                guard let migrated = migrate(items) else { world.simulationError = "Invalid carried crafted inventory."; return }
                updated.people[i].carriedProducts = migrated
            }
            if let items = updated.people[i].carriedVisitorGifts {
                guard let migrated = visitor(items) else { world.simulationError = "Invalid carried visitor gifts."; return }
                updated.people[i].carriedVisitorGifts = migrated
            }
            var properties = updated.people[i].marketPropertyBundles
            for index in properties.indices {
                let property = properties[index]
                guard let migrated = migrate(property.goods) else { world.simulationError = "Invalid carried market inventory."; return }
                properties[index].goods = migrated
            }
            updated.people[i].marketPropertyBundles = properties
        }
        if var days = updated.marketDays {
            for d in days.indices {
                if let products = days[d].queenProducts {
                    guard let migrated = migrate(products) else { world.simulationError = "Invalid reserved queen inventory."; return }
                    days[d].queenProducts = migrated
                }
                for o in days[d].offers.indices {
                    guard let product = days[d].offers[o].product else {
                        guard days[d].offers[o].productSubtype == nil,
                              days[d].offers[o].craftedInventory == nil else {
                            world.simulationError = "Invalid crafted market offer."; return
                        }
                        continue
                    }
                    if let subtype = days[d].offers[o].productSubtype {
                        guard subtype.category == product else { world.simulationError = "Invalid crafted market offer."; return }
                    }
                    if CraftedProductSubtype.defaultSubtype(for: product) != nil {
                        guard let stock = days[d].offers[o].craftedStock() else {
                            world.simulationError = "Invalid crafted market stock."; return
                        }
                        days[d].offers[o].craftedInventory = stock
                        days[d].offers[o].productSubtype = stock.first?.subtype
                    } else if days[d].offers[o].craftedInventory != nil {
                        world.simulationError = "Invalid crafted market category."; return
                    }
                }
            }
            updated.marketDays = days
        }
        world = updated
    }
}
