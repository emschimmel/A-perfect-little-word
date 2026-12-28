import Foundation

public struct ProductionAndCraftingConfig: Codable, Sendable, Equatable {
    public var productionFactors: Double
    public var craftingProductionBase: Double
    public var craftingProductionMultiplier: Double
    public var craftingInputPerWorker: Int
    public var residentCraftTaskMinutes: Int
    public var visitorCraftingBatchMinutes: Int

    public init(productionFactors: Double = 2.0, craftingProductionBase: Double = 10.0, craftingProductionMultiplier: Double = 5.0, craftingInputPerWorker: Int = 10, residentCraftTaskMinutes: Int = 60, visitorCraftingBatchMinutes: Int = 660) {
        self.productionFactors = productionFactors
        self.craftingProductionBase = craftingProductionBase
        self.craftingProductionMultiplier = craftingProductionMultiplier
        self.craftingInputPerWorker = craftingInputPerWorker
        self.residentCraftTaskMinutes = residentCraftTaskMinutes
        self.visitorCraftingBatchMinutes = visitorCraftingBatchMinutes
    }
    public static let defaults = ProductionAndCraftingConfig()
}
