import Shared

enum RiskRulesApplier {
    static func apply(_ config: RiskConfig) {
        Balance.newspaperGiftRiskChanceRange = config.newspaperGiftRiskChanceRange
        Balance.riskMaximum = config.riskMaximum
        Balance.riskWeightScale = config.riskWeightScale
        Balance.riskGeneralWeights = config.riskGeneralWeights
        Balance.riskBirthChanceRange = config.riskBirthChanceRange
        Balance.riskEffectReference = config.riskEffectReference
        Balance.queenInfluencePerRiskStep = config.queenInfluencePerRiskStep
        Balance.villageShareAtVillageMaximum = config.villageShareAtVillageMaximum
        Balance.villageShareAtHouseholdMaximum = config.villageShareAtHouseholdMaximum
        Balance.moodHouseholdInfluenceShift = config.moodHouseholdInfluenceShift
    }
}
