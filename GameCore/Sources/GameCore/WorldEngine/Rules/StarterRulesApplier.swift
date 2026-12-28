import Shared

enum StarterRulesApplier {
    static func apply(_ config: StarterConfig) {
        Balance.starterLevel = config.starterLevel
        Balance.starterHouseCapacity = config.starterHouseCapacity
        Balance.starterWorkerCapacity = config.starterWorkerCapacity
        Balance.starterCoinsPerAdult = config.starterCoinsPerAdult
        Balance.starterTradeSkill = config.starterTradeSkill
        Balance.starterBuildingSkill = config.starterBuildingSkill
        Balance.starterHousingTaxPerAdult = config.starterHousingTaxPerAdult
        Balance.nameMaximumLength = config.nameMaximumLength
        Balance.initialObjectsPerKind = config.initialObjectsPerKind
        Balance.maximumObjectsPerKind = config.maximumObjectsPerKind
    }
}
