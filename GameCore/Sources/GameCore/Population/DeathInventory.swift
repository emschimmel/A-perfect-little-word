extension GameEngine {
    /// D-364: possessions in transit transfer to the carrier's household on death.
    @discardableResult
    func handleDeathInventory(_ i: Int) -> Bool {
        guard world.failure == nil else { return false }
        guard world.people.indices.contains(i) else {
            world.simulationError = "Cannot settle inventory for an unknown resident."
            return false
        }
        let staged = GameEngine(world: world)
        // Do not incorporate initializer migrations into this transaction.
        staged.world = world
        staged.handleDeathInventoryInPlace(i)
        guard staged.world.failure == nil else {
            world.simulationError = staged.world.failure
            return false
        }
        world = staged.world
        return true
    }

    private func handleDeathInventoryInPlace(_ i: Int) {
        if world.allMarketOffers.contains(where: { $0.sellerID == world.people[i].id }) {
            guard world.people[i].job?.kind == .market,
                  stageMarketWorkInterruption(residentID: world.people[i].id),
                  !world.allMarketOffers.contains(where: { $0.sellerID == world.people[i].id }) else {
                world.simulationError = "Cannot preserve deceased seller's market property."
                return
            }
        }
        if case .failure(let error) = recoverRestaurantFoodForCarrier(world.people[i].id) {
            world.simulationError = "Cannot recover restaurant food for deceased resident: \(error)."
            return
        }
        settleDivineCraftOnDeath(i)
        let person = world.people[i]
        let hasCarriedItems = person.carriedAmount > 0 || (person.carriedWool ?? 0) != 0 ||
            person.carriedFruit != nil ||
            (person.residentFarmSettlement?.carriedFood ?? 0) != 0 ||
            (person.residentFarmSettlement?.carriedMarketProceeds ?? 0) != 0 ||
            !(person.residentFarmSettlement?.carriedResources ?? []).isEmpty || !person.carriedTools.isEmpty ||
            person.carriedBricks > 0 || (person.carriedUpgradeWood ?? 0) > 0 ||
            (person.carriedUpgradeIron ?? 0) > 0 || (person.carriedCraftStone ?? 0) > 0 ||
            !(person.carriedFarmItems ?? []).isEmpty || !(person.carriedProducts ?? []).isEmpty ||
            !person.marketPropertyBundles.isEmpty ||
            !(person.carriedCraftOutputs ?? []).isEmpty ||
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
        guard deliverVisitorGifts(for: i, to: person.homeID) else {
            if world.failure == nil {
                world.simulationError = "Cannot deliver gifts for deceased resident \(person.id)."
            }
            return
        }
        deliverFarmSettlement(i, houseIndex: h)
        guard settleCarriedCraftOutputs(i, houseIndex: h) else {
            world.simulationError = "Cannot deliver interrupted craft output for deceased resident \(person.id)."
            return
        }
        guard deliverOrdinaryCarriedProperty(i, houseIndex: h) else {
            world.simulationError = "Cannot transfer carried goods for deceased resident \(person.id)."
            return
        }
        guard deliverCarriedMarketProperty(i, houseIndex: h) else {
            world.simulationError = "Cannot deliver carried market property for deceased resident \(person.id)."
            return
        }
    }
}
