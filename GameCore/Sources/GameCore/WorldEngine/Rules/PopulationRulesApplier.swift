import Shared

enum PopulationRulesApplier {
    static func apply(_ config: PopulationConfig) {
        Balance.birthChance = config.birth.birthChance
        Balance.pregnancyDays = config.birth.pregnancyDays
        Balance.immigrationIntervalDays = config.immigration.immigrationIntervalDays.min...config.immigration.immigrationIntervalDays.max
        Balance.immigrantLanguageDays = config.immigration.immigrantLanguageDays
        Balance.strictChildLimit = config.household_rules.strictChildLimit
        Balance.adoptionFee = config.household_rules.adoptionFee
        Balance.extremeChildPenalty = config.household_rules.extremeChildPenalty
        Balance.workerSurvivalScore = config.decision_weights.workerSurvivalScore
        Balance.workerVillageScore = config.decision_weights.workerVillageScore
        Balance.housingPriorityFraction = config.decision_weights.housingPriorityFraction
        Balance.housingMaximumPriorityFraction = config.general.housingMaximumPriorityFraction
    }
}
