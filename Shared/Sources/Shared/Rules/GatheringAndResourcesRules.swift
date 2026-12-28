import Foundation

public struct GatheringAndResourcesConfig: Codable, Sendable, Equatable {
    public var objectsPerWorkday: Int
    public var collectedKindReplenishment: Int
    public var uncollectedKindMaximumReplenishment: Int
    public var gathererDailyYield: Int
    public var huntedAnimalFood: Int
    public var gatheredPlantFood: Int
    public var appleTreeChance: Double
    public var pearTreeChance: Double
    public var fruitTreeBearingChance: Double
    public var fruitFoodPoints: Int
    public var visitorGatheringYield: Int
    public var visitorGatheringDurationMilliseconds: Int
    public var gatheringMinutesPerObject: Int
    public var chestChance: Double
    public var sightBase: Double

    public init(objectsPerWorkday: Int = 2, collectedKindReplenishment: Int = 1, uncollectedKindMaximumReplenishment: Int = 4, gathererDailyYield: Int = 20, huntedAnimalFood: Int = 20, gatheredPlantFood: Int = 10, appleTreeChance: Double = 0.1, pearTreeChance: Double = 0.1, fruitTreeBearingChance: Double = 0.6, fruitFoodPoints: Int = 5, visitorGatheringYield: Int = 10, visitorGatheringDurationMilliseconds: Int = 15000, gatheringMinutesPerObject: Int = 0, chestChance: Double = 0.005, sightBase: Double = 1.0) {
        self.objectsPerWorkday = objectsPerWorkday
        self.collectedKindReplenishment = collectedKindReplenishment
        self.uncollectedKindMaximumReplenishment = uncollectedKindMaximumReplenishment
        self.gathererDailyYield = gathererDailyYield
        self.huntedAnimalFood = huntedAnimalFood
        self.gatheredPlantFood = gatheredPlantFood
        self.appleTreeChance = appleTreeChance
        self.pearTreeChance = pearTreeChance
        self.fruitTreeBearingChance = fruitTreeBearingChance
        self.fruitFoodPoints = fruitFoodPoints
        self.visitorGatheringYield = visitorGatheringYield
        self.visitorGatheringDurationMilliseconds = visitorGatheringDurationMilliseconds
        self.gatheringMinutesPerObject = gatheringMinutesPerObject
        self.chestChance = chestChance
        self.sightBase = sightBase
    }
    public static let defaults = GatheringAndResourcesConfig()
}
