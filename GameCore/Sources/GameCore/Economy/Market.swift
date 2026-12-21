import Foundation

extension World {
    enum SoldProduct: String, Codable, Sendable, CaseIterable {
        case food, wood, iron, stone, bricks, nails, shovel, pencil, pickaxe, gun, fence, grindingStone
        case furniture, woodDecoration, ironDecoration, stoneDecoration
    }

    struct ProductSalesDay: Codable, Sendable, Equatable {
        struct Amount: Codable, Sendable, Equatable {
            var product: SoldProduct
            var quantity: Int
        }

        var day: Int
        var amounts: [Amount]
    }

    struct ProductStockDay: Codable, Sendable, Equatable {
        var day: Int
        var amounts: [ProductSalesDay.Amount]
    }

    struct MarketProperty: Codable, Sendable {
        var proceeds: Int
        var goods: [ProductSalesDay.Amount]
        var foodInventory: FoodInventory? = nil
    }

    struct MarketProject: Codable, Sendable {
        var building: Building
        var workUnits = 0
        var idleDays = 0
        var needsRestartPayment = false
        // Optional for worlds predating divine construction accounting.
        var divineWorkedDay: Int? = nil
        var skillGains = 0
    }
    struct MarketOffer: Codable, Sendable {
        var sellerID: ID
        var houseID: ID
        var resource: ResourceKind
        var remaining: Int
        var sold = 0
        var proceeds = 0
        var price: Int
        var tool: ToolKind? = nil
        var farmItem: FarmItem? = nil
        var product: SoldProduct? = nil
        var foodKind: FoodKind? = nil
        var foodInventory: FoodInventory? = nil
        var stall: Int? = nil // D-433: 0..<4 priority (food, wood, stone, iron), 4..<10 free
        var arrivedAt: Double? = nil
        // Nil identifies a legacy offer; its earlier offered units are not
        // retroactively credited after loading a pre-XP save.
        var tradingXPCredited: Bool? = nil
    }
    struct MarketDay: Codable, Sendable {
        var buildingID: ID
        var closeMinute: Int
        var offers: [MarketOffer]
        var queenArrival: Int?
        var queenReturn: Int?
        var queenShoppingDone = false
        var opened: Bool? = nil
        var dynamicStalls: Bool? = nil
        var queenFood = 0
        var queenFoodInventory: FoodInventory? = nil
        var queenWood = 0
        var queenIron = 0
        var queenStone = 0
        var queenTools: [ToolKind] = []
        var queenBricks = 0
        var queenFarmItems: [FarmItem]? = nil
        var queenProducts: [ProductSalesDay.Amount]? = nil
    }
}

extension GameEngine {
    func marketWasWorkedToday(_ buildingID: ID) -> Bool {
        guard let building = world.buildings.first(where: { $0.id == buildingID && $0.type == .market }) else {
            return false
        }
        return building.marketWorkedDay == world.day
    }

    /// D-364: deliver only on physical arrival or death. Prepare the complete
    /// household change first so overflow never consumes part of the cargo.
    func deliverCarriedMarketProperty(_ i: Int, houseIndex h: Int) -> Bool {
        guard let property = world.people[i].carriedMarketProperty else { return true }
        guard property.proceeds >= 0,
              property.goods.allSatisfy({ $0.quantity > 0 }),
              Set(property.goods.map(\.product)).count == property.goods.count else { return false }
        var house = world.houses[h]
        func add(_ value: inout Int, _ amount: Int) -> Bool {
            guard value >= 0 else { return false }
            let (result, overflow) = value.addingReportingOverflow(amount)
            guard !overflow else { return false }
            value = result
            return true
        }
        for item in property.goods {
            let n = item.quantity
            switch item.product {
            case .food:
                guard var foods = (house.foodInventory ?? .distributed(house.food))
                        .reconciled(to: house.food) else { return false }
                let delivery = property.foodInventory?.reconciled(to: n) ?? .distributed(n)
                guard foods.add(delivery), add(&house.food, n) else { return false }
                house.foodInventory = foods
            case .wood: guard add(&house.wood, n) else { return false }
            case .iron: guard add(&house.iron, n) else { return false }
            case .stone: guard add(&house.stone, n) else { return false }
            case .bricks: guard add(&house.bricks, n) else { return false }
            case .nails: guard add(&house.nails, n) else { return false }
            case .shovel, .pencil, .pickaxe, .gun:
                let tool: World.ToolKind
                switch item.product {
                case .shovel: tool = .shovel
                case .pencil: tool = .pencil
                case .pickaxe: tool = .pickaxe
                default: tool = .gun
                }
                guard !house.tools.count.addingReportingOverflow(n).overflow else { return false }
                house.tools.append(contentsOf: repeatElement(tool, count: n))
            case .fence, .grindingStone:
                let farmItem: World.FarmItem = item.product == .fence ? .fence : .grindingStone
                var items = house.farmItems ?? []
                guard !items.count.addingReportingOverflow(n).overflow else { return false }
                items.append(contentsOf: repeatElement(farmItem, count: n))
                house.farmItems = items
            case .furniture, .woodDecoration, .ironDecoration, .stoneDecoration:
                guard add(&house.goods, n) else { return false }
                var identified = house.identifiedGoods ?? []
                if let index = identified.firstIndex(where: { $0.product == item.product }) {
                    guard add(&identified[index].quantity, n) else { return false }
                } else {
                    identified.append(item)
                }
                house.identifiedGoods = identified
            }
        }
        guard house.budget >= 0, (house.housingTaxDebt ?? 0) >= 0 else { return false }
        let repayment = min(property.proceeds, house.housingTaxDebt ?? 0)
        guard add(&house.budget, property.proceeds - repayment),
              !world.queenEarned.addingReportingOverflow(repayment).overflow else { return false }
        house.housingTaxDebt = (house.housingTaxDebt ?? 0) - repayment
        world.houses[h] = house
        world.queenEarned += repayment
        world.people[i].carriedMarketProperty = nil
        return true
    }

    func recordProductSale(_ offer: World.MarketOffer, quantity: Int) {
        guard quantity > 0, var sales = world.productSalesToday, sales.day == world.day else { return }
        guard let product = product(of: offer) else { return }
        if let index = sales.amounts.firstIndex(where: { $0.product == product }) {
            sales.amounts[index].quantity += quantity
        } else {
            sales.amounts.append(.init(product: product, quantity: quantity))
            sales.amounts.sort { $0.product.rawValue < $1.product.rawValue }
        }
        world.productSalesToday = sales
    }

    func emitTrade(_ offer: World.MarketOffer, quantity: Int, buyer: World.Person?, market: World.Building,
                   visitorBuyer: Bool = false) {
        recordProductSale(offer, quantity: quantity)
        let seller = world.people.first { $0.id == offer.sellerID }
        let item = offer.tool?.rawValue ?? offer.farmItem?.rawValue ?? offer.product?.rawValue
            ?? (visitorBuyer && offer.resource == .luxury ? "bricks" : offer.resource.rawValue)
        var facts = buildingFacts(market)
        facts.append(EventFact(key: "seller", text: seller?.name, number: nil, entityID: offer.sellerID))
        facts.append(EventFact(key: "buyer", text: visitorBuyer ? "visitor" : (buyer?.name ?? "queen"), number: nil, entityID: buyer?.id))
        facts.append(EventFact(key: "item", text: item, number: nil, entityID: nil))
        facts.append(EventFact(key: "quantity", text: nil, number: quantity, entityID: nil))
        facts.append(EventFact(key: "price", text: nil, number: quantity * offer.price, entityID: nil))
        emit(.marketTrade, severity: .low, details: facts)
    }

