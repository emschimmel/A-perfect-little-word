extension World.SoldProduct {
    init(_ tool: World.ToolKind) {
        switch tool {
        case .shovel: self = .shovel
        case .pencil: self = .pencil
        case .pickaxe: self = .pickaxe
        case .gun: self = .gun
        }
    }

    init(_ item: World.FarmItem) {
        switch item {
        case .fence: self = .fence
        case .grindingStone: self = .grindingStone
        }
    }
}

extension GameEngine {
    func adjustProducts(_ amounts: inout [World.ProductSalesDay.Amount]?, product: World.SoldProduct,
                        amount: Int, subtype: CraftedProductSubtype? = nil) {
        var values = amounts ?? []
        let subtype = subtype ?? CraftedProductSubtype.defaultSubtype(for: product)
        if let index = values.firstIndex(where: { $0.product == product && $0.subtype == subtype }) {
            values[index].quantity += amount
            if values[index].quantity == 0 { values.remove(at: index) }
        } else if amount > 0 {
            values.append(.init(product: product, quantity: amount, subtype: subtype))
        }
        amounts = values
    }

    func addNamedProductToHouse(_ house: Int, product: World.SoldProduct, amount: Int,
                                subtype: CraftedProductSubtype? = nil) {
        if product == .nails { world.houses[house].nails += amount }
        else {
            world.houses[house].goods += amount
            adjustProducts(&world.houses[house].identifiedGoods, product: product, amount: amount, subtype: subtype)
        }
    }

    func productStocks() -> [World.ProductSalesDay.Amount] {
        var counts: [World.SoldProduct: Int] = [:]
        func add(_ product: World.SoldProduct, _ amount: Int) {
            counts[product, default: 0] += amount
        }
        func tools(_ items: [World.ToolKind]) {
            for item in items { add(.init(item), 1) }
        }
        func farmItems(_ items: [World.FarmItem]) {
            for item in items { add(.init(item), 1) }
        }
        func identified(_ items: [World.ProductSalesDay.Amount]?) {
            for item in items ?? [] { add(item.product, item.quantity) }
        }
        add(.food, world.queenFood); add(.wood, world.queenWood)
        add(.iron, world.queenIron); add(.stone, world.queenStone)
        add(.nails, world.queenNails); add(.bricks, world.queenBricks)
        add(.fence, world.queenFences); add(.grindingStone, world.queenGrindingStones)
        tools(world.queenTools)
        identified(world.queenIdentifiedGoods)
        for house in world.houses {
            add(.food, house.food); add(.wood, house.wood)
            add(.iron, house.iron); add(.stone, house.stone)
            add(.nails, house.nails); add(.bricks, house.bricks)
            tools(house.tools); farmItems(house.farmItems ?? [])
            identified(house.identifiedGoods)
        }
        for person in world.people {
            for property in person.marketPropertyBundles { identified(property.goods) }
            add(.food, person.residentFarmSettlement?.carriedFood ?? 0)
            for item in person.residentFarmSettlement?.carriedResources ?? [] {
                switch item.resource {
                case .wood: add(.wood, item.amount)
                case .iron: add(.iron, item.amount)
                case .stone: add(.stone, item.amount)
                case .food, .luxury: break
                }
            }
            tools(person.tools.map(\.kind)); tools(person.carriedTools)
            farmItems(person.carriedFarmItems ?? [])
            identified(person.carriedProducts)
            for output in person.carriedCraftOutputs ?? [] {
                switch output {
                case .goods:
                    break
                case .bricks(let amount):
                    add(.bricks, amount)
                case .farmItem(let item, let amount):
                    add(.init(item), amount)
                case .tool(let item, let amount):
                    add(.init(item), amount)
                case .product(let product, let amount):
                    add(product, amount)
                }
            }
            if !person.isDead, let job = person.job, !job.finished {
                switch job.kind {
                case .craftWood: add(.wood, job.reservedCraftInput ?? 0)
                case .craftIron: add(.iron, job.reservedCraftInput ?? 0)
                case .craftStone: add(.stone, job.reservedCraftInput ?? 0)
                default: break
                }
                add(.nails, job.reservedNails ?? 0)
            }
            add(.bricks, person.carriedBricks)
            add(.wood, person.carriedUpgradeWood ?? 0)
            add(.iron, person.carriedUpgradeIron ?? 0)
            add(.stone, person.carriedCraftStone ?? 0)
            switch person.carriedResource {
            case .food: add(.food, person.carriedAmount)
            case .wood: add(.wood, person.carriedAmount)
            case .iron: add(.iron, person.carriedAmount)
            case .stone: add(.stone, person.carriedAmount)
            case .luxury:
                if let item = person.job?.productFarmItem { add(.init(item), person.carriedAmount) }
                else if let tool = person.job?.productTool { add(.init(tool), person.carriedAmount) }
                else if let product = person.job?.product { add(product, person.carriedAmount) }
                else if person.job?.kind == .craftIron && (person.job?.skill ?? 0) >= Balance.nailsMinimumSkill {
                    add(.nails, person.carriedAmount)
                } else if person.job?.kind == .craftStone && (person.job?.skill ?? 0) >= Balance.brickCraftMinimumSkill {
                    add(.bricks, person.carriedAmount)
                }
            case nil: break
            }
        }
        for day in world.marketDays ?? [] {
            add(.food, day.queenFood); add(.wood, day.queenWood)
            add(.iron, day.queenIron); add(.stone, day.queenStone)
            add(.bricks, day.queenBricks)
            tools(day.queenTools); farmItems(day.queenFarmItems ?? [])
            identified(day.queenProducts)
            for offer in day.offers {
                if let product = product(of: offer) { add(product, offer.remaining) }
            }
        }
        // D-353: brooded eggs cannot be collected.
        add(.food, world.coops.reduce(0) { total, coop in
            total + coop.eggs.filter { $0.broodyHenID == nil }.count * Balance.eggFood
        })
        return World.SoldProduct.allCases.compactMap { product in
            guard let count = counts[product], count > 0 else { return nil }
            return .init(product: product, quantity: count)
        }
    }

