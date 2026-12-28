import Foundation

public struct HousingAndConstructionHousingRiskConfig: Codable, Sendable, Equatable {
    public var riskHouseholdWeights: [Int]

    public init(riskHouseholdWeights: [Int] = [5000, 4417, 3833, 3250, 2667, 2083, 1500]) {
        self.riskHouseholdWeights = riskHouseholdWeights
    }
    public static let defaults = HousingAndConstructionHousingRiskConfig()
}

public struct HousingAndConstructionHousingConfig: Codable, Sendable, Equatable {
    public var maximumHouseLevel: Int
    public var woodOnlyHouseUpgradeMaximumLevel: Int
    public var immigrantHouseMaterial: Int
    public var catsPerHouse: Int
    public var animalHouseSideWeight: Double
    public var legacyWalkingMinutesPerHouseWidth: Double
    public var walkingMinutesPerHouseWidth: Double
    public var workerHouseholdScore: Int
    public var risk: HousingAndConstructionHousingRiskConfig

    public init(maximumHouseLevel: Int = 10, woodOnlyHouseUpgradeMaximumLevel: Int = 3, immigrantHouseMaterial: Int = 50, catsPerHouse: Int = 5, animalHouseSideWeight: Double = 0.5, legacyWalkingMinutesPerHouseWidth: Double = 1.0, walkingMinutesPerHouseWidth: Double = 3.0, workerHouseholdScore: Int = 2, risk: HousingAndConstructionHousingRiskConfig = .defaults) {
        self.maximumHouseLevel = maximumHouseLevel
        self.woodOnlyHouseUpgradeMaximumLevel = woodOnlyHouseUpgradeMaximumLevel
        self.immigrantHouseMaterial = immigrantHouseMaterial
        self.catsPerHouse = catsPerHouse
        self.animalHouseSideWeight = animalHouseSideWeight
        self.legacyWalkingMinutesPerHouseWidth = legacyWalkingMinutesPerHouseWidth
        self.walkingMinutesPerHouseWidth = walkingMinutesPerHouseWidth
        self.workerHouseholdScore = workerHouseholdScore
        self.risk = risk
    }
    public static let defaults = HousingAndConstructionHousingConfig()
}

public struct HousingAndConstructionConstructionRiskConfig: Codable, Sendable, Equatable {
    public var riskUpgradeEarlySlotsPerLevel: Double

    public init(riskUpgradeEarlySlotsPerLevel: Double = 0.21) {
        self.riskUpgradeEarlySlotsPerLevel = riskUpgradeEarlySlotsPerLevel
    }
    public static let defaults = HousingAndConstructionConstructionRiskConfig()
}

public struct HousingAndConstructionConstructionConfig: Codable, Sendable, Equatable {
    public var maximumProductionBuildingLevel: Int
    public var mainBuildingBonusDivisor: Double
    public var woodworkingNailThreshold: Int
    public var defaultCollapseAfterDays: Int
    public var automaticUpgradeGains: Int
    public var toolDurationDays: Int
    public var constructionWoodPerLevel: Int
    public var constructionIronPerLevel: Int
    public var constructionMasonryPerLevel: Int
    public var constructionDiscountScale: Int
    public var maximumConstructionWorkdays: Int
    public var constructionIdleDays: Int
    public var builderBaseWorkUnits: Int
    public var roadTravelMultiplier: Double
    public var risk: HousingAndConstructionConstructionRiskConfig

    public init(maximumProductionBuildingLevel: Int = 20, mainBuildingBonusDivisor: Double = 100.0, woodworkingNailThreshold: Int = 20, defaultCollapseAfterDays: Int = 10, automaticUpgradeGains: Int = 5, toolDurationDays: Int = 10, constructionWoodPerLevel: Int = 10, constructionIronPerLevel: Int = 5, constructionMasonryPerLevel: Int = 5, constructionDiscountScale: Int = 100, maximumConstructionWorkdays: Int = 15, constructionIdleDays: Int = 2, builderBaseWorkUnits: Int = 100, roadTravelMultiplier: Double = 0.75, risk: HousingAndConstructionConstructionRiskConfig = .defaults) {
        self.maximumProductionBuildingLevel = maximumProductionBuildingLevel
        self.mainBuildingBonusDivisor = mainBuildingBonusDivisor
        self.woodworkingNailThreshold = woodworkingNailThreshold
        self.defaultCollapseAfterDays = defaultCollapseAfterDays
        self.automaticUpgradeGains = automaticUpgradeGains
        self.toolDurationDays = toolDurationDays
        self.constructionWoodPerLevel = constructionWoodPerLevel
        self.constructionIronPerLevel = constructionIronPerLevel
        self.constructionMasonryPerLevel = constructionMasonryPerLevel
        self.constructionDiscountScale = constructionDiscountScale
        self.maximumConstructionWorkdays = maximumConstructionWorkdays
        self.constructionIdleDays = constructionIdleDays
        self.builderBaseWorkUnits = builderBaseWorkUnits
        self.roadTravelMultiplier = roadTravelMultiplier
        self.risk = risk
    }
    public static let defaults = HousingAndConstructionConstructionConfig()
}

public struct HousingAndConstructionConfig: Codable, Sendable, Equatable {
    public var housing: HousingAndConstructionHousingConfig
    public var construction: HousingAndConstructionConstructionConfig

    public init(housing: HousingAndConstructionHousingConfig = .defaults, construction: HousingAndConstructionConstructionConfig = .defaults) {
        self.housing = housing
        self.construction = construction
    }
    public static let defaults = HousingAndConstructionConfig()
}
