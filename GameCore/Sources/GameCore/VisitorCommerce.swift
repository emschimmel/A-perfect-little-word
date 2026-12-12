/// A purchased unit has an ID allocated from the world's existing ID stream.
public enum VisitorItemKind: String, Codable, Sendable, CaseIterable {
    case food, wood, iron, stone, bricks, nails, shovel, pencil, pickaxe, gun
    case fence, grindingStone, furniture, woodDecoration, ironDecoration, stoneDecoration
}

public struct VisitorItem: Codable, Equatable, Sendable, Identifiable {
    public let id: ID
    public let kind: VisitorItemKind
}

public struct VisitorMarketOffer: Equatable, Sendable {
    public let marketID: ID
    public let stall: Int
    public let sellerID: ID
    public let item: VisitorItemKind
    public let remaining: Int
    public let price: Int
}

public enum VisitorCommerceError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, inventoryUnavailable, inventoryAlreadyInitialized
    case marketNotFound, marketClosed, offerUnavailable, invalidOffer
    case residentNotFound, residentDead, householdNotFound, residentNotAtHome
    case itemNotFound, arithmeticOverflow
}

extension GameEngine {
    /// Nil means this saved world predates inventory tracking, not an empty backpack.
    public var visitorInventory: [VisitorItem]? { world.visitorInventory }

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
    // TODO(design): confirm whether visitors may buy during the queen's final
    // ten-minute shopping window and how their priority interacts with residents.
    public func visitorMarketOffers(marketID: ID) -> Result<[VisitorMarketOffer], VisitorCommerceError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let market = world.buildings.first(where: { $0.id == marketID && $0.type == .market }) else {
            return .failure(.marketNotFound)
        }
        guard let day = (world.marketDays ?? []).first(where: { $0.buildingID == marketID }),
              world.minute >= Balance.workStartMinute, world.minute < day.closeMinute else {
            return .failure(.marketClosed)
        }
        var offers: [VisitorMarketOffer] = []
        for offer in day.offers {
            guard let stall = offer.stall else { continue }
            guard (0..<Balance.marketOfferSlots).contains(stall), offer.remaining >= 0 else {
                return .failure(.invalidOffer)
            }
            guard offer.remaining > 0, world.people.contains(where: {
                $0.id == offer.sellerID && !$0.isDead && $0.position == market.position &&
                $0.journey == nil && $0.job?.kind == .market &&
                $0.job?.buildingID == marketID && $0.job?.finished == false
            }) else { continue }
            guard offer.price > 0, let kind = visitorItemKind(offer),
                  !offers.contains(where: { $0.stall == stall }) else { return .failure(.invalidOffer) }
            offers.append(VisitorMarketOffer(marketID: marketID, stall: stall, sellerID: offer.sellerID,
                                             item: kind, remaining: offer.remaining, price: offer.price))
        }
        return .success(offers.sorted { $0.stall == $1.stall ? $0.sellerID < $1.sellerID : $0.stall < $1.stall })
    }

    /// Buy one unit from the selected actual stall. The caller verifies the
    /// visitor's interaction location; the engine does not model visitor movement.
    @discardableResult
    public func visitorBuy(marketID: ID, stall: Int, sellerID: ID,
                           expectedItem: VisitorItemKind, expectedPrice: Int) -> Result<VisitorItem, VisitorCommerceError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard world.visitorInventory != nil else { return .failure(.inventoryUnavailable) }
        guard let market = world.buildings.first(where: { $0.id == marketID && $0.type == .market }) else {
            return .failure(.marketNotFound)
        }
        guard let d = world.marketDays?.firstIndex(where: { $0.buildingID == marketID }),
              let day = world.marketDays?[d], world.minute >= Balance.workStartMinute,
              world.minute < day.closeMinute else { return .failure(.marketClosed) }
        let matching = day.offers.indices.filter { day.offers[$0].stall == stall && day.offers[$0].sellerID == sellerID }
        guard matching.count == 1, let o = matching.first,
              day.offers.filter({ $0.stall == stall }).count == 1 else { return .failure(.offerUnavailable) }
        let offer = day.offers[o]
        guard let kind = visitorItemKind(offer), offer.price > 0, offer.remaining > 0,
              offer.sold >= 0, offer.proceeds >= 0,
              world.houses.contains(where: { $0.id == offer.houseID }) else { return .failure(.invalidOffer) }
        guard kind == expectedItem, offer.price == expectedPrice else { return .failure(.offerUnavailable) }
        guard case .success(let available) = visitorMarketOffers(marketID: marketID) else {
            return .failure(.invalidOffer)
        }
        guard available.contains(where: { $0.stall == stall && $0.sellerID == sellerID }),
              let seller = world.people.firstIndex(where: { $0.id == sellerID }) else {
            return .failure(.offerUnavailable)
        }
        if offer.remaining == 1 {
            guard let home = world.houses.first(where: { $0.id == offer.houseID }),
                  route(market.position, home.position) != nil else { return .failure(.invalidOffer) }
        }
        // One ID for the item and one for the trade event; reject instead of wrapping.
        guard world.nextID > 0, world.nextID <= ID.max - 2,
              !offer.sold.addingReportingOverflow(1).overflow,
              !offer.proceeds.addingReportingOverflow(offer.price).overflow,
              world.people[seller].earnedToday.map({ $0 >= 0 && !$0.addingReportingOverflow(offer.price).overflow }) ?? true
        else { return .failure(.arithmeticOverflow) }
        if let sales = world.productSalesToday, sales.day == world.day,
           let product = product(of: offer),
           let count = sales.amounts.first(where: { $0.product == product })?.quantity,
           count < 0 || count.addingReportingOverflow(1).overflow {
            return .failure(.arithmeticOverflow)
        }
        let item = VisitorItem(id: world.nextID, kind: kind)
        world.nextID += 1
        world.visitorInventory!.append(item)
        world.marketDays![d].offers[o].remaining -= 1
        world.marketDays![d].offers[o].sold += 1
        world.marketDays![d].offers[o].proceeds += offer.price
        recordSellerEarnings(sellerID: sellerID, amount: offer.price)
        emitTrade(offer, quantity: 1, buyer: nil, market: market, visitorBuyer: true)
        let selected = world.activeMarketDay
        world.activeMarketDay = d
        departSoldOutSellers()
        world.activeMarketDay = selected
        return .success(item)
    }

    /// Gifts are currently limited to residents already at home: the existing
    /// household inventory is the only supported destination for this subset.
    @discardableResult
    public func visitorGive(itemID: ID, residentID: ID) -> Result<Void, VisitorCommerceError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let inventory = world.visitorInventory else { return .failure(.inventoryUnavailable) }
        guard let item = inventory.firstIndex(where: { $0.id == itemID }) else { return .failure(.itemNotFound) }
        guard let resident = world.people.first(where: { $0.id == residentID }) else { return .failure(.residentNotFound) }
        guard !resident.isDead else { return .failure(.residentDead) }
        guard let h = world.houses.firstIndex(where: { $0.id == resident.homeID }) else { return .failure(.householdNotFound) }
        // TODO(design): clarify gift ownership and delivery when a recipient is
        // away, changes household, or dies before returning home.
        guard resident.position == nil, resident.journey == nil else { return .failure(.residentNotAtHome) }
        let kind = inventory[item].kind
        func canAdd(_ value: Int) -> Bool { value >= 0 && !value.addingReportingOverflow(1).overflow }
        switch kind {
        case .food: guard canAdd(world.houses[h].food) else { return .failure(.arithmeticOverflow) }; world.houses[h].food += 1
        case .wood: guard canAdd(world.houses[h].wood) else { return .failure(.arithmeticOverflow) }; world.houses[h].wood += 1
        case .iron: guard canAdd(world.houses[h].iron) else { return .failure(.arithmeticOverflow) }; world.houses[h].iron += 1
        case .stone: guard canAdd(world.houses[h].stone) else { return .failure(.arithmeticOverflow) }; world.houses[h].stone += 1
        case .bricks: guard canAdd(world.houses[h].bricks) else { return .failure(.arithmeticOverflow) }; world.houses[h].bricks += 1
        case .nails: guard canAdd(world.houses[h].nails) else { return .failure(.arithmeticOverflow) }; world.houses[h].nails += 1
        case .shovel, .pencil, .pickaxe, .gun:
            guard let tool = World.ToolKind(rawValue: kind.rawValue) else { return .failure(.invalidOffer) }
            world.houses[h].tools.append(tool)
        case .fence, .grindingStone:
            guard let farmItem = World.FarmItem(rawValue: kind.rawValue) else { return .failure(.invalidOffer) }
            world.houses[h].farmItems = (world.houses[h].farmItems ?? []) + [farmItem]
        case .furniture, .woodDecoration, .ironDecoration, .stoneDecoration:
            guard let product = World.SoldProduct(rawValue: kind.rawValue),
                  canAdd(world.houses[h].goods),
                  canAdd(world.houses[h].identifiedGoods?.first(where: { $0.product == product })?.quantity ?? 0)
            else { return .failure(.arithmeticOverflow) }
            addNamedProductToHouse(h, product: product, amount: 1)
        }
        world.visitorInventory!.remove(at: item)
        return .success(())
    }
}
