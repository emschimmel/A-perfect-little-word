import Foundation

extension GameEngine {
    func marketWasWorkedToday(_ buildingID: ID) -> Bool {
        guard let building = world.buildings.first(where: { $0.id == buildingID && $0.type == .market }) else {
            return false
        }
        return building.marketWorkedDay == world.day
    }

    /// D-364/D-724: settle each household's carried property on arrival or death.
    func deliverCarriedMarketProperty(_ i: Int, houseIndex h: Int) -> Bool {
        for property in world.people[i].marketPropertyBundles {
            if let owner = property.houseID,
               !world.houses.contains(where: { $0.id == owner }) {
                guard deliverMarketPropertyToQueen(property) else { return false }
                continue
            }
            let destination = property.houseID.flatMap { owner in
                world.houses.firstIndex { $0.id == owner }
            } ?? h
            guard deliverMarketProperty(property, toHouse: destination) else { return false }
        }
        world.people[i].marketPropertyBundles = []
        return true
    }

    private func deliverMarketProperty(_ property: World.MarketProperty, toHouse h: Int) -> Bool {
        guard property.proceeds >= 0,
              property.goods.allSatisfy({ $0.quantity > 0 }),
              Set(property.goods.map(\.key)).count == property.goods.count else { return false }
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
                if let index = identified.firstIndex(where: { $0.product == item.product && $0.subtype == item.subtype }) {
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
        return true
    }

    func deliverMarketPropertyToQueen(_ property: World.MarketProperty) -> Bool {
        guard property.proceeds >= 0, property.goods.allSatisfy({ $0.quantity > 0 }),
              Set(property.goods.map(\.key)).count == property.goods.count else { return false }
        func add(_ value: inout Int, _ amount: Int) -> Bool {
            let (result, overflow) = value.addingReportingOverflow(amount)
            guard value >= 0, !overflow else { return false }
            value = result
            return true
        }

        guard add(&world.queenEarned, property.proceeds) else { return false }
        for item in property.goods {
            let n = item.quantity
            switch item.product {
            case .food:
                guard let food = (property.foodInventory ?? .distributed(n)).reconciled(to: n),
                      addFood(food) else { return false }
            case .wood: guard add(&world.queenWood, n) else { return false }
            case .iron: guard add(&world.queenIron, n) else { return false }
            case .stone: guard add(&world.queenStone, n) else { return false }
            case .bricks: guard add(&world.queenBricks, n) else { return false }
            case .nails: guard add(&world.queenNails, n) else { return false }
            case .fence: guard add(&world.queenFences, n) else { return false }
            case .grindingStone: guard add(&world.queenGrindingStones, n) else { return false }
            case .shovel, .pencil, .pickaxe, .gun:
                let tool: World.ToolKind
                switch item.product {
                case .shovel: tool = .shovel
                case .pencil: tool = .pencil
                case .pickaxe: tool = .pickaxe
                default: tool = .gun
                }
                guard !world.queenTools.count.addingReportingOverflow(n).overflow else { return false }
                world.queenTools.append(contentsOf: repeatElement(tool, count: n))
            case .furniture, .woodDecoration, .ironDecoration, .stoneDecoration:
                guard add(&world.queenGoods, n) else { return false }
                var goods = world.queenIdentifiedGoods ?? []
                if let index = goods.firstIndex(where: { $0.key == item.key }) {
                    guard add(&goods[index].quantity, n) else { return false }
                } else {
                    goods.append(item)
                }
                world.queenIdentifiedGoods = goods
            }
        }
        return true
    }

    func transferCollapsingHouseMarketProperty(_ houseID: ID) -> Bool {
        let sellerIDs = Set(world.allMarketOffers.filter { $0.houseID == houseID }.map(\.sellerID))
        var arrivals: [ID] = []
        for id in sellerIDs.sorted() {
            guard let i = world.people.firstIndex(where: { $0.id == id }),
                  let job = world.people[i].job, job.kind == .market else { return false }
            let journey = world.people[i].journey
            let position = world.people[i].position
            let returning = world.people[i].visitorReturningHome
            guard stageMarketWorkInterruption(residentID: id) else { return false }
            world.people[i].job = job
            world.people[i].journey = journey
            world.people[i].position = position
            world.people[i].visitorReturningHome = returning
            guard !job.finished else { continue }
            guard let home = world.houses.first(where: { $0.id == world.people[i].homeID }) else { return false }
            let start = position ?? home.position
            guard let path = route(start, home.position) else { return false }
            var homeJourney: World.Journey?
            if let journey, journey.purpose == .workplace, journey.remainingOnEdge > 0,
               journey.next >= 1, journey.next < journey.points.count,
               world.routeTimes(journey).progress > 0 {
                guard let duration = world.routeTimes(journey).steps.first,
                      let back = world.currentPaceEdgeMinutes(max(0, duration - journey.remainingOnEdge),
                                                              onCurrentEdgeOf: journey) else { return false }
                if back > 0 {
                    var reverse = World.Journey(purpose: .home, points: [journey.points[journey.next]] + path.points)
                    reverse.remainingOnEdge = back
                    homeJourney = reverse
                }
            }
            if homeJourney == nil, path.points.count > 1 {
                homeJourney = World.Journey(purpose: .home, points: path.points)
            }
            world.people[i].job?.finished = true
            world.people[i].job?.divineMarket = nil
            world.people[i].visitorReturningHome = true
            world.people[i].position = start
            world.people[i].journey = homeJourney
            if homeJourney == nil { arrivals.append(id) }
        }
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            let properties = world.people[i].marketPropertyBundles
            for property in properties where property.houseID == houseID {
                guard deliverMarketPropertyToQueen(property) else { return false }
            }
            world.people[i].marketPropertyBundles = properties.filter { $0.houseID != houseID }
        }
        for id in arrivals {
            guard let i = world.people.firstIndex(where: { $0.id == id }) else { return false }
            arriveHome(i, allowErrand: false)
            guard world.failure == nil else { return false }
        }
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

    func housingExchangeNeeds(_ sellerIndex: Int) -> [ResourceKind: Int] {
        let seller = world.houses[sellerIndex]
        guard let sellerNeed = upgradeShortfall(seller) else { return [:] }
        let sellerNeeds: [ResourceKind: Int] = [
            .wood: sellerNeed.wood, .iron: sellerNeed.iron,
            .stone: craftStoneShortfall(seller), .luxury: sellerNeed.bricks
        ]
        let resources: [ResourceKind] = [.wood, .iron, .stone, .luxury]
        guard resources.contains(where: { (sellerNeeds[$0] ?? 0) > 0 }),
              !world.houses.contains(where: { $0.food < householdDailyFoodNeed($0) }),
              let market = closestMarket(to: seller.position) else { return [:] }

        func needs(_ house: World.House) -> [ResourceKind: Int] {
            guard let missing = upgradeShortfall(house) else { return [:] }
            return [.wood: missing.wood, .iron: missing.iron,
                    .stone: craftStoneShortfall(house), .luxury: missing.bricks]
        }
        func surplus(_ house: World.House, _ resource: ResourceKind) -> Int {
            let reserve = upgradeRequirements(house)
            let stock: Int
            switch resource {
            case .wood: stock = max(0, house.wood - (reserve?.wood ?? 0))
            case .iron: stock = max(0, house.iron - (reserve?.iron ?? 0))
            case .stone: stock = max(0, house.stone - craftStoneReserve(house))
            case .luxury: stock = max(0, house.bricks - (reserve?.bricks ?? 0))
            default: return 0
            }
            var available = stock
            for offer in world.allMarketOffers where offer.houseID == house.id && offer.resource == resource {
                if resource == .luxury && (offer.tool != nil || offer.farmItem != nil || offer.product != nil) {
                    continue
                }
                let (total, overflow) = available.addingReportingOverflow(offer.remaining)
                guard offer.remaining >= 0, !overflow else {
                    world.simulationError = "Invalid market stock when planning a housing exchange."
                    return 0
                }
                available = total
            }
            return available
        }
        var demand: [ResourceKind: Int] = [:]
        for buyer in world.houses.sorted(by: { $0.id < $1.id }) where buyer.id != seller.id {
            guard world.people.contains(where: {
                !$0.isDead && $0.kind == .adult && $0.homeID == buyer.id &&
                    $0.pregnancyDueDay == nil && $0.divineSleeping != true
            }), route(buyer.position, market.position) != nil,
               route(market.position, buyer.position) != nil,
               resources.contains(where: { (sellerNeeds[$0] ?? 0) > 0 && surplus(buyer, $0) > 0 })
            else { continue }
            let buyerNeeds = needs(buyer)
            for resource in resources {
                let price = resource == .luxury ? Balance.brickBasePrice : Balance.basicMarketPrice
                guard price > 0 else {
                    world.simulationError = "Invalid market price when planning a housing exchange."
                    return [:]
                }
                guard buyer.budget >= price else { continue }
                demand[resource] = max(demand[resource] ?? 0,
                                       min(buyerNeeds[resource] ?? 0, buyer.budget / price))
            }
        }
        return demand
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
        let target = h.food >= need ? upgradeRequirements(h) : nil
        let wood = max(0, h.wood - (target?.wood ?? 0))
        let iron = max(0, h.iron - (target?.iron ?? 0))
        let stone = max(0, h.stone - craftStoneReserve(h))
        let anotherHouseNeedsFood = world.houses.contains {
            $0.id != h.id && $0.food < householdDailyFoodNeed($0)
        }
        if h.food >= need, !(h.food > reserve && anotherHouseNeedsFood),
           let missing = firstFarmMaterialShortfall() {
            if missing.wood > 0, wood > 0 { return (.wood, wood) }
            if missing.iron > 0, iron > 0 { return (.iron, iron) }
            if missing.stone > 0, stone > 0 { return (.stone, stone) }
        }
        let exchange = housingExchangeNeeds(house)
        if (exchange[.wood] ?? 0) > 0, wood > 0 { return (.wood, wood) }
        if (exchange[.iron] ?? 0) > 0, iron > 0 { return (.iron, iron) }
        if (exchange[.stone] ?? 0) > 0, stone > 0 { return (.stone, stone) }
        let bricks = max(0, h.bricks - (target?.bricks ?? 0))
        if (exchange[.luxury] ?? 0) > 0, bricks > 0 { return (.luxury, bricks) }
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
        if bricks > 0 { return (.luxury, bricks) }
        if wood > 0 { return (.wood, wood) }
        if iron > 0 { return (.iron, iron) }
        if stone > 0 { return (.stone, stone) }
        if h.nails > 0 { return (.luxury, h.nails) }
        if let item = (h.identifiedGoods ?? []).first(where: { $0.quantity > 0 }) {
            var total = 0
            for entry in h.identifiedGoods ?? [] where entry.product == item.product {
                let (next, overflow) = total.addingReportingOverflow(entry.quantity)
                guard entry.quantity > 0, !overflow else {
                    world.simulationError = "Invalid crafted market stock for house \(h.id)."
                    return nil
                }
                total = next
            }
            return (.luxury, total)
        }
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
        if childWishNeedsUpgrade(house) { return true }
        if let plan = house.queenResidentPlan, plan.interest == .queen,
           let decision = plan.decision,
           [.medium, .moreStrict, .strict, .veryStrict, .extremelyStrict].contains(decision),
           let choice = plan.housingChoice, choice != .extend {
            return world.constructionProject(id: house.id).map {
                !$0.isNew && !$0.needsRestartPayment
            } ?? false
        }
        let earlySlots = Int(world.riskEffect(for: house) * Balance.riskUpgradeEarlySlotsPerLevel)
        return count + earlySlots >= Balance.houseCapacity(level: house.level)
    }

    // D-411: plan the next upgrade using the household's best available builder.
    func upgradeRequirements(_ house: World.House) -> (wood: Int, iron: Int, bricks: Int)? {
        let residents = world.people.filter { !$0.isDead && $0.homeID == house.id }
        guard householdWantsUpgrade(house), house.level < Balance.maximumHouseLevel,
              world.constructionProject(id: house.id)?.needsRestartPayment != false else { return nil }
        if let project = world.constructionProject(id: house.id), project.needsRestartPayment {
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
        // D-726 (seasonal feast): do not start a business project on a free day.
        guard !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day),
              !world.firstMarketBuilt, world.firstMarketProject == nil,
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
        guard !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) else { return }
        guard var project = world.firstMarketProject else { return }
        let workers = world.people.filter {
            !$0.isDead && $0.workedToday && $0.job?.kind == .builder &&
                $0.job?.divineConstruction == nil && $0.job?.buildingID == project.building.id
        }
        if workers.isEmpty && project.divineWorkedDay != world.day {
            project.idleDays += 1
            if project.idleDays >= Balance.constructionIdleDays && !project.needsRestartPayment {
                project.workUnits = 0
                project.workUnitRemainder = 0
                project.needsRestartPayment = true
                emit(.constructionAbandoned, severity: .normal, details: buildingFacts(project.building))
            }
        } else {
            project.idleDays = 0
            guard let credit = creditedBuilderWork(workers, remainder: project.workUnitRemainder) else {
                world.simulationError = "Invalid fractional first-market progress."
                return
            }
            project.workUnits += credit.units
            project.workUnitRemainder = credit.remainder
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
        if let best { return best.market }
        // D-434 retains walking-time precedence whenever any market can be
        // walked to. Only otherwise consider a physically feasible bus trip.
        let departure = max(world.minute, departureMinute)
        for market in world.buildings where market.type == .market {
            guard let minutes = residentTravelMinutes(from: position, to: market.position,
                                                       departingAt: departure) else { continue }
            if let current = best, (current.minutes, current.market.id) <= (minutes, market.id) { continue }
            best = (market, minutes)
        }
        return best?.market
    }

    /// Selects the market day a person trades in (their own offer, else the closest to home).
    @discardableResult
    func selectMarketDay(for i: Int, from position: GridPoint? = nil) -> Bool {
        guard let days = world.marketDays, !days.isEmpty else { return false }
        if let marketID = world.people[i].workErrandState?.marketID,
           let k = days.firstIndex(where: { $0.buildingID == marketID }) {
            world.activeMarketDay = k; return true
        }
        if let k = days.firstIndex(where: { $0.offers.contains { $0.sellerID == world.people[i].id } }) {
            world.activeMarketDay = k; return true
        }
        guard let home = world.houses.first(where: { $0.id == world.people[i].homeID }),
              let market = closestMarket(to: position ?? home.position),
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

    /// D-354: find a single whole-minute closing time at which every seller
    /// can still get home by dinner. Bus availability is not monotone: the
    /// minimum of independent latest departures need not work for everyone.
    func marketCommonReturnDeparture(from market: GridPoint, homes: [GridPoint],
                                     earliest: Int) -> Int? {
        guard !homes.isEmpty, earliest <= Balance.dinnerMinute else { return nil }
        var candidate = Balance.dinnerMinute
        while candidate >= earliest {
            let previous = candidate
            for home in homes {
                guard let departure = residentLatestDeparture(
                    from: market, to: home, earliest: earliest,
                    by: Balance.dinnerMinute, notAfter: candidate
                ) else { return nil }
                candidate = departure
            }
            if candidate == previous { return candidate }
        }
        return nil
    }

    func prepareMarketDay() {
        world.marketDays = nil
        world.activeMarketDay = nil
        // D-726 (seasonal feast): this prepares ordinary markets, not feast stalls.
        guard !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) else { return }
        for market in world.buildings.filter({ $0.type == .market }).sorted(by: { $0.id < $1.id }) {
            prepareMarketDay(at: market)
        }
    }

    /// Select only after carried-over divine offers have been merged, so
    /// every eligible market participates in the same seeded choice.
    func planQueenMarketDay() {
        guard !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) else {
            world.queenMarketTrip = .init(day: world.day, phase: .done, marketID: nil,
                                          position: world.main.position, usesCarriage: true)
            return
        }
        let choices = (world.marketDays ?? []).filter { $0.queenArrival != nil }
        let first = choices.count == 1 ? choices.first : choices.randomElement(using: &world.rng)
        world.queenMarketTrip = .init(day: world.day, phase: first == nil ? .done : .planned,
                                      marketID: first?.buildingID, position: world.main.position,
                                      usesCarriage: true)
    }

