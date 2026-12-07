extension World {
    enum FarmItem: String, Codable, Sendable, CaseIterable {
        case fence, grindingStone
        var price: Int {
            switch self {
            case .fence: return Balance.fenceBasePrice
            case .grindingStone: return Balance.grindingStoneBasePrice
            }
        }
        var minimumSkill: Int {
            switch self {
            case .fence: return Balance.fenceCraftMinimumSkill
            case .grindingStone: return Balance.grindingStoneCraftMinimumSkill
            }
        }
    }
}

extension GameEngine {
    // TODO(design): anticipate the next level of any existing farm; produce
    // the first item still missing from queen, household and in-flight stocks.
    func farmItemDemand(_ item: World.FarmItem) -> Bool {
        let threshold = item == .fence ? Balance.farmFenceUpgradeLevel : Balance.farmGrindingStoneUpgradeLevel
        guard world.buildings.contains(where: { [.farmPlants, .farmAnimals].contains($0.type) && $0.level + 1 >= threshold && $0.level < Balance.maximumProductionBuildingLevel }) else { return false }
        let queen = item == .fence ? world.queenFences : world.queenGrindingStones
        let homes = world.houses.reduce(0) { $0 + ($1.farmItems ?? []).filter { $0 == item }.count }
        let offers = world.marketDay?.offers.filter { $0.farmItem == item }.reduce(0) { $0 + $1.remaining } ?? 0
        let planned = world.people.filter { !$0.isDead && $0.job?.productFarmItem == item && $0.job?.finished == false }.count
        return queen + homes + offers + planned == 0
    }
}
