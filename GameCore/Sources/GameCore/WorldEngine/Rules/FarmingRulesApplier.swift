import Shared

enum FarmingRulesApplier {
    static func apply(_ config: FarmingConfig) {
        Balance.farmProductionBase = config.farmProductionBase
        Balance.farmProductionMultiplier = config.farmProductionMultiplier
        Balance.farmFenceUpgradeLevel = config.farmFenceUpgradeLevel
        Balance.farmGrindingStoneUpgradeLevel = config.farmGrindingStoneUpgradeLevel
        Balance.farmSpecialItemsPerUpgrade = config.farmSpecialItemsPerUpgrade
    }
}