    func product(of offer: World.MarketOffer) -> World.SoldProduct? {
        switch offer.resource {
        case .food: return .food
        case .wood: return .wood
        case .iron: return .iron
        case .stone: return .stone
        case .luxury:
            if let tool = offer.tool { return .init(tool) }
            if let item = offer.farmItem { return .init(item) }
            return offer.product ?? .bricks
        }
    }

    func productDeficit(_ product: World.SoldProduct) -> Int? {
        guard let sales = world.productSalesYesterday, sales.day == world.day - 1,
              let stock = world.productStockYesterday, stock.day == sales.day else { return nil }
        let sold = sales.amounts.first { $0.product == product }?.quantity ?? 0
        let available = stock.amounts.first { $0.product == product }?.quantity ?? 0
        return max(0, sold - available)
    }

    func scarceProduct(for kind: World.WorkKind, skill: Int) -> World.SoldProduct? {
        let products: [(World.SoldProduct, Int)]
        switch kind {
        case .wood: products = [(.wood, Balance.minimumWorkSkill)]
        case .iron: products = [(.iron, Balance.minimumWorkSkill)]
        case .stone: products = [(.stone, Balance.minimumWorkSkill)]
        case .hunting, .plant, .farm: products = [(.food, Balance.minimumWorkSkill)]
        case .craftWood:
            products = [(.woodDecoration, Balance.minimumWorkSkill), (.furniture, Balance.furnitureMinimumSkill), (.fence, Balance.fenceCraftMinimumSkill)]
        case .craftIron:
            products = [(.ironDecoration, Balance.minimumWorkSkill), (.nails, Balance.nailsMinimumSkill),
                        (.shovel, World.ToolKind.shovel.minimumSkill), (.pencil, World.ToolKind.pencil.minimumSkill),
                        (.pickaxe, World.ToolKind.pickaxe.minimumSkill), (.gun, World.ToolKind.gun.minimumSkill)]
        case .craftStone:
            products = [(.stoneDecoration, Balance.minimumWorkSkill), (.bricks, Balance.brickCraftMinimumSkill),
                        (.grindingStone, Balance.grindingStoneCraftMinimumSkill)]
        default: return nil
        }
        var best: World.SoldProduct?
        var deficit = 0
        for (product, minimum) in products where skill >= minimum {
            if let value = productDeficit(product), value > deficit { best = product; deficit = value }
        }
        return best
    }
}
