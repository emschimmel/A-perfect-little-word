extension GameEngine {
    /// D-364: possessions in transit transfer to the carrier's household on death.
    func handleDeathInventory(_ i: Int) {
        settleDivineCraftOnDeath(i)
        let person = world.people[i]
        let hasCarriedItems = person.carriedAmount > 0 || (person.residentFarmSettlement?.carriedFood ?? 0) != 0 || !person.carriedTools.isEmpty ||
            person.carriedBricks > 0 || (person.carriedUpgradeWood ?? 0) > 0 ||
            (person.carriedUpgradeIron ?? 0) > 0 || (person.carriedCraftStone ?? 0) > 0 ||
            !(person.carriedFarmItems ?? []).isEmpty || !(person.carriedProducts ?? []).isEmpty ||
            !(person.carriedVisitorGifts ?? []).isEmpty
        guard hasCarriedItems else { return }
        guard let h = world.houses.firstIndex(where: { $0.id == person.homeID }) else {
            world.simulationError = "Cannot transfer carried goods for deceased resident \(person.id): household not found"
            return
        }
        if person.carriedResource == nil && person.carriedAmount > 0 {
            world.simulationError = "Cannot transfer unidentified carried goods for deceased resident \(person.id)"
            return
        }
        guard canDeliverFarmSettlement(i, houseIndex: h) else {
            world.simulationError = "Cannot deliver interrupted farm food for deceased resident \(person.id)."
            return
        }
        guard deliverVisitorGifts(for: i, to: person.homeID) else { return }
        deliverFarmSettlement(i, houseIndex: h)
        let amount = person.carriedAmount
        switch person.carriedResource {
        case .food: world.houses[h].food += amount
        case .wood: world.houses[h].wood += amount
        case .iron: world.houses[h].iron += amount
        case .stone: world.houses[h].stone += amount
        case .luxury:
            if let item = person.job?.productFarmItem {
                world.houses[h].farmItems = (world.houses[h].farmItems ?? []) + Array(repeating: item, count: amount)
            } else if let tool = person.job?.productTool {
                world.houses[h].tools.append(contentsOf: repeatElement(tool, count: amount))
            } else if let product = person.job?.product {
                if product == .bricks { world.houses[h].bricks += amount }
                else { addNamedProductToHouse(h, product: product, amount: amount) }
            } else if person.job?.kind == .craftIron && (person.job?.skill ?? 0) >= Balance.nailsMinimumSkill {
                world.houses[h].nails += amount
            } else if person.job?.kind == .craftStone && (person.job?.skill ?? 0) >= Balance.brickCraftMinimumSkill {
                world.houses[h].bricks += amount
            } else {
                world.houses[h].goods += amount
            }
        case nil:
            if amount > 0 {
                world.simulationError = "Cannot transfer unidentified carried goods for deceased resident \(person.id)"
                return
            }
        }
        world.houses[h].tools.append(contentsOf: person.carriedTools)
        world.houses[h].bricks += person.carriedBricks
        world.houses[h].wood += person.carriedUpgradeWood ?? 0
        world.houses[h].iron += person.carriedUpgradeIron ?? 0
        world.houses[h].stone += person.carriedCraftStone ?? 0
        world.houses[h].farmItems = (world.houses[h].farmItems ?? []) + (person.carriedFarmItems ?? [])
        for item in person.carriedProducts ?? [] { addNamedProductToHouse(h, product: item.product, amount: item.quantity) }
        world.people[i].carriedResource = nil
        world.people[i].carriedAmount = 0
        world.people[i].carriedTools = []
        world.people[i].carriedBricks = 0
        world.people[i].carriedUpgradeWood = nil
        world.people[i].carriedUpgradeIron = nil
        world.people[i].carriedCraftStone = nil
        world.people[i].carriedFarmItems = nil
        world.people[i].carriedProducts = nil
    }
}
