extension GameEngine {
    /// Deliver outputs from interrupted divine crafts by their saved product
    /// identity, never by the resident's possibly replaced current job.
    func settleCarriedCraftOutputs(_ personIndex: Int, houseIndex: Int) -> Bool {
        guard world.people.indices.contains(personIndex),
              world.houses.indices.contains(houseIndex) else { return false }
        let outputs = world.people[personIndex].carriedCraftOutputs ?? []
        guard outputs.allSatisfy({
            switch $0 {
            case .goods(let amount), .bricks(let amount): amount > 0
            case .farmItem(_, let amount), .tool(_, let amount), .product(_, let amount): amount > 0
            }
        }) else { return false }

        var house = world.houses[houseIndex]
        for output in outputs {
            switch output {
            case .goods(let amount):
                let (value, overflow) = house.goods.addingReportingOverflow(amount)
                guard !overflow else { return false }
                house.goods = value
            case .bricks(let amount):
                let (value, overflow) = house.bricks.addingReportingOverflow(amount)
                guard !overflow else { return false }
                house.bricks = value
            case .farmItem(let item, let amount):
                guard !(house.farmItems ?? []).count.addingReportingOverflow(amount).overflow else { return false }
                house.farmItems = (house.farmItems ?? []) + Array(repeating: item, count: amount)
            case .tool(let item, let amount):
                guard !house.tools.count.addingReportingOverflow(amount).overflow else { return false }
                house.tools.append(contentsOf: repeatElement(item, count: amount))
            case .product(let product, let amount):
                if product == .nails {
                    let (value, overflow) = house.nails.addingReportingOverflow(amount)
                    guard !overflow else { return false }
                    house.nails = value
                } else if product == .bricks {
                    let (value, overflow) = house.bricks.addingReportingOverflow(amount)
                    guard !overflow else { return false }
                    house.bricks = value
                } else {
                    let (goods, goodsOverflow) = house.goods.addingReportingOverflow(amount)
                    guard !goodsOverflow else { return false }
                    var identified = house.identifiedGoods ?? []
                    let subtype = CraftedProductSubtype.defaultSubtype(for: product)
                    if let index = identified.firstIndex(where: { $0.product == product && $0.subtype == subtype }) {
                        let (quantity, quantityOverflow) =
                            identified[index].quantity.addingReportingOverflow(amount)
                        guard !quantityOverflow else { return false }
                        identified[index].quantity = quantity
                    } else {
                        identified.append(.init(product: product, quantity: amount, subtype: subtype))
                    }
                    house.goods = goods
                    house.identifiedGoods = identified
                }
            }
        }
        world.houses[houseIndex] = house
        world.people[personIndex].carriedCraftOutputs = []
        return true
    }
}