    /// Reserve an ordinary market offer from this seller's household.
    /// The caller decides when the seller is entitled to take household stock;
    /// this helper does not move goods to a resident who is away from home.
    func reserveMarketOffer(for i: Int, allowFeast: Bool = false) -> World.MarketOffer? {
        guard allowFeast || !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day),
              let h = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }),
              let (resource, amount) = marketOfferResource(h) else { return nil }
        let reservedBricks = world.houses[h].food >= world.people.filter { !$0.isDead && $0.homeID == world.houses[h].id }.reduce(0, { $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay) })
            ? (upgradeRequirements(world.houses[h])?.bricks ?? 0) : 0
        let exchangeBricks = resource == .luxury &&
            (housingExchangeNeeds(h)[.luxury] ?? 0) > 0 &&
            world.houses[h].bricks > reservedBricks
        let tool = resource == .luxury && !exchangeBricks ? World.ToolKind.allCases.first { tool in
            let count = world.houses[h].tools.filter { $0 == tool }.count
            let reserve = world.people.filter { !$0.isDead && $0.homeID == world.houses[h].id && needsTool(tool, person: $0) }.count
            return count > reserve
        } : nil
        let farmItem = resource == .luxury && tool == nil && !exchangeBricks ? world.houses[h].farmItems?.first : nil
        let selectedProduct = world.houses[h].identifiedGoods?.first(where: { $0.quantity > 0 })
        let named: World.SoldProduct? = resource == .luxury && tool == nil && farmItem == nil && world.houses[h].bricks <= reservedBricks
            ? (world.houses[h].nails > 0 ? .nails : world.houses[h].identifiedGoods?.first(where: { $0.quantity > 0 })?.product) : nil
        let subtype = named == selectedProduct?.product ? selectedProduct?.subtype : nil
        let craftedStock = named.flatMap { product -> [World.ProductSalesDay.Amount]? in
            guard CraftedProductSubtype.defaultSubtype(for: product) != nil else { return nil }
            return (world.houses[h].identifiedGoods ?? []).filter { $0.product == product }
        }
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
                    guard let craftedStock,
                          craftedStock.allSatisfy({ $0.quantity > 0 && $0.subtype?.category == named }),
                          craftedStock.reduce(0, { $0 + $1.quantity }) == amount,
                          Set(craftedStock.map(\.key)).count == craftedStock.count else {
                        world.simulationError = "Invalid crafted market reservation for house \(world.houses[h].id)."
                        return nil
                    }
                    world.houses[h].goods -= amount
                    for item in craftedStock {
                        adjustProducts(&world.houses[h].identifiedGoods, product: named,
                                       amount: -item.quantity, subtype: item.subtype)
                    }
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
        return .init(sellerID: world.people[i].id, houseID: world.houses[h].id, resource: resource, remaining: amount, price: price, tool: tool, farmItem: farmItem, product: named, productSubtype: subtype, craftedInventory: craftedStock, tradingXPCredited: false)
    }

    func prepareMarketDay(at market: World.Building) {
        guard !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) else { return }
        var sellers = world.people.indices.filter {
            !world.people[$0].isDead && world.people[$0].residentBusTrip == nil &&
                world.people[$0].newspaperFoodTrip == nil &&
                world.people[$0].job?.kind == .market &&
                world.people[$0].job?.finished == false &&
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
        let homes = offers.compactMap { offer in
            world.houses.first(where: { $0.id == offer.houseID })?.position
        }
        let close = homes.count == offers.count
            ? (marketCommonReturnDeparture(from: market.position, homes: homes,
                 earliest: Balance.workStartMinute) ?? world.minute)
            : world.minute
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

    func sellerPresent(_ offer: World.MarketOffer, market: World.Building) -> Bool {
        guard !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day),
              let seller = world.people.first(where: { $0.id == offer.sellerID }) else { return false }
        return seller.newspaperFoodTrip == nil &&
            (world.marketDay?.dynamicStalls != true || offer.stall != nil) &&
            !seller.isDead && seller.position == market.position && seller.journey == nil &&
            seller.residentBusTrip == nil && seller.job?.kind == .market &&
            seller.job?.buildingID == market.id && seller.job?.finished == false
    }

    func refreshMarketStalls(arrivals: [(ID, Double)] = [], asOf: Double? = nil, force: Bool = true) {
        guard !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day),
              var days = world.marketDays else { return }
        for d in days.indices where days[d].dynamicStalls == true {
            guard let market = world.buildings.first(where: { $0.id == days[d].buildingID }) else { continue }
            var changed = force || !arrivals.isEmpty ||
                ((asOf ?? Double(world.minute)) >= Double(Balance.workStartMinute) &&
                 days[d].offers.contains { $0.stall != nil && $0.tradingXPCredited == false })
            for o in days[d].offers.indices {
                let offer = days[d].offers[o]
                guard let seller = world.people.first(where: { $0.id == offer.sellerID }),
                      !seller.isDead, seller.job?.finished == false, seller.journey == nil,
                      seller.residentBusTrip == nil, seller.newspaperFoodTrip == nil,
                      seller.job?.kind == .market,
                      seller.job?.buildingID == market.id,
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
                        $0.job?.kind == .market && $0.job?.buildingID == market.id &&
                        $0.residentBusTrip == nil && $0.newspaperFoodTrip == nil &&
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
                            days[d].offers[index].tradingXPCredited = true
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
                  route(market.position, home.position) != nil ||
                    residentBusPlan(from: market.position, to: home.position) != nil else { continue }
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
            let homes = remaining.compactMap { offer in
                world.people.first(where: { $0.id == offer.sellerID }).flatMap { seller in
                    world.houses.first(where: { $0.id == seller.homeID })?.position
                }
            }
            // If a route disappears after admission, close now rather than
            // pretending a later common return remains possible.
            let close = homes.count == remaining.count
                ? (marketCommonReturnDeparture(from: market.position, homes: homes,
                     earliest: Balance.workStartMinute) ?? world.minute)
                : world.minute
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
        if WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) {
            world.marketDay = nil
            return
        }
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

}
