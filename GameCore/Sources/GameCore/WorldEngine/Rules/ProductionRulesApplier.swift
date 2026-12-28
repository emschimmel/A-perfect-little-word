import Shared

enum ProductionRulesApplier {
    static func apply(_ config: ProductionAndCraftingConfig) {
        Balance.productionFactors = config.productionFactors
        Balance.craftingProductionBase = config.craftingProductionBase
        Balance.craftingProductionMultiplier = config.craftingProductionMultiplier
        Balance.craftingInputPerWorker = config.craftingInputPerWorker
        Balance.residentCraftTaskMinutes = config.residentCraftTaskMinutes
        Balance.visitorCraftingBatchMinutes = config.visitorCraftingBatchMinutes
    }
}
