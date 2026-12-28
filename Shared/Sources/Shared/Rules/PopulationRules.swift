import Foundation

public struct PopulationBirthConfig: Codable, Sendable, Equatable {
    public var birthChance: Double
    public var pregnancyDays: Int

    public init(birthChance: Double = 0.2, pregnancyDays: Int = 1) {
        self.birthChance = birthChance
        self.pregnancyDays = pregnancyDays
    }
    public static let defaults = PopulationBirthConfig()
}

public struct PopulationImmigrationConfig: Codable, Sendable, Equatable {
    public var immigrationIntervalDays: IntRangeConfig
    public var immigrantLanguageDays: Int

    public init(immigrationIntervalDays: IntRangeConfig = .init(min: 30, max: 45), immigrantLanguageDays: Int = 180) {
        self.immigrationIntervalDays = immigrationIntervalDays
        self.immigrantLanguageDays = immigrantLanguageDays
    }
    public static let defaults = PopulationImmigrationConfig()
}

public struct PopulationHouseholdRulesConfig: Codable, Sendable, Equatable {
    public var strictChildLimit: Int
    public var adoptionFee: Int
    public var extremeChildPenalty: Int

    public init(strictChildLimit: Int = 2, adoptionFee: Int = 100, extremeChildPenalty: Int = 1000) {
        self.strictChildLimit = strictChildLimit
        self.adoptionFee = adoptionFee
        self.extremeChildPenalty = extremeChildPenalty
    }
    public static let defaults = PopulationHouseholdRulesConfig()
}

public struct PopulationDecisionWeightsConfig: Codable, Sendable, Equatable {
    public var workerSurvivalScore: Int
    public var workerVillageScore: Int
    public var housingPriorityFraction: Double

    public init(workerSurvivalScore: Int = 3, workerVillageScore: Int = 1, housingPriorityFraction: Double = 0.5) {
        self.workerSurvivalScore = workerSurvivalScore
        self.workerVillageScore = workerVillageScore
        self.housingPriorityFraction = housingPriorityFraction
    }
    public static let defaults = PopulationDecisionWeightsConfig()
}

public struct PopulationGeneralConfig: Codable, Sendable, Equatable {
    public var housingMaximumPriorityFraction: Double

    public init(housingMaximumPriorityFraction: Double = 0.99) {
        self.housingMaximumPriorityFraction = housingMaximumPriorityFraction
    }
    public static let defaults = PopulationGeneralConfig()
}

public struct PopulationConfig: Codable, Sendable, Equatable {
    public var birth: PopulationBirthConfig
    public var immigration: PopulationImmigrationConfig
    public var household_rules: PopulationHouseholdRulesConfig
    public var decision_weights: PopulationDecisionWeightsConfig
    public var general: PopulationGeneralConfig

    public init(birth: PopulationBirthConfig = .defaults, immigration: PopulationImmigrationConfig = .defaults, household_rules: PopulationHouseholdRulesConfig = .defaults, decision_weights: PopulationDecisionWeightsConfig = .defaults, general: PopulationGeneralConfig = .defaults) {
        self.birth = birth
        self.immigration = immigration
        self.household_rules = household_rules
        self.decision_weights = decision_weights
        self.general = general
    }
    public static let defaults = PopulationConfig()
}
