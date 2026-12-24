import Foundation

extension World {
    struct FarmFoodClaim: Codable, Sendable {
        var houseID: ID
        var inventory: FoodInventory
    }

    struct Building: Codable, Sendable {
        var id: ID
        var name: String
        var type: BuildingType
        var position: GridPoint
        var level = Balance.starterLevel
        var unusedDays = 0
        var consecutiveIdleDays: Int? = 0
        var consecutiveActiveDays: Int? = 0
        var craftSkillGains = 0
        var appearance: BuildingAppearance? = nil
        var farmType: FarmType? = nil
        var farmStock: Int? = nil
        var farmFoodInventory: FoodInventory? = nil
        var farmFoodClaims: [FarmFoodClaim]? = nil
        var farmWool: Int? = nil
        var farmWoolRemainder: Int? = nil
        var farmWorkedDay: Int? = nil
        var farmProductionDay: Int? = nil
        var farmProductionAmount: Int? = nil
        /// Actual seller work, independent of the worker's later job or death.
        var marketWorkedDay: Int? = nil
    }
}
