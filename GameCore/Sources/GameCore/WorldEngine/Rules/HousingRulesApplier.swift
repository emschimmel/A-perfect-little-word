import Shared

enum HousingRulesApplier {
    static func apply(_ config: HousingAndConstructionConfig) {
        Balance.debugCollapseAfterDays = config.construction.defaultCollapseAfterDays
        Balance.maximumHouseLevel = config.housing.maximumHouseLevel
        Balance.woodOnlyHouseUpgradeMaximumLevel = config.housing.woodOnlyHouseUpgradeMaximumLevel
        Balance.immigrantHouseMaterial = config.housing.immigrantHouseMaterial
        Balance.catsPerHouse = config.housing.catsPerHouse
        Balance.animalHouseSideWeight = config.housing.animalHouseSideWeight
        Balance.legacyWalkingMinutesPerHouseWidth = config.housing.legacyWalkingMinutesPerHouseWidth
        Balance.walkingMinutesPerHouseWidth = config.housing.walkingMinutesPerHouseWidth
        Balance.workerHouseholdScore = config.housing.workerHouseholdScore
        Balance.riskHouseholdWeights = config.housing.risk.riskHouseholdWeights
        Balance.maximumProductionBuildingLevel = config.construction.maximumProductionBuildingLevel
        Balance.mainBuildingBonusDivisor = config.construction.mainBuildingBonusDivisor
        Balance.woodworkingNailThreshold = config.construction.woodworkingNailThreshold
        Balance.automaticUpgradeGains = config.construction.automaticUpgradeGains
        Balance.toolDurationDays = config.construction.toolDurationDays
        Balance.constructionWoodPerLevel = config.construction.constructionWoodPerLevel
        Balance.constructionIronPerLevel = config.construction.constructionIronPerLevel
        Balance.constructionMasonryPerLevel = config.construction.constructionMasonryPerLevel
        Balance.constructionDiscountScale = config.construction.constructionDiscountScale
        Balance.maximumConstructionWorkdays = config.construction.maximumConstructionWorkdays
        Balance.constructionIdleDays = config.construction.constructionIdleDays
        Balance.builderBaseWorkUnits = config.construction.builderBaseWorkUnits
        Balance.roadTravelMultiplier = config.construction.roadTravelMultiplier
        Balance.riskUpgradeEarlySlotsPerLevel = config.construction.risk.riskUpgradeEarlySlotsPerLevel
    }
}
