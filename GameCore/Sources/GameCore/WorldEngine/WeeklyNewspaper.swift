extension GameEngine {
    private func newspaperIssue(for publicationDay: Int, includeAdvertisements: Bool) -> World.NewspaperIssue {
        let firstDay = publicationDay - Balance.newspaperIntervalDays
        let events = world.events.filter { event in
            (event.day > firstDay || (event.day == firstDay &&
                event.minuteOfDay >= Balance.newspaperPublicationMinute)) &&
            (event.day < publicationDay || (event.day == publicationDay &&
                event.minuteOfDay < Balance.newspaperPublicationMinute))
        }.sorted {
            if $0.day != $1.day { return $0.day < $1.day }
            if $0.minuteOfDay != $1.minuteOfDay { return $0.minuteOfDay < $1.minuteOfDay }
            return $0.id < $1.id
        }
        let advertisements = includeAdvertisements ? newspaperAdvertisements() : nil
        let foodAdvertisements = advertisements?.filter { $0.product == .food }.map {
            World.NewspaperFoodAdvertisement(houseID: $0.houseID, houseName: $0.houseName,
                                             kind: $0.kind, amount: $0.amount)
        }
        let restaurants = includeAdvertisements ? world.buildings
            .filter { $0.type == .restaurant }
            .sorted { $0.id < $1.id }
            .map { World.NewspaperRestaurantAdvertisement(restaurantID: $0.id, restaurantName: $0.name) } : nil
        return World.NewspaperIssue(publicationDay: publicationDay, events: events,
                                    foodAdvertisements: foodAdvertisements, advertisements: advertisements,
                                    restaurantAdvertisements: restaurants)
    }

    private func newspaperAdvertisements() -> [World.NewspaperAdvertisement] {
        var advertisements: [World.NewspaperAdvertisement] = []
        let products = NewspaperAdvertisedProduct.allCases.flatMap { product -> [(NewspaperAdvertisedProduct, String?)] in
            guard let sold = World.SoldProduct(rawValue: product.rawValue),
                  CraftedProductSubtype.defaultSubtype(for: sold) != nil else { return [(product, nil)] }
            return CraftedProductSubtype.allCases.filter { $0.category == sold }.map { (product, $0.rawValue) }
        }
        for house in world.houses.sorted(by: { $0.id < $1.id }) {
            let residents = world.people.filter { !$0.isDead && $0.homeID == house.id }
            guard !residents.isEmpty else { continue }
            var candidates: [World.NewspaperAdvertisement] = []
            for (product, subtype) in products {
                let stock = newspaperStock(house, product: product, subtype: subtype)
                guard stock >= 0 else {
                    world.simulationError = "Invalid newspaper stock at house \(house.id) for \(product.rawValue)."
                    return []
                }
                let needed = product == .food ? newspaperBreakfastNeed(residents, stock: stock) : (stock == 0 ? 1 : 0)
                if needed > 0 {
                    candidates.append(.init(houseID: house.id, houseName: house.name,
                                            kind: .request, product: product, subtype: subtype,
                                            amount: needed))
                }
                var offer = newspaperHouseholdSurplus(house, residents: residents,
                                                      product: product, stock: stock, beforeBreakfast: true)
                if product == .food, offer > 0 {
                    guard let index = world.houses.firstIndex(where: { $0.id == house.id }),
                          let food = houseFoodInventory(at: index),
                          let whole = food.maximumWholeTransfer(upTo: offer) else {
                        world.simulationError = "Invalid newspaper food stock at house \(house.id)."
                        return []
                    }
                    offer = whole
                }
                if offer > 0 {
                    candidates.append(.init(houseID: house.id, houseName: house.name,
                                            kind: .offer, product: product, subtype: subtype,
                                            amount: offer))
                }
            }
            // The latest designer choice supersedes D-976: select at most one
            // request and one offer independently, keeping the catalogue order.
            var rng = SplitMix64.derived(seed: world.seed ^ 0x4E45_5753_4144_5301,
                                         world.day, Int(house.id))
            let requests = candidates.indices.filter { candidates[$0].kind == .request }
            let offers = candidates.indices.filter { candidates[$0].kind == .offer }
            var selected: [Int] = []
            if let foodRequest = requests.first(where: { candidates[$0].product == .food }) {
                selected.append(foodRequest)
            } else if !requests.isEmpty {
                selected.append(requests[Int.random(in: requests.indices, using: &rng)])
            }
            if !offers.isEmpty {
                selected.append(offers[Int.random(in: offers.indices, using: &rng)])
            }
            for index in selected.sorted() {
                advertisements.append(candidates[index])
            }
        }
        for product in products {
            let stock = queenNewspaperStock(product.0, subtype: product.1)
            let reserve = product.0 == .food ? max(Balance.queenFoodPerDay, morningFoodWageReservation) :
                min(Balance.newspaperNonFoodGiftReserve, stock)
            let amount = max(0, stock - reserve)
            guard amount > 0 else { continue }
            var transferable = amount
            if product.0 == .food {
                guard let inventory = (world.queenFoodInventory ?? .distributed(world.queenFood))
                    .reconciled(to: world.queenFood),
                      let whole = inventory.maximumWholeTransfer(upTo: amount) else {
                    world.simulationError = "Invalid newspaper food stock at the main building."
                    return []
                }
                transferable = whole
            }
            if transferable > 0 {
                advertisements.append(.init(houseID: world.main.id, houseName: world.queenName,
                    kind: .offer, product: product.0, subtype: product.1, amount: transferable,
                    isQueen: true))
            }
        }
        return advertisements
    }

    func newspaperHouseholdSurplus(_ house: World.House, residents: [World.Person],
                                  product: NewspaperAdvertisedProduct, stock: Int,
                                  beforeBreakfast: Bool) -> Int {
        let breakfast = beforeBreakfast ? newspaperBreakfastNeed(residents, stock: 0) : 0
        if product == .food {
            let afterBreakfast = max(0, stock - breakfast)
            return max(0, afterBreakfast - adultLearningFoodTarget(house))
        }

        var reserve = world.effectiveRisk(for: house) < Double(Balance.riskMaximum)
            ? min(Balance.newspaperNonFoodGiftReserve, stock) : 0
        let upgrade = upgradeRequirements(house)
        switch product {
        case .wood: reserve = max(reserve, upgrade?.wood ?? 0)
        case .iron: reserve = max(reserve, upgrade?.iron ?? 0)
        case .bricks: reserve = max(reserve, upgrade?.bricks ?? 0)
        case .stone: reserve = max(reserve, craftStoneReserve(house))
        case .shovel, .pencil, .pickaxe, .gun:
            if let tool = World.ToolKind(rawValue: product.rawValue) {
                reserve = max(reserve, residents.filter { needsTool(tool, person: $0) }.count)
            }
        // TODO(design): Which other non-food household needs require a reserve?
        // MarketPreparation has the same unresolved question.
        default: break
        }
        return max(0, stock - reserve)
    }

    private func newspaperBreakfastNeed(_ residents: [World.Person], stock: Int) -> Int {
        let breakfast = residents.reduce(0) { total, person in
            total + (person.kind == .adult
                ? Balance.adultFoodPerDay / Balance.mealsPerDay : Balance.childBreakfastFood)
        }
        return max(0, breakfast - stock)
    }

    func newspaperStock(_ house: World.House, product: NewspaperAdvertisedProduct,
                        subtype: String?) -> Int {
        switch product {
        case .food: return house.food
        case .wood: return house.wood
        case .iron: return house.iron
        case .stone: return house.stone
        case .bricks: return house.bricks
        case .nails: return house.nails
        case .shovel: return house.tools.filter { $0 == .shovel }.count
        case .pencil: return house.tools.filter { $0 == .pencil }.count
        case .pickaxe: return house.tools.filter { $0 == .pickaxe }.count
        case .gun: return house.tools.filter { $0 == .gun }.count
        case .fence: return (house.farmItems ?? []).filter { $0 == .fence }.count
        case .grindingStone: return (house.farmItems ?? []).filter { $0 == .grindingStone }.count
        case .furniture, .woodDecoration, .ironDecoration, .stoneDecoration:
            guard let sold = World.SoldProduct(rawValue: product.rawValue),
                  let subtype = subtype.flatMap(CraftedProductSubtype.init(rawValue:)) else { return 0 }
            return (house.identifiedGoods ?? []).filter { $0.product == sold && $0.subtype == subtype }
                .reduce(0) { $0 + $1.quantity }
        }
    }

    func restoreNewspaperForLegacySave() {
        guard world.newspaperIssue == nil else { return }
        let issueDay = world.minute >= Balance.newspaperPublicationMinute ? world.day : world.day - 1
        guard issueDay >= Balance.newspaperIntervalDays,
              issueDay.isMultiple(of: Balance.newspaperIntervalDays) else { return }
        world.newspaperIssue = newspaperIssue(for: issueDay, includeAdvertisements: false)
    }

    func updateNewspaperPublication() {
        guard world.minute == Balance.newspaperPublicationMinute else { return }
        if world.day.isMultiple(of: Balance.newspaperIntervalDays) {
            world.newspaperIssue = newspaperIssue(for: world.day, includeAdvertisements: true)
        } else if let issue = world.newspaperIssue, issue.publicationDay < world.day {
            world.newspaperIssue = nil
        }
    }

    func queenNewspaperStock(_ product: NewspaperAdvertisedProduct, subtype: String?) -> Int {
        switch product {
        case .food: return world.queenFood
        case .wood: return world.queenWood
        case .iron: return world.queenIron
        case .stone: return world.queenStone
        case .bricks: return world.queenBricks
        case .nails: return world.queenNails
        case .shovel: return world.queenTools.filter { $0 == .shovel }.count
        case .pencil: return world.queenTools.filter { $0 == .pencil }.count
        case .pickaxe: return world.queenTools.filter { $0 == .pickaxe }.count
        case .gun: return world.queenTools.filter { $0 == .gun }.count
        case .fence: return world.queenFences
        case .grindingStone: return world.queenGrindingStones
        case .furniture, .woodDecoration, .ironDecoration, .stoneDecoration:
            guard let sold = World.SoldProduct(rawValue: product.rawValue),
                  let subtype = subtype.flatMap(CraftedProductSubtype.init(rawValue:)) else { return 0 }
            return (world.queenIdentifiedGoods ?? [])
                .filter { $0.product == sold && $0.subtype == subtype }
                .reduce(0) { $0 + $1.quantity }
        }
    }
}
