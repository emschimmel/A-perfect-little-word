import Foundation

extension World {
    struct House: Codable, Sendable {
        var id: ID
        var name: String
        var position: GridPoint
        var food: Int
        var foodInventory: FoodInventory? = nil
        var budget: Int
        var housingTaxDebt: Int? = nil
        var level = Balance.starterLevel
        var wood = 0
        var iron = 0
        var stone = 0
        var goods = 0
        var identifiedGoods: [ProductSalesDay.Amount]? = nil
        var wool: Int? = nil
        var nails = 0
        var bricks = 0
        var farmItems: [FarmItem]? = nil
        var tools: [ToolKind] = []
        var vacantSince: Int? = nil
        var occupiedSince: Int? = nil
        var appearance: BuildingAppearance? = nil
        var riskLevel: Int? = nil // D-417; nil in older saves means zero.
        var dinner: HouseholdDinner? = nil // Missing in older saves: do not reconstruct.
        var immigrantLanguage: String? = nil
        var immigrationDay: Int? = nil
        // D-785: nil means no complete recorded day, not zero production.
        var foodProductionYesterday: Int? = nil
        var foodProductionToday: Int? = nil
        var foodProductionTrackingDay: Int? = nil
    }
}
