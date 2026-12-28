import Shared

enum RiskRulesApplier {
    static func apply(_ config: RiskConfig) {
        Balance.newspaperGiftRiskChanceRange = config.newspaperGiftRiskChanceRange
        Balance.riskMaximum = config.riskMaximum
        Balance.riskWeightScale = config.riskWeightScale
        Balance.riskGeneralWeights = config.riskGeneralWeights
        Balance.riskBirthChanceRange = config.riskBirthChanceRange
        Balance.riskEffectReference = config.riskEffectReference
    }
}
