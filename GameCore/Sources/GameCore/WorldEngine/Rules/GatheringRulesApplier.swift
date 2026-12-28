import Shared

enum GatheringRulesApplier {
    static func apply(_ config: GatheringAndResourcesConfig) {
        Balance.objectsPerWorkday = config.objectsPerWorkday
        Balance.collectedKindReplenishment = config.collectedKindReplenishment
        Balance.uncollectedKindMaximumReplenishment = config.uncollectedKindMaximumReplenishment
        Balance.gathererDailyYield = config.gathererDailyYield
        Balance.huntedAnimalFood = config.huntedAnimalFood
        Balance.gatheredPlantFood = config.gatheredPlantFood
        Balance.appleTreeChance = config.appleTreeChance
        Balance.pearTreeChance = config.pearTreeChance
        Balance.fruitTreeBearingChance = config.fruitTreeBearingChance
        Balance.fruitFoodPoints = config.fruitFoodPoints
        Balance.visitorGatheringYield = config.visitorGatheringYield
        Balance.visitorGatheringDurationMilliseconds = config.visitorGatheringDurationMilliseconds
        Balance.gatheringMinutesPerObject = config.gatheringMinutesPerObject
        Balance.chestChance = config.chestChance
        Balance.sightBase = config.sightBase
    }
}
