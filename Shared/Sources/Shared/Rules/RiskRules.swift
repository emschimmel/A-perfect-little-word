import Foundation

public struct RiskConfig: Codable, Sendable, Equatable {
    public var newspaperGiftRiskChanceRange: Double
    public var riskMaximum: Int
    public var riskWeightScale: Int
    public var riskGeneralWeights: [Int]
    public var riskBirthChanceRange: Double
    public var riskEffectReference: Double

    public init(newspaperGiftRiskChanceRange: Double = 0.125, riskMaximum: Int = 6, riskWeightScale: Int = 10000, riskGeneralWeights: [Int] = [3300, 2833, 2367, 1900, 1433, 967, 500], riskBirthChanceRange: Double = 0.8, riskEffectReference: Double = 4.98) {
        self.newspaperGiftRiskChanceRange = newspaperGiftRiskChanceRange
        self.riskMaximum = riskMaximum
        self.riskWeightScale = riskWeightScale
        self.riskGeneralWeights = riskGeneralWeights
        self.riskBirthChanceRange = riskBirthChanceRange
        self.riskEffectReference = riskEffectReference
    }
    public static let defaults = RiskConfig()
}
