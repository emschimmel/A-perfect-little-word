import Foundation

public struct FarmingConfig: Codable, Sendable, Equatable {
    public var farmProductionBase: Double
    public var farmProductionMultiplier: Double
    public var farmFenceUpgradeLevel: Int
    public var farmGrindingStoneUpgradeLevel: Int
    public var farmSpecialItemsPerUpgrade: Int

    public init(farmProductionBase: Double = 70.0, farmProductionMultiplier: Double = 12.0, farmFenceUpgradeLevel: Int = 13, farmGrindingStoneUpgradeLevel: Int = 15, farmSpecialItemsPerUpgrade: Int = 1) {
        self.farmProductionBase = farmProductionBase
        self.farmProductionMultiplier = farmProductionMultiplier
        self.farmFenceUpgradeLevel = farmFenceUpgradeLevel
        self.farmGrindingStoneUpgradeLevel = farmGrindingStoneUpgradeLevel
        self.farmSpecialItemsPerUpgrade = farmSpecialItemsPerUpgrade
    }
    public static let defaults = FarmingConfig()
}