    // TODO(design): Which non-food materials must be reserved for household needs?
    func marketOfferResource(_ house: Int) -> (ResourceKind, Int)? {
        let h = world.houses[house]
        let need = world.people.filter { !$0.isDead && $0.homeID == h.id }.reduce(0) {
            $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay)
        }
        let reserve = need * Balance.marketFoodReserveDays
        // D-421: at maximum risk, offer available housing inputs ahead of
        // food and luxuries, including stock reserved for slower upgrades.
        if maximumHousingPriority(), let missing = newHouseMaterialShortfall() {
            if missing.wood > 0, h.wood > 0 { return (.wood, h.wood) }
            if missing.iron > 0, h.iron > 0 { return (.iron, h.iron) }
            if missing.stone > 0, h.stone > 0 { return (.stone, h.stone) }
        }
        if h.food > reserve {
            guard let stock = houseFoodInventory(at: house),
                  let amount = stock.maximumWholeTransfer(upTo: h.food - reserve) else {
                world.simulationError = "Invalid household food offered for sale at house \(h.id)."
                return nil
            }
            if amount > 0 { return (.food, amount) }
        }
        // TODO(design): Reserve one tool per eligible household member before
        // selling; choose the first surplus kind in catalogue order.
        for tool in World.ToolKind.allCases {
            let count = h.tools.filter { $0 == tool }.count
            let reserve = world.people.filter { !$0.isDead && $0.homeID == h.id && needsTool(tool, person: $0) }.count
            if count > reserve { return (.luxury, count - reserve) }
        }
        if let item = h.farmItems?.first { return (.luxury, h.farmItems!.filter { $0 == item }.count) }
        // D-387: survival takes priority over reserving raw upgrade stock.
        let target = h.food >= need ? upgradeRequirements(h) : nil
        let wood = max(0, h.wood - (target?.wood ?? 0))
        let iron = max(0, h.iron - (target?.iron ?? 0))
        let bricks = max(0, h.bricks - (target?.bricks ?? 0))
        if bricks > 0 { return (.luxury, bricks) }
        if wood > 0 { return (.wood, wood) }
        if iron > 0 { return (.iron, iron) }
        let stone = max(0, h.stone - craftStoneReserve(h))
        if stone > 0 { return (.stone, stone) }
        if h.nails > 0 { return (.luxury, h.nails) }
        if let item = (h.identifiedGoods ?? []).first(where: { $0.quantity > 0 }) { return (.luxury, item.quantity) }
        return nil
    }

    // D-412/D-396: retain one workday's stone for a household brickmaker.
    func craftStoneReserve(_ house: World.House) -> Int {
        guard (upgradeShortfall(house)?.bricks ?? 0) > 0,
              world.people.contains(where: { !$0.isDead && $0.kind == .adult && $0.homeID == house.id && skill($0, .stoneWorking) >= Balance.brickCraftMinimumSkill }) else { return 0 }
        return Balance.craftingInputPerWorker
    }

    func craftStoneShortfall(_ house: World.House) -> Int {
        let incoming = world.people.filter { !$0.isDead && $0.homeID == house.id }.reduce(0) { $0 + ($1.carriedCraftStone ?? 0) }
        let offered = world.allMarketOffers.filter { $0.houseID == house.id && $0.resource == .stone }.reduce(0) { $0 + $1.remaining }
        return max(0, craftStoneReserve(house) - house.stone - incoming - offered)
    }

    // D-417/D-462: use the agreed risk balance to plan ahead for births.
    func householdWantsUpgrade(_ house: World.House) -> Bool {
        let count = world.occupiedHouseSlots(house.id)
        guard count > 0 else { return false }
        let earlySlots = Int(world.riskEffect(for: house) * Balance.riskUpgradeEarlySlotsPerLevel)
        return count + earlySlots >= Balance.houseCapacity(level: house.level)
    }

    // D-411: plan the next upgrade using the household's best available builder.
    func upgradeRequirements(_ house: World.House) -> (wood: Int, iron: Int, bricks: Int)? {
        let residents = world.people.filter { !$0.isDead && $0.homeID == house.id }
        guard householdWantsUpgrade(house), house.level < Balance.maximumHouseLevel,
              !(world.constructionProject?.building.id == house.id && world.constructionProject?.needsRestartPayment == false) else { return nil }
        if let project = world.constructionProject, project.building.id == house.id, project.needsRestartPayment {
            return (project.wood, project.iron, project.masonry)
        }
        let level = residents.filter { $0.kind == .adult }.map { skill($0, .buildingEfficiency) }.max() ?? 0
        // TODO(design): if nobody can build yet, reserve for a level-one builder.
        let costs = houseUpgradeMaterials(level: house.level + 1, skill: max(Balance.minimumWorkSkill, level))
        return (costs.0, costs.1, costs.2)
    }

    func upgradeShortfall(_ house: World.House) -> (wood: Int, iron: Int, bricks: Int)? {
        guard let required = upgradeRequirements(house) else { return nil }
        let people = world.people.filter { !$0.isDead && $0.homeID == house.id }
        let offers = world.allMarketOffers.filter { $0.houseID == house.id }
        let offeredWood = offers.filter { $0.resource == .wood }.reduce(0) { $0 + $1.remaining }
        let offeredIron = offers.filter { $0.resource == .iron }.reduce(0) { $0 + $1.remaining }
        let offeredBricks = offers.filter { $0.resource == .luxury && $0.tool == nil && $0.farmItem == nil && $0.product == nil }.reduce(0) { $0 + $1.remaining }
        return (max(0, required.wood - house.wood - offeredWood - people.reduce(0) { $0 + ($1.carriedUpgradeWood ?? 0) }),
                max(0, required.iron - house.iron - offeredIron - people.reduce(0) { $0 + ($1.carriedUpgradeIron ?? 0) }),
                max(0, required.bricks - house.bricks - offeredBricks - people.reduce(0) { $0 + $1.carriedBricks }))
    }

    func prepareFirstMarket() {
        guard !world.firstMarketBuilt, world.firstMarketProject == nil,
              !world.buildings.contains(where: { $0.type == .market }),
              let eligible = world.firstMarketEligibleDay, world.day >= eligible,
              world.people.contains(where: { person in
                  !person.isDead && person.kind == .adult && world.houses.contains {
                      $0.id == person.homeID && ($0.food > 0 || $0.wood > 0 || $0.iron > 0 || $0.stone > 0 || $0.goods > 0 || $0.nails > 0 || $0.bricks > 0 || !$0.tools.isEmpty || !($0.farmItems ?? []).isEmpty)
                  }
              }), let name = generateBuildingName(.market) else { return }
        guard let position = world.newBuildingPosition() else { return }
        let building = World.Building(id: world.nextID, name: name, type: .market, position: position)
        world.nextID += 1
        world.firstMarketProject = .init(building: building)
        world.queenSpent += Balance.firstMarketCost
        world.queenSpentToday += Balance.firstMarketCost
        emit(.buildingWorkStarted, severity: .low, details: buildingFacts(building))
    }

    func finishFirstMarketWork() {
        guard var project = world.firstMarketProject else { return }
        let workers = world.people.filter {
            !$0.isDead && $0.workedToday && $0.job?.kind == .builder &&
                $0.job?.divineConstruction == nil && $0.job?.buildingID == project.building.id
        }
        if workers.isEmpty && project.divineWorkedDay != world.day {
            project.idleDays += 1
            if project.idleDays >= Balance.marketUnusedDaysBeforeCollapse && !project.needsRestartPayment {
                project.workUnits = 0
                project.needsRestartPayment = true
                emit(.constructionAbandoned, severity: .normal, details: buildingFacts(project.building))
            }
        } else {
            project.idleDays = 0
            project.workUnits += workers.reduce(0) { $0 + builderWorkUnits($1) }
        }
        if project.workUnits >= Balance.firstMarketWorkUnits {
            world.buildings.append(project.building)
            world.firstMarketBuilt = true
            world.firstMarketProject = nil
            finishDivineOrdersForCompletedConstruction(projectID: project.building.id)
            emit(.buildingCompleted, severity: .normal, details: buildingFacts(project.building))
        } else { world.firstMarketProject = project }
    }

    func scheduleFirstMarketIfNeeded() {
        guard !world.firstMarketBuilt, world.firstMarketProject == nil, world.firstMarketEligibleDay == nil,
              world.people.contains(where: { person in
                  !person.isDead && person.kind == .adult && world.houses.contains { $0.id == person.homeID && ($0.food > 0 || $0.wood > 0 || $0.iron > 0 || $0.stone > 0 || $0.goods > 0 || $0.nails > 0 || $0.bricks > 0 || !$0.tools.isEmpty || !($0.farmItems ?? []).isEmpty) }
              }) else { return }
        world.firstMarketEligibleDay = world.day + 1
    }

    // D-432: more potential offers than the markets' total places means another market is needed.
    func marketPlacesShort() -> Bool {
        let marketCount = world.buildings.filter { $0.type == .market }.count
        guard marketCount > 0 else { return false }
        let potential = world.houses.indices.filter { marketOfferResource($0) != nil }.reduce(0) { total, h in
            total + world.people.filter { !$0.isDead && $0.kind == .adult && $0.homeID == world.houses[h].id }.count
        }
        return potential > marketCount * Balance.marketOfferSlots
    }

    // D-434: the market closest to a position (by walking time), lowest ID on ties.
    func closestMarket(to position: GridPoint) -> World.Building? {
        var best: (market: World.Building, minutes: Double)?
        for market in world.buildings where market.type == .market {
            guard let r = route(position, market.position) else { continue }
            if let cur = best, (cur.minutes, cur.market.id) <= (r.minutes, market.id) { continue }
            best = (market, r.minutes)
        }
        return best?.market
    }

    /// Selects the market day a person trades in (their own offer, else the closest to home).
    @discardableResult
    func selectMarketDay(for i: Int) -> Bool {
        guard let days = world.marketDays, !days.isEmpty else { return false }
        if let k = days.firstIndex(where: { $0.offers.contains { $0.sellerID == world.people[i].id } }) {
            world.activeMarketDay = k; return true
        }
        guard let home = world.houses.first(where: { $0.id == world.people[i].homeID }),
              let market = closestMarket(to: home.position),
              let k = days.firstIndex(where: { $0.buildingID == market.id }) else {
            world.activeMarketDay = 0; return true
        }
        world.activeMarketDay = k
        return true
    }

    func queenCanReachFirstMarket(close: Int, outwardMinutes: Int, returnMinutes: Int) -> Bool {
        close - Balance.queenArrivalBeforeClose - outwardMinutes - Balance.bridgeTransitionMinutes >= Balance.queenEarliestDepartureMinute &&
        close - Balance.queenShoppingBeforeClose + returnMinutes + Balance.bridgeTransitionMinutes <= Balance.dinnerMinute
    }

    func prepareMarketDay() {
        world.marketDays = nil
        world.activeMarketDay = nil
        for market in world.buildings.filter({ $0.type == .market }).sorted(by: { $0.id < $1.id }) {
            prepareMarketDay(at: market)
        }
    }

    /// Select only after carried-over divine offers have been merged, so
    /// every eligible market participates in the same seeded choice.
    func planQueenMarketDay() {
        let choices = (world.marketDays ?? []).filter { $0.queenArrival != nil }
        let first = choices.count == 1 ? choices.first : choices.randomElement(using: &world.rng)
        world.queenMarketTrip = .init(day: world.day, phase: first == nil ? .done : .planned,
                                      marketID: first?.buildingID, position: world.main.position,
                                      usesCarriage: true)
    }

    /// Reserve an ordinary market offer from this seller's household.
    /// The caller decides when the seller is entitled to take household stock;
    /// this helper does not move goods to a resident who is away from home.
    func reserveMarketOffer(for i: Int) -> World.MarketOffer? {
        guard let h = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }),
              let (resource, amount) = marketOfferResource(h) else { return nil }
        let tool = resource == .luxury ? World.ToolKind.allCases.first { tool in
            let count = world.houses[h].tools.filter { $0 == tool }.count
            let reserve = world.people.filter { !$0.isDead && $0.homeID == world.houses[h].id && needsTool(tool, person: $0) }.count
            return count > reserve
        } : nil
        let farmItem = resource == .luxury && tool == nil ? world.houses[h].farmItems?.first : nil
        let reservedBricks = world.houses[h].food >= world.people.filter { !$0.isDead && $0.homeID == world.houses[h].id }.reduce(0, { $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay) })
            ? (upgradeRequirements(world.houses[h])?.bricks ?? 0) : 0
        let named: World.SoldProduct? = resource == .luxury && tool == nil && farmItem == nil && world.houses[h].bricks <= reservedBricks
            ? (world.houses[h].nails > 0 ? .nails : world.houses[h].identifiedGoods?.first(where: { $0.quantity > 0 })?.product) : nil
        switch resource {
        case .food:
            guard var foods = houseFoodInventory(at: h) else { return nil }
            var compositionRNG = world.foodCompositionRNG ??
                SplitMix64(seed: world.seed ^ 0x464F_4F44_5459_5045)
            guard let offered = foods.transferWholeItems(amount, using: &compositionRNG) else { return nil }
            world.houses[h].food -= amount
            world.houses[h].foodInventory = foods
            world.foodCompositionRNG = compositionRNG
            // The aggregate offer remains unchanged; subtype units travel with it.
            let foodKind = offered.amounts.count == 1 ? offered.amounts[0].kind : nil
            let level = max(Balance.minimumWorkSkill, skill(world.people[i], .trading))
            let price = (Balance.basicMarketPrice * (Balance.marketPriceScale + max(0, level - 1)) + Balance.marketPriceScale / 2) / Balance.marketPriceScale
            return .init(sellerID: world.people[i].id, houseID: world.houses[h].id,
                         resource: .food, remaining: amount, price: price,
                         foodKind: foodKind, foodInventory: offered, tradingXPCredited: false)
        case .wood: world.houses[h].wood -= amount
        case .iron: world.houses[h].iron -= amount
        case .stone: world.houses[h].stone -= amount
        case .luxury:
            if let farmItem { world.houses[h].farmItems?.removeAll { $0 == farmItem } }
            else if let named {
                if named == .nails { world.houses[h].nails -= amount }
                else {
                    world.houses[h].goods -= amount
                    adjustProducts(&world.houses[h].identifiedGoods, product: named, amount: -amount)
                }
            }
            else if tool == nil { world.houses[h].bricks -= amount }
            else {
                for _ in 0..<amount {
                    if let index = world.houses[h].tools.firstIndex(where: { $0 == tool }) { world.houses[h].tools.remove(at: index) }
                }
            }
        }
        let level = max(Balance.minimumWorkSkill, skill(world.people[i], .trading))
        let namedPrice = named == .nails ? Balance.nailBasePrice : (named == .furniture ? Balance.furnitureBasePrice : Balance.decorationBasePrice)
        let basePrice = resource == .luxury ? (farmItem?.price ?? (named != nil ? namedPrice : (tool == nil ? Balance.brickBasePrice : Balance.toolBasePrice))) : Balance.basicMarketPrice
        let price = (basePrice * (Balance.marketPriceScale + max(0, level - 1)) + Balance.marketPriceScale / 2) / Balance.marketPriceScale
        return .init(sellerID: world.people[i].id, houseID: world.houses[h].id, resource: resource, remaining: amount, price: price, tool: tool, farmItem: farmItem, product: named, tradingXPCredited: false)
    }

    private func prepareMarketDay(at market: World.Building) {
        var sellers = world.people.indices.filter {
            world.people[$0].job?.kind == .market &&
                world.people[$0].job?.divineMarket == nil &&
                world.people[$0].job?.buildingID == market.id
        }
        // D-434: the seller living closest to this market has precedence, then lowest ID.
        sellers.sort { a, b in
            func minutes(_ i: Int) -> Double {
                world.houses.first { $0.id == world.people[i].homeID }.flatMap { route($0.position, market.position)?.minutes } ?? .infinity
            }
            let ma = minutes(a), mb = minutes(b)
            return ma == mb ? world.people[a].id < world.people[b].id : ma < mb
        }
        var offers: [World.MarketOffer] = []
        for i in sellers {
            guard let offer = reserveMarketOffer(for: i) else {
                world.people[i].job = nil
                continue
            }
            offers.append(offer)
        }
        guard !offers.isEmpty else { return }
        var close = Balance.dinnerMinute
        for offer in offers {
            guard let home = world.houses.first(where: { $0.id == offer.houseID }),
                  let trip = route(market.position, home.position) else { continue }
            close = min(close, Balance.dinnerMinute - Int(ceil(trip.minutes)))
        }
        for i in sellers where offers.contains(where: { $0.sellerID == world.people[i].id }) {
            world.people[i].job?.returnMinute = close
        }
        if let price = offers.filter({ $0.resource == .food }).map(\.price).min() { world.lastFoodPrice = price }
        var day = World.MarketDay(buildingID: market.id, closeMinute: close, offers: offers)
        day.dynamicStalls = true
        if let outward = route(world.main.position, market.position), let back = route(market.position, world.main.position),
           queenCanReachFirstMarket(close: close, outwardMinutes: Int(ceil(outward.minutes)),
                                    returnMinutes: Int(ceil(back.minutes))) {
            day.queenArrival = close - Balance.queenArrivalBeforeClose
            day.queenReturn = close - Balance.queenShoppingBeforeClose + Int(ceil(back.minutes)) + Balance.bridgeTransitionMinutes
        }
        world.marketDays = (world.marketDays ?? []) + [day]
    }

    private func sellerPresent(_ offer: World.MarketOffer, market: World.Building) -> Bool {
        guard let seller = world.people.first(where: { $0.id == offer.sellerID }) else { return false }
        return (world.marketDay?.dynamicStalls != true || offer.stall != nil) &&
            !seller.isDead && seller.position == market.position && seller.journey == nil && seller.job?.finished == false
    }

    func refreshMarketStalls(arrivals: [(ID, Double)] = [], asOf: Double? = nil, force: Bool = true) {
        guard var days = world.marketDays else { return }
        for d in days.indices where days[d].dynamicStalls == true {
            guard let market = world.buildings.first(where: { $0.id == days[d].buildingID }) else { continue }
            var changed = force || !arrivals.isEmpty ||
                ((asOf ?? Double(world.minute)) >= Double(Balance.workStartMinute) &&
                 days[d].offers.contains { $0.stall != nil && $0.tradingXPCredited == false })
            for o in days[d].offers.indices {
                let offer = days[d].offers[o]
                guard let seller = world.people.first(where: { $0.id == offer.sellerID }),
                      !seller.isDead, seller.job?.finished == false, seller.journey == nil,
                      seller.position == market.position, offer.remaining > 0 else {
                    if offer.stall != nil { changed = true }
                    days[d].offers[o].stall = nil
                    continue
                }
                if offer.arrivedAt == nil {
                    changed = true
                    days[d].offers[o].arrivedAt = arrivals.first(where: { $0.0 == offer.sellerID })?.1 ?? Double(world.minute)
                }
            }
            guard changed else { continue }
            let present = days[d].offers.indices.filter { index in
                let offer = days[d].offers[index]
                return offer.remaining > 0 && offer.arrivedAt != nil &&
                    (asOf == nil || offer.arrivedAt! <= asOf!) && world.people.contains {
                    $0.id == offer.sellerID && !$0.isDead && $0.job?.finished == false &&
                        $0.journey == nil && $0.position == market.position
                }
            }.sorted { a, b in
                let x = days[d].offers[a], y = days[d].offers[b]
                if x.arrivedAt != y.arrivedAt { return x.arrivedAt! < y.arrivedAt! }
                let dx = world.houses.first(where: { $0.id == x.houseID }).flatMap { route($0.position, market.position)?.minutes } ?? .infinity
                let dy = world.houses.first(where: { $0.id == y.houseID }).flatMap { route($0.position, market.position)?.minutes } ?? .infinity
                // D-397 orders otherwise simultaneous events by worker ID.
                return dx == dy ? x.sellerID < y.sellerID : dx < dy
            }
            // A divine order reserves its place, but cannot evict an
            // already-working seller. Admit those sellers first, then new
            // arrivals in the market's existing order. Assign priority
            // places only among admitted sellers.
            let orderedPresent = present.filter { index in
                world.people.contains {
                    $0.id == days[d].offers[index].sellerID && $0.job?.divineMarket != nil
                }
            }
            let occupiedPresent = present.filter {
                days[d].offers[$0].stall != nil && !orderedPresent.contains($0)
            }
            let newPresent = present.filter { !orderedPresent.contains($0) && !occupiedPresent.contains($0) }
            var assignments: [Int: Int] = [:]
            var occupied = Set<Int>()
            let presentIDs = Set(present.map { days[d].offers[$0].sellerID })
            let absentReservations = world.people.filter {
                !$0.isDead && $0.job?.kind == .market && $0.job?.buildingID == market.id &&
                    $0.job?.finished == false && $0.job?.divineMarket != nil &&
                    !presentIDs.contains($0.id)
            }.count
            // Reserve only places that are not already occupied. This avoids
            // evicting an existing seller when an order starts (D-587).
            let existingSlots = Set(present.compactMap { days[d].offers[$0].stall })
            let unoccupiedSlots = (0..<Balance.marketOfferSlots).reversed().filter {
                !existingSlots.contains($0)
            }
            occupied.formUnion(unoccupiedSlots.prefix(absentReservations))
            let admitted: [Int]
            if orderedPresent.isEmpty && absentReservations == 0 {
                admitted = present
            } else {
                let limit = max(0, Balance.marketOfferSlots - occupied.count)
                var chosen = Array((orderedPresent + occupiedPresent).prefix(limit))
                for (slot, kind) in Balance.marketPriorityKinds.enumerated() where !occupied.contains(slot) {
                    if chosen.count < limit,
                       !chosen.contains(where: { days[d].offers[$0].resource == kind }),
                       let index = newPresent.first(where: { days[d].offers[$0].resource == kind }) {
                        chosen.append(index)
                    }
                }
                for index in newPresent where chosen.count < limit && !chosen.contains(index) {
                    chosen.append(index)
                }
                admitted = chosen
            }
            for (slot, kind) in Balance.marketPriorityKinds.enumerated() {
                if !occupied.contains(slot),
                   let index = admitted.first(where: { days[d].offers[$0].resource == kind }) {
                    assignments[index] = slot
                    occupied.insert(slot)
                }
            }
            for index in admitted where assignments[index] == nil {
                if let slot = days[d].offers[index].stall, !occupied.contains(slot) {
                    assignments[index] = slot
                    occupied.insert(slot)
                }
            }
            let slots = Array(Balance.marketPriorityKinds.count..<Balance.marketOfferSlots) + Array(Balance.marketPriorityKinds.indices)
            for index in admitted where assignments[index] == nil {
                guard let slot = slots.first(where: { !occupied.contains($0) }) else { break }
                assignments[index] = slot
                occupied.insert(slot)
            }
            for index in days[d].offers.indices { days[d].offers[index].stall = assignments[index] }
            if (asOf ?? Double(world.minute)) >= Double(Balance.workStartMinute) {
                for index in assignments.keys.sorted(by: {
                    days[d].offers[$0].sellerID < days[d].offers[$1].sellerID
                }) {
                    if let person = world.people.firstIndex(where: { $0.id == days[d].offers[index].sellerID }) {
                        if days[d].offers[index].tradingXPCredited == false {
                            let amount = days[d].offers[index].remaining
                            days[d].offers[index].tradingXPCredited = true
                            awardResidentXP(person, skill: .trading,
                                amount: Double(amount) * Double(Balance.residentItemXP))
                        }
                        world.people[person].workedToday = true
                        if let buildingIndex = world.buildings.firstIndex(where: { $0.id == days[d].buildingID }) {
                            world.buildings[buildingIndex].marketWorkedDay = world.day
                        }
                        if let job = world.people[person].job {
                            recordFarmSettlementWork(person, job: job, qualifies: true)
                        }
                    }
                }
            }
        }
        world.marketDays = days
    }

    // Keep the offer until the seller returns: proceeds are settled at home.
    func departSoldOutSellers(asOf: Double? = nil) {
        guard var day = world.marketDay,
              let market = world.buildings.first(where: { $0.id == day.buildingID }) else { return }
        var departed = false
        for index in day.offers.indices where day.offers[index].remaining == 0 && day.offers[index].sold > 0 {
            let offer = day.offers[index]
            guard let i = world.people.firstIndex(where: { $0.id == offer.sellerID }),
                  sellerPresent(offer, market: market),
                  let home = world.houses.first(where: { $0.id == world.people[i].homeID }),
                  route(market.position, home.position) != nil else { continue }
            world.people[i].workedToday = true
            if let job = world.people[i].job {
                recordFarmSettlementWork(i, job: job, qualifies: true)
            }
            world.people[i].job?.finished = true
            world.people[i].job?.divineMarket = nil
            day.offers[index].stall = nil
            send(i, to: home.position, purpose: .home)
            departed = true
        }
        guard departed else { return }
        recalculateMarketClosing(&day, market: market)
        world.marketDay = day
        refreshMarketStalls(asOf: asOf)
    }

    func recalculateMarketClosing(_ day: inout World.MarketDay, market: World.Building) {
        let remaining = day.offers.filter { offer in
            offer.remaining > 0 && world.people.contains {
                $0.id == offer.sellerID && !$0.isDead && $0.job?.finished == false
            }
        }
        if remaining.isEmpty {
            day.closeMinute = world.minute
            if !day.queenShoppingDone { day.queenArrival = nil; day.queenReturn = nil }
        } else {
            var close = Balance.dinnerMinute
            for offer in remaining {
                guard let seller = world.people.first(where: { $0.id == offer.sellerID }),
                      let home = world.houses.first(where: { $0.id == seller.homeID }),
                      let trip = route(market.position, home.position) else { continue }
                close = min(close, Balance.dinnerMinute - Int(ceil(trip.minutes)))
            }
            day.closeMinute = close
            for offer in remaining {
                if let i = world.people.firstIndex(where: { $0.id == offer.sellerID }) {
                    world.people[i].job?.returnMinute = close
                }
            }
            if !day.queenShoppingDone, let arrival = day.queenArrival,
               let back = route(market.position, world.main.position) {
                let returnMinute = close - Balance.queenShoppingBeforeClose + Int(ceil(back.minutes)) + Balance.bridgeTransitionMinutes
                if returnMinute > Balance.dinnerMinute {
                    day.queenArrival = nil
                    day.queenReturn = nil
                } else {
                    if world.minute < arrival { day.queenArrival = close - Balance.queenArrivalBeforeClose }
                    day.queenReturn = returnMinute
                }
            }
        }
    }

    func finishMarketDay() {
        for i in world.buildings.indices.reversed() where world.buildings[i].type == .market {
            let id = world.buildings[i].id
            let used = marketWasWorkedToday(id) || (world.marketDays ?? []).first { $0.buildingID == id }?.offers.contains { offer in
                world.people.contains { $0.id == offer.sellerID && $0.workedToday }
            } == true
            world.buildings[i].unusedDays = used ? 0 : world.buildings[i].unusedDays + 1
            // D-432: the last remaining market never collapses from disuse.
            if world.buildings[i].unusedDays >= Balance.marketUnusedDaysBeforeCollapse,
               world.buildings.filter({ $0.type == .market }).count > 1 {
                let building = world.buildings.remove(at: i)
                emit(.buildingCollapse, severity: .high, details: buildingFacts(building))
            }
        }
        world.marketDay = nil
    }

    func recordSellerEarnings(sellerID: ID, amount: Int) {
        guard amount > 0, let index = world.people.firstIndex(where: { $0.id == sellerID }),
              let earned = world.people[index].earnedToday else { return }
        world.people[index].earnedToday = earned + amount
    }

    func advanceMarketMinute() {
        refreshMarketStalls(force: false)
        if world.minute == Balance.workStartMinute {
            for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) where !world.people[i].isDead && world.people[i].job == nil {
                beginFoodErrand(i)
            }
        }
        for d in 0..<(world.marketDays?.count ?? 0) {
            world.activeMarketDay = d
            advanceMarketDayMinute()
        }
        world.activeMarketDay = nil
    }

    private func advanceMarketDayMinute() {
        if let day = world.marketDay, day.opened != true, world.minute >= Balance.workStartMinute,
           let market = world.buildings.first(where: { $0.id == day.buildingID }),
           day.offers.contains(where: { sellerPresent($0, market: market) }) {
            world.marketDay?.opened = true
            emit(.marketOpened, severity: .normal, details: buildingFacts(market))
        }
        if world.minute == Balance.workStartMinute, let day = world.marketDay {
            buyForWaitingMarketSellers(at: day.buildingID, before: Double(world.minute) + 1)
        }
        guard var day = world.marketDay, let market = world.buildings.first(where: { $0.id == day.buildingID }) else { return }
        if !day.queenShoppingDone, let trip = world.queenMarketTrip,
           trip.day == world.day, trip.phase == .waiting, trip.marketID == day.buildingID,
           world.minute >= day.closeMinute - Balance.queenShoppingBeforeClose,
           world.minute < day.closeMinute,
           let home = route(market.position, world.main.position),
           world.minute + Int(ceil(home.minutes)) + Balance.bridgeTransitionMinutes <= Balance.dinnerMinute {
            day.queenShoppingDone = true
            var units: [(offer: Int, food: FoodKind?)] = []
            for i in day.offers.indices where sellerPresent(day.offers[i], market: market) {
                if day.offers[i].resource == .food {
                    guard let stock = day.offers[i].foodInventory, stock.isValid,
                          stock.total == day.offers[i].remaining,
                          stock.amounts.allSatisfy({ $0.quantity % $0.kind.pointsPerItem == 0 }) else {
                        world.simulationError = "Invalid market food offered to the queen."
                        return
                    }
                    for amount in stock.amounts {
                        units.append(contentsOf: repeatElement((offer: i, food: Optional(amount.kind)),
                                                              count: amount.quantity / amount.kind.pointsPerItem))
                    }
                } else {
                    units.append(contentsOf: repeatElement((offer: i, food: Optional<FoodKind>.none),
                                                          count: day.offers[i].remaining))
                }
            }
            units.shuffle(using: &world.rng)
            if queenPrioritizesMarketFood {
                units = units.filter { day.offers[$0.offer].resource == .food } + units.filter { day.offers[$0.offer].resource != .food }
            }
            if maximumHousingPriority(), let missing = newHouseMaterialShortfall() {
                // Stable partition after the seeded shuffle: residents have
                // already bought, and the queen buys needed inputs first.
                units = units.filter { unit in
                    let i = unit.offer
                    return (day.offers[i].resource == .wood && missing.wood > 0) ||
                    (day.offers[i].resource == .iron && missing.iron > 0) ||
                    (day.offers[i].resource == .stone && missing.stone > 0)
                } + units.filter { unit in
                    let i = unit.offer
                    return !((day.offers[i].resource == .wood && missing.wood > 0) ||
                      (day.offers[i].resource == .iron && missing.iron > 0) ||
                      (day.offers[i].resource == .stone && missing.stone > 0))
                }
            }
            let previousSales = day.offers.map(\.sold)
            // D-318: every offered unit retains its independent 75% roll.
            for unit in units where world.rng.nextUnit() < Balance.queenPurchaseChance {
                let i = unit.offer
                let quantity = unit.food?.pointsPerItem ?? 1
                let (price, overflow) = day.offers[i].price.multipliedReportingOverflow(by: quantity)
                guard !overflow, !day.offers[i].sold.addingReportingOverflow(quantity).overflow,
                      !day.offers[i].proceeds.addingReportingOverflow(price).overflow,
                      !world.queenSpent.addingReportingOverflow(price).overflow,
                      !world.queenSpentToday.addingReportingOverflow(price).overflow else {
                    world.simulationError = "Market purchase overflow for the queen."
                    return
                }
                if let kind = unit.food {
                    guard var stock = day.offers[i].foodInventory, stock.remove(quantity, of: kind),
                          var queenStock = (day.queenFoodInventory ?? .distributed(day.queenFood))
                            .reconciled(to: day.queenFood),
                          !day.queenFood.addingReportingOverflow(quantity).overflow,
                          queenStock.add(quantity, of: kind) else {
                        world.simulationError = "Cannot settle market food purchased by the queen."
                        return
                    }
                    day.offers[i].foodInventory = stock
                    day.offers[i].foodKind = stock.amounts.count == 1 ? stock.amounts.first?.kind : nil
                    day.queenFoodInventory = queenStock
                }
                day.offers[i].remaining -= quantity
                day.offers[i].sold += quantity
                day.offers[i].proceeds += price
                recordSellerEarnings(sellerID: day.offers[i].sellerID, amount: price)
                world.queenSpent += price
                world.queenSpentToday += price
                switch day.offers[i].resource {
                case .food:
                    day.queenFood += quantity
                case .wood: day.queenWood += 1
                case .iron: day.queenIron += 1
                case .stone: day.queenStone += 1
                case .luxury:
                    if let tool = day.offers[i].tool { day.queenTools.append(tool) }
                    else if let item = day.offers[i].farmItem { day.queenFarmItems = (day.queenFarmItems ?? []) + [item] }
                    else if let product = day.offers[i].product { adjustProducts(&day.queenProducts, product: product, amount: 1) }
                    else { day.queenBricks += 1 }
                }
            }
            for i in day.offers.indices where day.offers[i].sold > previousSales[i] {
                emitTrade(day.offers[i], quantity: day.offers[i].sold - previousSales[i], buyer: nil, market: market)
            }
        }
        world.marketDay = day
        departSoldOutSellers()
    }

    // Sellers already present get first opportunity when a new offer arrives.
    // Equal arrival times use the same saved RNG as other simultaneous buyers.
    func buyForWaitingMarketSellers(at marketID: ID, before time: Double) {
        guard let day = (world.marketDays ?? []).first(where: { $0.buildingID == marketID }),
              let market = world.buildings.first(where: { $0.id == marketID }),
              time >= Double(Balance.workStartMinute),
              time <= Double(day.closeMinute - Balance.queenShoppingBeforeClose) else { return }
        let sellers = day.offers.compactMap { offer -> (Int, Double)? in
            guard let i = world.people.firstIndex(where: { $0.id == offer.sellerID }),
                  !world.people[i].isDead, world.people[i].job?.kind == .market,
                  world.people[i].job?.finished == false, world.people[i].journey == nil,
                  world.people[i].position == market.position else { return nil }
            let arrival = offer.arrivedAt ?? -1
            return arrival < time ? (i, arrival) : nil
        }.sorted { $0.1 == $1.1 ? world.people[$0.0].id < world.people[$1.0].id : $0.1 < $1.1 }
        var first = 0
        while first < sellers.count {
            var end = first + 1
            while end < sellers.count && abs(sellers[end].1 - sellers[first].1) < 1e-9 { end += 1 }
            var tied = sellers[first..<end].map(\.0)
            if tied.count > 1 { tied.shuffle(using: &world.rng) }
            for i in tied where world.people[i].job?.finished == false {
                buyFood(i, returnHome: false, marketTime: time)
            }
            first = end
        }
    }

    private func settleMarketOffer(_ offer: inout World.MarketOffer) -> Bool {
        guard let h = world.houses.firstIndex(where: { $0.id == offer.houseID }) else { return false }
        let item = offer
        switch item.resource {
        case .food:
            guard let food = item.foodInventory?.reconciled(to: item.remaining) else {
                world.simulationError = "Cannot restore unsold food inventory for seller \(item.sellerID)."
                return false
            }
            guard addFood(food, toHouse: h) else {
                world.simulationError = "Cannot return unsold food to household \(item.houseID)."
                return false
            }
        case .wood: world.houses[h].wood += item.remaining
        case .iron: world.houses[h].iron += item.remaining
        case .stone: world.houses[h].stone += item.remaining
        case .luxury:
            if let tool = item.tool { world.houses[h].tools.append(contentsOf: repeatElement(tool, count: item.remaining)) }
            else if let farmItem = item.farmItem { world.houses[h].farmItems = (world.houses[h].farmItems ?? []) + Array(repeating: farmItem, count: item.remaining) }
            else if let product = item.product { addNamedProductToHouse(h, product: product, amount: item.remaining) }
            else { world.houses[h].bricks += item.remaining }
        }
        creditHouseholdBudget(houseID: world.houses[h].id, amount: item.proceeds)
        offer.remaining = 0
        offer.foodInventory = FoodInventory()
        offer.foodKind = nil
        offer.proceeds = 0
        offer.stall = nil
        return true
    }

    func settleSeller(_ i: Int) {
        guard selectMarketDay(for: i), var day = world.marketDay,
              let offer = day.offers.firstIndex(where: { $0.sellerID == world.people[i].id }),
              settleMarketOffer(&day.offers[offer]) else { return }
        world.marketDay = day
        refreshMarketStalls()
    }

    // D-363: an unreachable seller or one still travelling at closing cannot
    // sell. All sellers at a closing market leave together (D-354).
    func releaseDepartingMarketSellers() {
        let departures: [(Int, Bool)] = (world.marketDays ?? []).flatMap { day in
            day.offers.compactMap { offer in
                guard offer.remaining > 0,
                      let i = world.people.firstIndex(where: { $0.id == offer.sellerID }),
                      !world.people[i].isDead, world.people[i].job?.kind == .market,
                      world.people[i].job?.divineMarket == nil,
                      world.people[i].job?.finished == false,
                      let market = world.buildings.first(where: { $0.id == day.buildingID }) else { return nil }
                let person = world.people[i]
                let failedDeparture = person.journey == nil && person.position != market.position
                let closing = world.minute >= day.closeMinute
                guard failedDeparture || closing else { return nil }
                return (i, person.journey?.purpose == .workplace)
            }
        }.sorted { world.people[$0.0].id < world.people[$1.0].id }

        for (i, returningFromJourney) in departures {
            guard let home = world.houses.first(where: { $0.id == world.people[i].homeID }),
                  let position = world.people[i].position,
                  let path = route(position, home.position) else {
                world.simulationError = "Cannot return interrupted market seller \(world.people[i].id) home"
                return
            }
            let oldJourney = world.people[i].journey
            var homeJourney: World.Journey?
            if returningFromJourney, let journey = oldJourney, journey.remainingOnEdge > 0,
               journey.next >= 1, journey.next < journey.points.count,
               world.routeTimes(journey).progress > 0 {
                let timing = world.routeTimes(journey)
                guard let duration = timing.steps.first,
                      let back = world.currentPaceEdgeMinutes(max(0, duration - journey.remainingOnEdge),
                                                              onCurrentEdgeOf: journey) else {
                    world.simulationError = "Cannot reverse departing market seller's journey."
                    return
                }
                if back > 0 {
                    var reverse = World.Journey(purpose: .home, points: [journey.points[journey.next]] + path.points)
                    reverse.remainingOnEdge = back
                    homeJourney = reverse
                }
            }
            if homeJourney == nil, path.points.count > 1 {
                homeJourney = World.Journey(purpose: .home, points: path.points)
            }
            let staged = GameEngine(world: world)
            staged.world = world
            guard staged.stageMarketWorkInterruption(residentID: world.people[i].id) else {
                world.simulationError = "Cannot preserve departing seller's market property."
                return
            }
            staged.world.people[i].job?.finished = true
            staged.world.people[i].visitorReturningHome = true
            staged.collectingZeroFractionArrivals = collectingZeroFractionArrivals
            if let homeJourney {
                staged.world.people[i].journey = homeJourney
            } else {
                staged.world.people[i].journey = nil
                staged.arriveHome(i, allowErrand: false)
            }
            guard staged.world.failure == nil else {
                world.simulationError = "Cannot deliver departing seller's market property."
                return
            }
            world = staged.world
            pendingZeroFractionArrivals += staged.pendingZeroFractionArrivals
        }
    }

    /// Call before a seller abandons the market task, while their position and
    /// outgoing journey still describe where their reserved goods are.
    func releaseMarketReservation(for i: Int, asOf: Double? = nil) {
        guard world.people.indices.contains(i), var days = world.marketDays else { return }
        let person = world.people[i]
        for d in days.indices {
            guard let o = days[d].offers.firstIndex(where: { $0.sellerID == person.id }),
                  days[d].offers[o].remaining > 0 else { continue }
            let offer = days[d].offers[o]
            guard let h = world.houses.firstIndex(where: { $0.id == offer.houseID }) else {
                world.simulationError = "Cannot release market reservation for resident \(person.id): household not found"
                return
            }
            let home = world.houses[h].position
            let stillAtHome = (person.position == nil || person.position == home) &&
                (person.journey == nil ||
                 (person.journey?.next == 1 && world.routeTimes(person.journey).progress == 0))
            if stillAtHome {
                switch offer.resource {
                case .food:
                    guard let food = offer.foodInventory?.reconciled(to: offer.remaining),
                          addFood(food, toHouse: h) else {
                        world.simulationError = "Cannot return reserved market food to house \(offer.houseID)."
                        return
                    }
                case .wood: world.houses[h].wood += offer.remaining
                case .iron: world.houses[h].iron += offer.remaining
                case .stone: world.houses[h].stone += offer.remaining
                case .luxury:
                    if let tool = offer.tool {
                        world.houses[h].tools.append(contentsOf: repeatElement(tool, count: offer.remaining))
                    } else if let item = offer.farmItem {
                        world.houses[h].farmItems = (world.houses[h].farmItems ?? []) + Array(repeating: item, count: offer.remaining)
                    } else if let product = offer.product {
                        addNamedProductToHouse(h, product: product, amount: offer.remaining)
                    } else {
                        world.houses[h].bricks += offer.remaining
                    }
                }
            } else {
                switch offer.resource {
                case .food:
                    guard person.carriedAmount == 0 || person.carriedResource == .food else {
                        world.simulationError = "Cannot carry released market food for resident \(person.id): incompatible carried goods"
                        return
                    }
                    guard let foods = offer.foodInventory?.reconciled(to: offer.remaining),
                          addCarriedFood(foods, to: i) else {
                        world.simulationError = "Cannot carry released market food for resident \(person.id)."
                        return
                    }
                case .wood: world.people[i].carriedUpgradeWood = (person.carriedUpgradeWood ?? 0) + offer.remaining
                case .iron: world.people[i].carriedUpgradeIron = (person.carriedUpgradeIron ?? 0) + offer.remaining
                case .stone: world.people[i].carriedCraftStone = (person.carriedCraftStone ?? 0) + offer.remaining
                case .luxury:
                    if let tool = offer.tool {
                        world.people[i].carriedTools.append(contentsOf: repeatElement(tool, count: offer.remaining))
                    } else if let item = offer.farmItem {
                        world.people[i].carriedFarmItems = (person.carriedFarmItems ?? []) + Array(repeating: item, count: offer.remaining)
                    } else if let product = offer.product {
                        adjustProducts(&world.people[i].carriedProducts, product: product, amount: offer.remaining)
                    } else {
                        world.people[i].carriedBricks += offer.remaining
                    }
                }
            }
            days[d].offers[o].remaining = 0
            days[d].offers[o].foodInventory = FoodInventory()
            days[d].offers[o].foodKind = nil
            days[d].offers[o].stall = nil
            if let market = world.buildings.first(where: { $0.id == days[d].buildingID }) {
                recalculateMarketClosing(&days[d], market: market)
            }
        }
        world.marketDays = days
        refreshMarketStalls(asOf: asOf)
    }

    /// D-569/D-586: normalize a seller before planning a replacement order.
    /// Even a caller operating on a staged engine must not retain partial
    /// reservation, skill or stall changes when validation fails.
    func stageMarketWorkInterruption(residentID: ID, asOf: Double? = nil) -> Bool {
        let staged = GameEngine(world: world)
        // Initializer migrations must not be included in this operation.
        staged.world = world
        // Before the market-day preparation an ordinary seller has an
        // assignment but no offer yet. Replacing it must not require a
        // reservation that has not been made.
        if let i = staged.world.people.firstIndex(where: { $0.id == residentID }),
           let job = staged.world.people[i].job, job.kind == .market,
           job.divineMarket == nil, !job.finished,
           staged.world.workStateDay == staged.world.day,
           staged.world.minute < staged.departureMinute,
           !staged.world.allMarketOffers.contains(where: { $0.sellerID == residentID }),
           let home = staged.world.houses.first(where: { $0.id == staged.world.people[i].homeID }),
           staged.world.people[i].journey == nil,
           (staged.world.people[i].position == nil || staged.world.people[i].position == home.position) {
            var validationPerson = staged.world.people[i]
            // Independent typed possessions are not part of this unreserved
            // offer and remain untouched for their physical home delivery.
            guard (validationPerson.carriedAmount == 0 && validationPerson.carriedResource == nil) ||
                    (validationPerson.carriedAmount > 0 && validationPerson.carriedResource != nil &&
                     validationPerson.carriedResource != .luxury),
                  validationPerson.carriedBricks >= 0, (validationPerson.carriedUpgradeWood ?? 0) >= 0,
                  (validationPerson.carriedUpgradeIron ?? 0) >= 0, (validationPerson.carriedCraftStone ?? 0) >= 0,
                  (validationPerson.carriedProducts ?? []).allSatisfy({
                      $0.quantity > 0 &&
                      [.nails, .furniture, .woodDecoration, .ironDecoration, .stoneDecoration].contains($0.product)
                  }),
                  validationPerson.carriedCraftOutputs?.allSatisfy({ Self.validCarriedCraftOutput($0) }) != false
            else { return false }
            validationPerson.carriedAmount = 0
            validationPerson.carriedResource = nil
            validationPerson.carriedTools = []
            validationPerson.carriedBricks = 0
            validationPerson.carriedUpgradeWood = nil
            validationPerson.carriedUpgradeIron = nil
            validationPerson.carriedCraftStone = nil
            validationPerson.carriedFarmItems = nil
            validationPerson.carriedProducts = nil
            validationPerson.carriedVisitorGifts = nil
            guard staged.canInterruptUnstartedResidentWork(validationPerson, job: job) else { return false }
            staged.world.people[i].position = home.position
            staged.world.people[i].job = World.Job(kind: .wood, buildingID: nil, skill: 0)
            world = staged.world
            return true
        }
        if let i = staged.world.people.firstIndex(where: { $0.id == residentID }),
           let job = staged.world.people[i].job,
           job.kind == .market, job.divineMarket?.phase == .collecting,
           !staged.world.allMarketOffers.contains(where: { $0.sellerID == residentID }) {
            let person = staged.world.people[i]
            guard !person.isDead, !job.finished, !person.workedToday,
                  person.collectedToday == 0,
                  let home = staged.world.houses.first(where: { $0.id == person.homeID }) else { return false }
            if let journey = person.journey {
                guard journey.purpose == .workplace, person.position != nil,
                      journey.next >= 1, journey.next < journey.points.count,
                      journey.points[journey.next - 1] == person.position,
                      journey.remainingOnEdge.isFinite, journey.remainingOnEdge >= 0,
                      let duration = staged.world.routeTimes(journey).steps.first,
                      duration.isFinite, duration > 0, journey.remainingOnEdge <= duration else { return false }
            }
            staged.world.people[i].position = person.position ?? home.position
            staged.world.people[i].job = World.Job(kind: .wood, buildingID: nil, skill: 0)
            world = staged.world
            return true
        }
        guard staged.stageMarketWorkInterruptionInPlace(residentID: residentID, asOf: asOf),
              staged.world.failure == nil else { return false }
        world = staged.world
        return true
    }

    private func stageMarketWorkInterruptionInPlace(residentID: ID, asOf: Double?) -> Bool {
        guard let i = world.people.firstIndex(where: { $0.id == residentID }),
              let job = world.people[i].job, job.kind == .market,
              !world.people[i].isDead,
              let h = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }),
              let days = world.marketDays else { return false }
        let person = world.people[i]
        let matches = days.indices.flatMap { d in
            days[d].offers.indices.compactMap { o in
                days[d].offers[o].sellerID == residentID ? (d, o) : nil
            }
        }
        guard matches.count == 1, let (d, o) = matches.first else { return false }
        let offer = days[d].offers[o]
        let variantCount = [offer.tool != nil, offer.farmItem != nil, offer.product != nil]
            .filter { $0 }.count
        let reservationHouse = world.houses.first(where: { $0.id == offer.houseID })
        let reservationAtHome = reservationHouse.map { home in
            !job.finished && (person.position == home.position ||
                (person.position == nil && person.homeID == home.id)) &&
                (person.journey == nil ||
                 (person.journey?.next == 1 && world.routeTimes(person.journey).progress == 0))
        } ?? false
        guard offer.remaining >= 0,
              offer.proceeds >= 0, offer.sold >= 0, offer.price >= 0,
              variantCount <= 1, offer.resource == .luxury || variantCount == 0,
              offer.product.map({
                  [.nails, .furniture, .woodDecoration, .ironDecoration, .stoneDecoration].contains($0)
              }) != false,
              days[d].buildingID == job.buildingID,
              (job.finished || world.buildings.contains(where: { $0.id == days[d].buildingID && $0.type == .market })),
              !(person.position == nil && person.homeID != offer.houseID && !job.finished),
              person.collectedToday == 0, person.schoolAttendedToday != true,
              person.visitorDeferredDinnerDay == nil,
              (person.carriedVisitorGifts ?? []).isEmpty,
              person.carriedCraftOutputs?.allSatisfy({ Self.validCarriedCraftOutput($0) }) != false,
              person.carriedAmount >= 0,
              (person.carriedAmount == 0 && person.carriedResource == nil) ||
                (person.carriedAmount > 0 && person.carriedResource != nil && person.carriedResource != .luxury),
              (person.carriedUpgradeWood ?? 0) >= 0, (person.carriedUpgradeIron ?? 0) >= 0,
              (person.carriedCraftStone ?? 0) >= 0, person.carriedBricks >= 0,
              (person.carriedProducts ?? []).allSatisfy({
                  $0.quantity > 0 &&
                  [.nails, .furniture, .woodDecoration, .ironDecoration, .stoneDecoration].contains($0.product)
              }),
              !reservationAtHome || reservationHouse.map({
                  canReleaseVisitorMarketOffer(offer, person: person, home: $0)
              }) == true
        else { return false }
        if let journey = person.journey {
            guard [.workplace, .home].contains(journey.purpose),
                  journey.next >= 1, journey.next < journey.points.count,
                  journey.points[journey.next - 1] == person.position,
                  journey.remainingOnEdge.isFinite, journey.remainingOnEdge >= 0,
                  let duration = world.routeTimes(journey).steps.first,
                  duration.isFinite, duration > 0, journey.remainingOnEdge <= duration else { return false }
        }
        var settlement = person.residentFarmSettlement ??
            ResidentFarmSettlement(carriedFood: 0, skillWorkDay: world.day, skillWork: [])
        guard settlement.carriedFood >= 0,
              (settlement.carriedMarketProceeds ?? 0) >= 0 else { return false }
        let actuallyOffered = (person.workedToday && world.workStateDay == world.day) ||
            (world.minute >= Balance.workStartMinute && !job.finished &&
             offer.stall != nil && offer.remaining > 0 && person.journey == nil &&
             world.buildings.contains { $0.id == days[d].buildingID && $0.position == person.position })
        if actuallyOffered {
            guard world.workStateDay == world.day else { return false }
            settlement.recordWork(day: world.day, skill: .trading, qualifies: true,
                                  workplaceID: job.buildingID, kind: .market)
            if let marketIndex = world.buildings.firstIndex(where: { $0.id == days[d].buildingID }) {
                world.buildings[marketIndex].marketWorkedDay = world.day
            }
        }

        // Stock that never left the original house remains there. Otherwise
        // it was carried with the seller, even if that house has since gone.
        if reservationAtHome { releaseMarketReservation(for: i, asOf: asOf) }
        guard world.failure == nil, var updatedDays = world.marketDays,
              updatedDays.indices.contains(d), updatedDays[d].offers.indices.contains(o) else { return false }
        updatedDays[d].offers.remove(at: o)
        if let market = world.buildings.first(where: { $0.id == updatedDays[d].buildingID }) {
            recalculateMarketClosing(&updatedDays[d], market: market)
        }
        world.marketDays = updatedDays

        let carrier = world.people[i]
        var property = carrier.carriedMarketProperty ?? .init(proceeds: 0, goods: [])
        guard property.proceeds >= 0, property.goods.allSatisfy({ $0.quantity > 0 }),
              Set(property.goods.map(\.product)).count == property.goods.count else { return false }
        let (proceeds, overflow) = property.proceeds.addingReportingOverflow(offer.proceeds)
        guard !overflow else { return false }
        let (allProceeds, legacyOverflow) =
            proceeds.addingReportingOverflow(settlement.carriedMarketProceeds ?? 0)
        guard !legacyOverflow else { return false }
        property.proceeds = allProceeds
        settlement.carriedMarketProceeds = nil
        settlement.marketProceedsHouseID = nil
        let priorFood = property.goods.first(where: { $0.product == .food })?.quantity ?? 0
        guard var propertyFood = (property.foodInventory ?? .distributed(priorFood))
                .reconciled(to: priorFood) else { return false }
        if !reservationAtHome, offer.resource == .food, offer.remaining > 0 {
            guard let reservedFood = offer.foodInventory?.reconciled(to: offer.remaining),
                  propertyFood.add(reservedFood) else { return false }
        }
        if carrier.carriedResource == .food {
            guard let carriedFood = carriedFoodInventory(for: i),
                  propertyFood.add(carriedFood) else { return false }
        }
        func retain(_ product: World.SoldProduct, _ amount: Int) -> Bool {
            guard amount >= 0 else { return false }
            guard amount > 0 else { return true }
            if let index = property.goods.firstIndex(where: { $0.product == product }) {
                let (quantity, overflow) = property.goods[index].quantity.addingReportingOverflow(amount)
                guard !overflow else { return false }
                property.goods[index].quantity = quantity
            } else {
                property.goods.append(.init(product: product, quantity: amount))
            }
            return true
        }
        if !reservationAtHome, offer.remaining > 0 {
            guard let product = product(of: offer), retain(product, offer.remaining) else { return false }
        }
        if let kind = carrier.carriedResource {
            let product: World.SoldProduct
            switch kind {
            case .food: product = .food
            case .wood: product = .wood
            case .iron: product = .iron
            case .stone: product = .stone
            case .luxury: return false
            }
            guard retain(product, carrier.carriedAmount) else { return false }
        }
        guard retain(.wood, carrier.carriedUpgradeWood ?? 0),
              retain(.iron, carrier.carriedUpgradeIron ?? 0),
              retain(.stone, carrier.carriedCraftStone ?? 0),
              retain(.bricks, carrier.carriedBricks) else { return false }
        for tool in carrier.carriedTools { guard retain(.init(tool), 1) else { return false } }
        for item in carrier.carriedFarmItems ?? [] { guard retain(.init(item), 1) else { return false } }
        for item in carrier.carriedProducts ?? [] { guard retain(item.product, item.quantity) else { return false } }
        property.goods.sort { $0.product.rawValue < $1.product.rawValue }
        guard propertyFood.total == (property.goods.first(where: { $0.product == .food })?.quantity ?? 0) else {
            return false
        }
        property.foodInventory = propertyFood
        world.people[i].residentFarmSettlement = settlement
        world.people[i].carriedMarketProperty =
            property.proceeds == 0 && property.goods.isEmpty ? nil : property
        world.people[i].carriedResource = nil
        world.people[i].carriedAmount = 0
        world.people[i].carriedFoodInventory = nil
        world.people[i].carriedTools = []
        world.people[i].carriedBricks = 0
        world.people[i].carriedUpgradeWood = nil
        world.people[i].carriedUpgradeIron = nil
        world.people[i].carriedCraftStone = nil
        world.people[i].carriedFarmItems = nil
        world.people[i].carriedProducts = nil
        world.people[i].workedToday = false
        world.people[i].visitorReturningHome = nil
        world.people[i].divineSleeping = nil
        world.people[i].position = person.position ?? world.houses[h].position
        world.people[i].journey?.purpose = .workplace
        // A neutral unfinished gathering job allows the existing planners to
        // redirect a workplace journey, including an in-progress edge.
        world.people[i].job = World.Job(kind: .wood, buildingID: nil, skill: 0)
        refreshMarketStalls(asOf: asOf)
        return true
    }

    // Called after death, before removing the person or their household.
    func settleMarketReservationOnDeath(for personID: ID) {
        guard world.failure == nil, var days = world.marketDays else { return }
        for d in days.indices {
            var changed = false
            for o in days[d].offers.indices where days[d].offers[o].sellerID == personID {
                if world.workStateDay == world.day,
                   world.people.contains(where: {
                       $0.id == personID && $0.workedToday && $0.job?.kind == .market &&
                           $0.job?.buildingID == days[d].buildingID
                   }),
                   let building = world.buildings.firstIndex(where: { $0.id == days[d].buildingID }) {
                    world.buildings[building].marketWorkedDay = world.day
                }
                if days[d].offers[o].remaining > 0 || days[d].offers[o].proceeds > 0 || days[d].offers[o].stall != nil {
                    changed = settleMarketOffer(&days[d].offers[o]) || changed
                }
            }
            if changed, let market = world.buildings.first(where: { $0.id == days[d].buildingID }) {
                recalculateMarketClosing(&days[d], market: market)
            }
        }
        world.marketDays = days
        refreshMarketStalls()
    }

    func beginFoodErrand(_ i: Int) {
        selectMarketDay(for: i)
        guard let day = world.marketDay, let market = world.buildings.first(where: { $0.id == day.buildingID }),
              let h = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }),
              world.people[i].kind == .adult, !world.people[i].shoppedToday, world.people[i].job?.kind != .market,
              world.houses[h].budget >= Balance.basicMarketPrice,
              let outward = route(world.houses[h].position, market.position),
              let back = route(market.position, world.houses[h].position),
              world.minute + Int(ceil(outward.minutes)) <= day.closeMinute - Balance.queenShoppingBeforeClose,
              world.minute + Int(ceil(outward.minutes + back.minutes)) <= Balance.dinnerMinute else { return }
        let need = world.people.filter { !$0.isDead && $0.homeID == world.houses[h].id }.reduce(0) {
            $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay)
        }
        let wantsTool = householdToolDemand(for: world.people[i]).map { tool in
            day.offers.contains { $0.tool == tool && $0.houseID != world.houses[h].id && $0.remaining > 0 && $0.price <= world.houses[h].budget }
        } ?? false
        let house = world.houses[h]
        let shortfall = upgradeShortfall(house)
        let wantsMaterials = day.offers.contains { offer in
            guard offer.houseID != house.id, offer.remaining > 0, offer.price <= house.budget else { return false }
            switch offer.resource {
            case .wood: return (shortfall?.wood ?? 0) > 0
            case .iron: return (shortfall?.iron ?? 0) > 0
            case .stone: return craftStoneShortfall(house) > 0
            case .luxury: return offer.tool == nil && offer.farmItem == nil && offer.product == nil && (shortfall?.bricks ?? 0) > 0
            default: return false
            }
        }
        guard house.food < need * Balance.marketFoodReserveDays || wantsTool || wantsMaterials else { return }
        world.people[i].position = world.houses[h].position
        if world.people[i].job == nil {
            var errand = World.Job(kind: .errand, buildingID: nil, skill: 0)
            errand.finished = true
            world.people[i].job = errand
        }
        world.people[i].shoppedToday = true
        send(i, to: market.position, purpose: .shopping)
    }

    func buyFood(_ i: Int, returnHome: Bool = true, marketTime: Double? = nil) {
        selectMarketDay(for: i)
        guard var day = world.marketDay, let market = world.buildings.first(where: { $0.id == day.buildingID }),
              let h = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }) else { return }
        let previousSales = day.offers.map(\.sold)
        let need = world.people.filter { !$0.isDead && $0.homeID == world.houses[h].id }.reduce(0) {
            $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay)
        }
        // D-354: the seller spends their sale proceeds before household funds.
        let ownOffer = day.offers.firstIndex { $0.sellerID == world.people[i].id }
        func availableMoney() -> Int { world.houses[h].budget + (ownOffer.map { day.offers[$0].proceeds } ?? 0) }
        func charge(_ price: Int) {
            var left = price
            if let ownOffer {
                let fromProceeds = min(left, day.offers[ownOffer].proceeds)
                day.offers[ownOffer].proceeds -= fromProceeds
                left -= fromProceeds
            }
            world.houses[h].budget -= left
        }
        func incomingHouseholdFood() -> Int {
            world.people.filter { !$0.isDead && $0.homeID == world.houses[h].id }.reduce(0) {
                $0 + ($1.residentFarmSettlement?.carriedFood ?? 0) +
                    ($1.carriedResource == .food ? $1.carriedAmount : 0)
            }
        }
        func departIfSoldOut(_ index: Int) {
            guard day.offers[index].remaining == 0 else { return }
            world.marketDay = day
            departSoldOutSellers(asOf: marketTime)
            if let updated = world.marketDay { day = updated }
        }
        // TODO(design): choose wood, iron, bricks, then stone among materials.
        func buyBuildingMaterials(reserve: Int = 0) {
            for resource in [ResourceKind.wood, .iron, .luxury, .stone] {
                while let shortfall = upgradeShortfall(world.houses[h]) {
                    let missing = resource == .wood ? shortfall.wood : (resource == .iron ? shortfall.iron : (resource == .stone ? craftStoneShortfall(world.houses[h]) : shortfall.bricks))
                    guard missing > 0 else { break }
                    let available = day.offers.indices.filter { index in
                        let offer = day.offers[index]
                        return offer.resource == resource && (resource != .luxury || (offer.tool == nil && offer.farmItem == nil && offer.product == nil)) &&
                            offer.houseID != world.houses[h].id && offer.remaining > 0 && offer.price <= max(0, availableMoney() - reserve) && sellerPresent(offer, market: market)
                    }
                    guard let price = available.map({ day.offers[$0].price }).min() else { break }
                    let ties = available.filter { day.offers[$0].price == price }
                    let weights = ties.map { index in Balance.marketPriceScale + skill(world.people.first { $0.id == day.offers[index].sellerID }!, .trading) }
                    var roll = Int.random(in: 0..<weights.reduce(0, +), using: &world.rng)
                    var selected = ties[0]
                    for (index, weight) in zip(ties, weights) {
                        if roll < weight { selected = index; break }; roll -= weight
                    }
                    charge(price)
                    day.offers[selected].remaining -= 1
                    day.offers[selected].sold += 1
                    day.offers[selected].proceeds += price
                    recordSellerEarnings(sellerID: day.offers[selected].sellerID, amount: price)
                    switch resource {
                    case .wood: world.people[i].carriedUpgradeWood = (world.people[i].carriedUpgradeWood ?? 0) + 1
                    case .iron: world.people[i].carriedUpgradeIron = (world.people[i].carriedUpgradeIron ?? 0) + 1
                    case .stone: world.people[i].carriedCraftStone = (world.people[i].carriedCraftStone ?? 0) + 1
                    default: world.people[i].carriedBricks += 1
                    }
                    departIfSoldOut(selected)
                }
            }
        }
        // D-422: gradually release the one-day food-money reserve. At zero
        // retain the original food-first ordering; maximum risk reserves zero.
        // D-427 Q20: the food-money reserve scales linearly with risk.
        // TODO(design): price used for the food-money reserve.
        let fraction = min(1, max(0, housingPriority(for: world.houses[h])))
        let housingFirst = fraction > 0 && householdWantsUpgrade(world.houses[h])
        if housingFirst {
            let missingFood = max(0, need - world.houses[h].food - incomingHouseholdFood())
            let foodPrice = day.offers.filter { $0.resource == .food && $0.houseID != world.houses[h].id && $0.remaining > 0 && sellerPresent($0, market: market) }.map(\.price).min() ?? world.lastFoodPrice ?? Balance.basicMarketPrice
            let reserve = Int(ceil(Double(missingFood * foodPrice) * (1 - fraction)))
            buyBuildingMaterials(reserve: reserve)
        }
        while world.houses[h].food + incomingHouseholdFood() < need * Balance.marketFoodReserveDays {
            let available = day.offers.indices.filter {
                let offer = day.offers[$0]
                return offer.houseID != world.houses[h].id && offer.resource == .food &&
                    offer.remaining > 0 && offer.price > 0 &&
                    (offer.foodInventory?.amounts.contains {
                        $0.quantity >= $0.kind.pointsPerItem &&
                            $0.kind.pointsPerItem <= availableMoney() / offer.price
                    } ?? false) && sellerPresent(offer, market: market)
            }
            guard let price = available.map({ day.offers[$0].price }).min() else { break }
            let tied = available.filter { day.offers[$0].price == price }
            // D-362: weight = 100 + trading level, in integer hundredths.
            let weights = tied.map { index in Balance.marketPriceScale + skill(world.people.first { $0.id == day.offers[index].sellerID }!, .trading) }
            var roll = Int.random(in: 0..<weights.reduce(0, +), using: &world.rng)
            var selected = tied[0]
            for (index, weight) in zip(tied, weights) {
                if roll < weight { selected = index; break }; roll -= weight
            }
            var selectedOffer = day.offers[selected]
            guard var stock = selectedOffer.foodInventory else {
                world.simulationError = "Cannot read household market food for resident \(world.people[i].id)."
                return
            }
            var foodRNG = world.foodCompositionRNG ?? SplitMix64(seed: world.seed ^ 0x464F_4F44_5459_5045)
            guard let purchasedFood = stock.takeRandomWholeItem(maximumPoints: availableMoney() / price, using: &foodRNG) else {
                world.simulationError = "Cannot settle household market food for resident \(world.people[i].id)."
                return
            }
            let points = purchasedFood.total
            let totalPrice = price * points
            guard !selectedOffer.sold.addingReportingOverflow(points).overflow,
                  !selectedOffer.proceeds.addingReportingOverflow(totalPrice).overflow,
                  addCarriedFood(purchasedFood, to: i) else {
                world.simulationError = "Cannot settle household market food for resident \(world.people[i].id)."
                return
            }
            selectedOffer.foodInventory = stock
            selectedOffer.foodKind = stock.amounts.count == 1 ? stock.amounts.first?.kind : nil
            world.foodCompositionRNG = foodRNG
            charge(totalPrice)
            day.offers[selected] = selectedOffer
            day.offers[selected].remaining -= points
            day.offers[selected].sold += points
            day.offers[selected].proceeds += totalPrice
            recordSellerEarnings(sellerID: day.offers[selected].sellerID, amount: totalPrice)
            departIfSoldOut(selected)
        }
        if let tool = householdToolDemand(for: world.people[i]),
           !world.people.contains(where: { !$0.isDead && $0.homeID == world.houses[h].id && $0.carriedTools.contains(tool) }) {
            let available = day.offers.indices.filter { day.offers[$0].tool == tool && day.offers[$0].houseID != world.houses[h].id && day.offers[$0].remaining > 0 && day.offers[$0].price <= availableMoney() && sellerPresent(day.offers[$0], market: market) }
            if let price = available.map({ day.offers[$0].price }).min() {
                let tied = available.filter { day.offers[$0].price == price }
                let weights = tied.map { index in Balance.marketPriceScale + skill(world.people.first { $0.id == day.offers[index].sellerID }!, .trading) }
                var roll = Int.random(in: 0..<weights.reduce(0, +), using: &world.rng)
                var offer = tied[0]
                for (index, weight) in zip(tied, weights) {
                    if roll < weight { offer = index; break }; roll -= weight
                }
                charge(price)
                day.offers[offer].remaining -= 1
                day.offers[offer].sold += 1
                day.offers[offer].proceeds += price
                recordSellerEarnings(sellerID: day.offers[offer].sellerID, amount: price)
                world.people[i].carriedTools.append(tool)
                departIfSoldOut(offer)
            }
        }
        if !housingFirst && world.houses[h].food + incomingHouseholdFood() >= need {
            // D-431: food comes before materials; keep the coins for the food
            // the household still lacks for its market reserve.
            let missingFood = max(0, need * Balance.marketFoodReserveDays - world.houses[h].food - incomingHouseholdFood())
            let foodPrice = day.offers.filter { $0.resource == .food && $0.houseID != world.houses[h].id && $0.remaining > 0 && sellerPresent($0, market: market) }.map(\.price).min() ?? world.lastFoodPrice ?? Balance.basicMarketPrice
            buyBuildingMaterials(reserve: missingFood * foodPrice)
        }
        for index in day.offers.indices where day.offers[index].sold > previousSales[index] {
            emitTrade(day.offers[index], quantity: day.offers[index].sold - previousSales[index], buyer: world.people[i], market: market)
        }
        world.marketDay = day
        departSoldOutSellers(asOf: marketTime)
        if returnHome { send(i, to: world.houses[h].position, purpose: .home) }
    }
}
