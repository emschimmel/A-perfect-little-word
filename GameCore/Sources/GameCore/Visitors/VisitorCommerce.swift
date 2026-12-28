/// A purchased unit has an ID allocated from the world's existing ID stream.
public enum VisitorItemKind: String, Codable, Hashable, Sendable, CaseIterable {
    case food, wood, iron, stone, bricks, nails, shovel, pencil, pickaxe, gun
    case fence, grindingStone, furniture, woodDecoration, ironDecoration, stoneDecoration, wool
}

public struct VisitorItem: Codable, Equatable, Sendable, Identifiable {
    public let id: ID
    public let kind: VisitorItemKind
    public let foodKind: FoodKind?
    public let foodPoints: Int?
    public let craftedSubtype: CraftedProductSubtype?

    public init(id: ID, kind: VisitorItemKind, foodKind: FoodKind? = nil, foodPoints: Int? = nil,
                craftedSubtype: CraftedProductSubtype? = nil) {
        self.id = id
        self.kind = kind
        self.foodKind = kind == .food ? (foodKind ?? .bread) : nil
        self.foodPoints = kind == .food ? foodPoints : nil
        self.craftedSubtype = craftedSubtype ?? World.SoldProduct(rawValue: kind.rawValue)
            .flatMap { CraftedProductSubtype.defaultSubtype(for: $0) }
    }
}

public enum VisitorGiftRequest: Codable, Hashable, Sendable {
    case item(VisitorItemKind)
    case food(FoodKind)
    case crafted(CraftedProductSubtype)

    public static func carried(in inventory: [VisitorItem]) -> [VisitorGiftRequest] {
        var result: [VisitorGiftRequest] = []
        var seen = Set<VisitorGiftRequest>()
        for item in inventory {
            var requests: [VisitorGiftRequest] = []
            if item.kind == .food {
                requests.append(.food(item.foodKind ?? .bread))
            } else if !CraftedProductSubtype.allCases.contains(where: { $0.itemKind == item.kind }) {
                requests.append(.item(item.kind))
            }
            if let subtype = item.craftedSubtype { requests.append(.crafted(subtype)) }
            for request in requests where seen.insert(request).inserted {
                result.append(request)
            }
        }
        return result
    }

    public var isValidCarriedKind: Bool {
        switch self {
        case .item(let kind):
            return kind != .food && !CraftedProductSubtype.allCases.contains { $0.itemKind == kind }
        case .food, .crafted:
            return true
        }
    }
}

extension World.House {
    /// Unknown legacy goods cannot establish that a specific product is absent.
    var missingVisitorItemKinds: [VisitorItemKind] {
        let identified = identifiedGoods ?? []
        var unclassifiedGoods = max(0, goods)
        for item in identified where item.quantity > 0 {
            unclassifiedGoods -= min(unclassifiedGoods, item.quantity)
        }
        return VisitorItemKind.allCases.filter { kind in
            switch kind {
            case .food: return food == 0
            case .wood: return wood == 0
            case .iron: return iron == 0
            case .stone: return stone == 0
            case .wool: return false
            case .bricks: return bricks == 0
            case .nails: return nails == 0
            case .shovel, .pencil, .pickaxe, .gun:
                return !tools.contains { $0.rawValue == kind.rawValue }
            case .fence, .grindingStone:
                return !(farmItems ?? []).contains { $0.rawValue == kind.rawValue }
            case .furniture, .woodDecoration, .ironDecoration, .stoneDecoration:
                return unclassifiedGoods == 0 &&
                    !identified.contains { $0.product.rawValue == kind.rawValue && $0.quantity > 0 }
            }
        }
    }
}

public struct VisitorMarketOffer: Codable, Equatable, Sendable {
    public let marketID: ID
    public let stall: Int
    public let sellerID: ID
    public let item: VisitorItemKind
    public let craftedSubtype: CraftedProductSubtype?
    public let craftedInventory: [VisitorCraftedOfferAmount]?
    public let foodKind: FoodKind?
    public let foodInventory: FoodInventory?
    public let remaining: Int
    public let price: Int
}

public struct VisitorCraftedOfferAmount: Codable, Equatable, Sendable {
    public let subtype: CraftedProductSubtype
    public let quantity: Int
}

public enum VisitorCommerceError: Error, Codable, Equatable, Sendable {
    case gameOver, simulationFailed, inventoryUnavailable, inventoryAlreadyInitialized
    case marketNotFound, marketClosed, visitorPurchaseWindowClosed, offerUnavailable, invalidOffer
    case residentNotFound, residentDead, householdNotFound, residentNotAtHome
    case itemNotFound, invalidQuantity, arithmeticOverflow, scavengerRewardUnavailable
}

extension GameEngine {
    /// Nil means this saved world predates inventory tracking, not an empty backpack.
    public var visitorInventory: [VisitorItem]? { world.visitorInventory }

    /// D-708: request only goods the visitor carries and the household lacks.
    public func visitorGiftRequests(residentID: ID) -> Result<[VisitorGiftRequest], VisitorCommerceError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let inventory = world.visitorInventory else { return .failure(.inventoryUnavailable) }
        return visitorGiftRequests(residentID: residentID, carrying: VisitorGiftRequest.carried(in: inventory))
    }

    public func visitorGiftRequests(residentID: ID, carrying: [VisitorGiftRequest])
        -> Result<[VisitorGiftRequest], VisitorCommerceError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard Set(carrying).count == carrying.count, carrying.allSatisfy(\.isValidCarriedKind) else {
            return .failure(.invalidOffer)
        }
        guard let resident = world.people.first(where: { $0.id == residentID }) else {
            return .failure(.residentNotFound)
        }
        guard !resident.isDead else { return .failure(.residentDead) }
        guard let h = world.houses.firstIndex(where: { $0.id == resident.homeID }) else {
            return .failure(.householdNotFound)
        }
        guard let food = houseFoodInventory(at: h) else { return .failure(.invalidOffer) }
        let carried = Set(carrying.compactMap { request -> VisitorItemKind? in
            if case .item(let kind) = request { return kind }
            return nil
        })
        let house = world.houses[h]
        let craftedKinds = Set(CraftedProductSubtype.allCases.map(\.itemKind))
        var requests = house.missingVisitorItemKinds
            .filter { $0 != .food && carried.contains($0) && !craftedKinds.contains($0) }
            .map { VisitorGiftRequest.item($0) }
        guard let stock = house.visitorStock else { return .failure(.invalidOffer) }
        if stock.unidentifiedGoods == 0 {
            let carriedSubtypes = Set(carrying.compactMap { request -> CraftedProductSubtype? in
                if case .crafted(let subtype) = request { return subtype }
                return nil
            })
            let ownedSubtypes = Set((stock.craftedAmounts ?? []).filter { $0.quantity > 0 }.map(\.subtype))
            requests.append(contentsOf: CraftedProductSubtype.allCases.filter {
                carriedSubtypes.contains($0) && !ownedSubtypes.contains($0)
            }.map { .crafted($0) })
        }
        let carriedFood = Set(carrying.compactMap { request -> FoodKind? in
            if case .food(let food) = request { return food }
            return nil
        })
        requests.append(contentsOf: FoodKind.allCases.filter {
            carriedFood.contains($0) && food.quantity(of: $0) == 0
        }.map { .food($0) })
        return .success(requests)
    }

    /// Explicit opt-in for a pre-feature world known not to have a visitor backpack.
    @discardableResult
    public func initializeLegacyVisitorInventory() -> Result<Void, VisitorCommerceError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard world.visitorInventory == nil else { return .failure(.inventoryAlreadyInitialized) }
        world.visitorInventory = []
        return .success(())
    }

    private func visitorItemKind(_ offer: World.MarketOffer) -> VisitorItemKind? {
        let variants = [offer.tool != nil, offer.farmItem != nil, offer.product != nil].filter { $0 }.count
        if offer.resource != .luxury {
            guard variants == 0 else { return nil }
            return VisitorItemKind(rawValue: offer.resource.rawValue)
        }
        guard variants <= 1 else { return nil }
        if let tool = offer.tool { return VisitorItemKind(rawValue: tool.rawValue) }
        if let item = offer.farmItem { return VisitorItemKind(rawValue: item.rawValue) }
        if let product = offer.product {
            guard [.nails, .furniture, .woodDecoration, .ironDecoration, .stoneDecoration].contains(product) else { return nil }
            return VisitorItemKind(rawValue: product.rawValue)
        }
        return .bricks // The existing market representation for bricks.
    }

    /// Only actual assigned stalls with a present, working seller are shown.
    public func visitorMarketOffers(marketID: ID) -> Result<[VisitorMarketOffer], VisitorCommerceError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let market = world.buildings.first(where: { $0.id == marketID && $0.type == .market }) else {
            return .failure(.marketNotFound)
        }
        guard !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day),
              let day = (world.marketDays ?? []).first(where: { $0.buildingID == marketID }),
              world.minute >= Balance.workStartMinute, world.minute < day.closeMinute else {
            return .failure(.marketClosed)
        }
        guard world.minute <= day.closeMinute - Balance.queenShoppingBeforeClose else {
            return .failure(.visitorPurchaseWindowClosed)
        }
        var offers: [VisitorMarketOffer] = []
        for offer in day.offers {
            guard let stall = offer.stall else { continue }
            guard (0..<Balance.marketOfferSlots).contains(stall), offer.remaining >= 0 else {
                return .failure(.invalidOffer)
            }
            guard offer.remaining > 0, world.people.contains(where: {
                $0.id == offer.sellerID && !$0.isDead && $0.position == market.position &&
                $0.journey == nil && $0.residentBusTrip == nil && $0.job?.kind == .market &&
                $0.job?.buildingID == marketID && $0.job?.finished == false
            }) else { continue }
            guard offer.price > 0, let kind = visitorItemKind(offer),
                  !offers.contains(where: { $0.stall == stall }) else { return .failure(.invalidOffer) }
            if offer.resource == .food {
                guard let foods = offer.foodInventory, foods.isValid,
                      foods.total == offer.remaining else { return .failure(.invalidOffer) }
            }
            let crafted: [VisitorCraftedOfferAmount]?
            if let product = offer.product, CraftedProductSubtype.defaultSubtype(for: product) != nil {
                guard let stock = offer.craftedStock(), !stock.isEmpty else { return .failure(.invalidOffer) }
                let amounts = stock.compactMap { amount in
                    amount.subtype.map { VisitorCraftedOfferAmount(subtype: $0, quantity: amount.quantity) }
                }
                guard amounts.count == stock.count else { return .failure(.invalidOffer) }
                crafted = amounts
            } else {
                crafted = nil
            }
            offers.append(VisitorMarketOffer(marketID: marketID, stall: stall, sellerID: offer.sellerID,
                                             item: kind, craftedSubtype: crafted?.first?.subtype,
                                             craftedInventory: crafted, foodKind: offer.foodKind,
                                             foodInventory: offer.foodInventory,
                                             remaining: offer.remaining, price: offer.price))
        }
        return .success(offers.sorted { $0.stall == $1.stall ? $0.sellerID < $1.sellerID : $0.stall < $1.stall })
    }

    /// Buy one unit from the selected actual stall. The caller verifies the
    /// visitor's interaction location; the engine does not model visitor movement.
    @discardableResult
    public func visitorBuy(marketID: ID, stall: Int, sellerID: ID,
                           expectedItem: VisitorItemKind, expectedPrice: Int,
                           expectedSubtype: CraftedProductSubtype? = nil,
                           expectedFoodKind: FoodKind? = nil) -> Result<VisitorItem, VisitorCommerceError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard world.visitorInventory != nil else { return .failure(.inventoryUnavailable) }
        guard let market = world.buildings.first(where: { $0.id == marketID && $0.type == .market }) else {
            return .failure(.marketNotFound)
        }
        guard !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day),
              let d = world.marketDays?.firstIndex(where: { $0.buildingID == marketID }),
              let day = world.marketDays?[d], world.minute >= Balance.workStartMinute,
              world.minute < day.closeMinute else { return .failure(.marketClosed) }
        guard world.minute <= day.closeMinute - Balance.queenShoppingBeforeClose else {
            return .failure(.visitorPurchaseWindowClosed)
        }
        let matching = day.offers.indices.filter { day.offers[$0].stall == stall && day.offers[$0].sellerID == sellerID }
        guard matching.count == 1, let o = matching.first,
              day.offers.filter({ $0.stall == stall }).count == 1 else { return .failure(.offerUnavailable) }
        let offer = day.offers[o]
        guard let kind = visitorItemKind(offer), offer.price > 0, offer.remaining > 0,
              offer.sold >= 0, offer.proceeds >= 0,
              world.houses.contains(where: { $0.id == offer.houseID }) else { return .failure(.invalidOffer) }
        guard kind == expectedItem, offer.price == expectedPrice,
              expectedSubtype == nil || expectedSubtype?.itemKind == kind,
              expectedFoodKind == nil || kind == .food else { return .failure(.offerUnavailable) }
        guard case .success(let available) = visitorMarketOffers(marketID: marketID) else {
            return .failure(.invalidOffer)
        }
        guard available.contains(where: { availableOffer in
            guard availableOffer.stall == stall, availableOffer.sellerID == sellerID else { return false }
            let hasCraftedSubtype = expectedSubtype.map { subtype in
                availableOffer.craftedSubtype == subtype ||
                    (availableOffer.craftedInventory?.contains { $0.subtype == subtype && $0.quantity > 0 } ?? false)
            } ?? true
            let hasFoodKind = expectedFoodKind.map { foodKind in
                (availableOffer.foodInventory?.quantity(of: foodKind) ?? 0) >= foodKind.pointsPerItem
            } ?? true
            return hasCraftedSubtype && hasFoodKind
        }),
              let seller = world.people.firstIndex(where: { $0.id == sellerID }) else {
            return .failure(.offerUnavailable)
        }
        var purchasedFoodKind = offer.foodKind
        var purchasedPoints = 1
        var updatedFoods: FoodInventory?
        var updatedFoodRNG: SplitMix64?
        if offer.resource == .food {
            guard var foods = offer.foodInventory, foods.total == offer.remaining else {
                return .failure(.invalidOffer)
            }
            if let expectedFoodKind {
                purchasedPoints = expectedFoodKind.pointsPerItem
                guard foods.remove(purchasedPoints, of: expectedFoodKind) else {
                    return .failure(.offerUnavailable)
                }
                purchasedFoodKind = expectedFoodKind
            } else {
                var rng = world.foodCompositionRNG ?? SplitMix64(seed: world.seed ^ 0x464F_4F44_5459_5045)
                guard let purchased = foods.takeRandomWholeItem(maximumPoints: offer.remaining, using: &rng),
                      let food = purchased.amounts.first else { return .failure(.invalidOffer) }
                purchasedFoodKind = food.kind
                purchasedPoints = food.quantity
                updatedFoodRNG = rng
            }
            updatedFoods = foods
        }
        if offer.remaining == purchasedPoints {
            guard let home = world.houses.first(where: { $0.id == offer.houseID }),
                  route(market.position, home.position) != nil else { return .failure(.invalidOffer) }
        }
        let (price, priceOverflow) = offer.price.multipliedReportingOverflow(by: purchasedPoints)
        // One ID for the item and one for the trade event; reject instead of wrapping.
        guard visitorIDRangeAvailable(nextID: world.nextID, count: 2),
              !priceOverflow, !offer.sold.addingReportingOverflow(purchasedPoints).overflow,
              !offer.proceeds.addingReportingOverflow(price).overflow,
              world.people[seller].earnedToday.map({ $0 >= 0 && !$0.addingReportingOverflow(price).overflow }) ?? true
        else { return .failure(.arithmeticOverflow) }
        if let sales = world.productSalesToday, sales.day == world.day,
           let product = product(of: offer),
           let count = sales.amounts.first(where: { $0.product == product })?.quantity,
           count < 0 || count.addingReportingOverflow(1).overflow {
            return .failure(.arithmeticOverflow)
        }
        if let foods = updatedFoods {
            world.foodCompositionRNG = updatedFoodRNG
            world.marketDays![d].offers[o].foodInventory = foods
            world.marketDays![d].offers[o].foodKind =
                foods.amounts.count == 1 ? foods.amounts.first?.kind : nil
        }
        var updatedOffer = offer
        let purchasedSubtype: CraftedProductSubtype?
        if let product = offer.product, CraftedProductSubtype.defaultSubtype(for: product) != nil {
            guard let subtype = updatedOffer.takeCraftedUnit(subtype: expectedSubtype) else {
                return .failure(expectedSubtype == nil ? .invalidOffer : .offerUnavailable)
            }
            purchasedSubtype = subtype
        } else {
            purchasedSubtype = nil
        }
        world.marketDays![d].offers[o].craftedInventory = updatedOffer.craftedInventory
        world.marketDays![d].offers[o].productSubtype = updatedOffer.productSubtype
        let item = VisitorItem(id: world.nextID, kind: kind, foodKind: purchasedFoodKind,
                               foodPoints: kind == .food ? purchasedPoints : nil,
                               craftedSubtype: purchasedSubtype)
        world.nextID += 1
        world.visitorInventory!.append(item)
        world.marketDays![d].offers[o].remaining -= purchasedPoints
        world.marketDays![d].offers[o].sold += purchasedPoints
        world.marketDays![d].offers[o].proceeds += price
        recordSellerEarnings(sellerID: sellerID, amount: price)
        emitTrade(offer, quantity: purchasedPoints, buyer: nil, market: market, visitorBuyer: true)
        let selected = world.activeMarketDay
        world.activeMarketDay = d
        departSoldOutSellers()
        world.activeMarketDay = selected
        return .success(item)
    }

    /// Apply a quantity as one transaction, including trade events and seller state.
    @discardableResult
    public func visitorBuy(marketID: ID, stall: Int, sellerID: ID,
                           expectedItem: VisitorItemKind, expectedPrice: Int,
                           quantity: Int, expectedSubtype: CraftedProductSubtype? = nil,
                           expectedFoodKind: FoodKind? = nil) -> Result<[VisitorItem], VisitorCommerceError> {
        guard quantity > 0 else { return .failure(.invalidQuantity) }
        switch visitorMarketOffers(marketID: marketID) {
        case .failure(let error): return .failure(error)
        case .success(let offers):
            guard let offer = offers.first(where: { $0.stall == stall && $0.sellerID == sellerID }),
                  offer.item == expectedItem, offer.price == expectedPrice,
                  expectedSubtype.map({ subtype in
                      offer.craftedInventory?.contains {
                          $0.subtype == subtype && $0.quantity >= quantity
                      } ?? (offer.craftedSubtype == subtype && quantity <= offer.remaining)
                  }) ?? true,
                  expectedFoodKind.map({ kind in
                      offer.foodInventory.map {
                          $0.quantity(of: kind) / kind.pointsPerItem >= quantity
                      } ?? false
                  }) ?? true,
                  expectedFoodKind == nil || expectedItem == .food,
                  expectedSubtype == nil || expectedSubtype?.itemKind == expectedItem else {
                return .failure(.offerUnavailable)
            }
        }
        let original = world
        var purchased: [VisitorItem] = []
        for _ in 0..<quantity {
            switch visitorBuy(marketID: marketID, stall: stall, sellerID: sellerID,
                              expectedItem: expectedItem, expectedPrice: expectedPrice,
                              expectedSubtype: expectedSubtype, expectedFoodKind: expectedFoodKind) {
            case .success(let item): purchased.append(item)
            case .failure(let error):
                world = original
                return .failure(error)
            }
        }
        return .success(purchased)
    }

    /// Residents at home deposit the gift immediately; others carry it until
    /// arriving at their current home, or transfer it on death (D-364).
    @discardableResult
    public func visitorGive(itemID: ID, residentID: ID) -> Result<Void, VisitorCommerceError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let inventory = world.visitorInventory else { return .failure(.inventoryUnavailable) }
        guard let item = inventory.firstIndex(where: { $0.id == itemID }) else { return .failure(.itemNotFound) }
        guard let personIndex = world.people.firstIndex(where: { $0.id == residentID }) else { return .failure(.residentNotFound) }
        let resident = world.people[personIndex]
        guard !resident.isDead else { return .failure(.residentDead) }
        guard let h = world.houses.firstIndex(where: { $0.id == resident.homeID }) else { return .failure(.householdNotFound) }
        if resident.position == nil && resident.journey == nil {
            guard let updated = houseByAddingVisitorGifts([inventory[item]], to: world.houses[h]) else {
                return .failure(.arithmeticOverflow)
            }
            world.houses[h] = updated
        } else {
            world.people[personIndex].carriedVisitorGifts = (resident.carriedVisitorGifts ?? []) + [inventory[item]]
        }
        world.visitorInventory!.remove(at: item)
        return .success(())
    }

    @discardableResult
    public func visitorGive(itemIDs: [ID], residentID: ID) -> Result<Void, VisitorCommerceError> {
        guard validVisitorItemSelection(itemIDs) else { return .failure(.invalidQuantity) }
        let original = world
        let giftedKinds = Set((world.visitorInventory ?? []).filter { itemIDs.contains($0.id) }.map(\.kind))
        for itemID in itemIDs {
            if case .failure(let error) = visitorGive(itemID: itemID, residentID: residentID) {
                world = original
                return .failure(error)
            }
        }
        for kind in VisitorItemKind.allCases where giftedKinds.contains(kind) {
            if case .failure = completeScavengerAction(targetID: residentID, key: "gift", itemKind: kind) {
                world = original
                return .failure(.scavengerRewardUnavailable)
            }
        }
        return .success(())
    }
}
