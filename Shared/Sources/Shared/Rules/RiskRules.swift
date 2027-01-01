import Foundation

public enum RiskConfigurationError: LocalizedError {
    case invalidInfluenceDistribution

    public var errorDescription: String? {
        "Risk settings cannot produce a valid household influence distribution."
    }
}

public struct RiskConfig: Codable, Sendable, Equatable {
    public var newspaperGiftRiskChanceRange: Double
    public var riskMaximum: Int
    public var riskWeightScale: Int
    public var riskGeneralWeights: [Int]
    public var riskBirthChanceRange: Double
    public var riskEffectReference: Double
    public var queenInfluencePerRiskStep: Double
    public var villageShareAtVillageMaximum: Double
    public var villageShareAtHouseholdMaximum: Double
    public var moodHouseholdInfluenceShift: Double

    public init(newspaperGiftRiskChanceRange: Double = 0.125, riskMaximum: Int = 6, riskWeightScale: Int = 10000, riskGeneralWeights: [Int] = [3300, 2833, 2367, 1900, 1433, 967, 500], riskBirthChanceRange: Double = 0.8, riskEffectReference: Double = 4.98, queenInfluencePerRiskStep: Double = 0.005, villageShareAtVillageMaximum: Double = 0.875, villageShareAtHouseholdMaximum: Double = 0.0625, moodHouseholdInfluenceShift: Double = 0.02) {
        self.newspaperGiftRiskChanceRange = newspaperGiftRiskChanceRange
        self.riskMaximum = riskMaximum
        self.riskWeightScale = riskWeightScale
        self.riskGeneralWeights = riskGeneralWeights
        self.riskBirthChanceRange = riskBirthChanceRange
        self.riskEffectReference = riskEffectReference
        self.queenInfluencePerRiskStep = queenInfluencePerRiskStep
        self.villageShareAtVillageMaximum = villageShareAtVillageMaximum
        self.villageShareAtHouseholdMaximum = villageShareAtHouseholdMaximum
        self.moodHouseholdInfluenceShift = moodHouseholdInfluenceShift
    }

    private enum CodingKeys: String, CodingKey {
        case newspaperGiftRiskChanceRange, riskMaximum, riskWeightScale, riskGeneralWeights
        case riskBirthChanceRange, riskEffectReference, queenInfluencePerRiskStep
        case villageShareAtVillageMaximum, villageShareAtHouseholdMaximum, moodHouseholdInfluenceShift
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        newspaperGiftRiskChanceRange = try c.decode(Double.self, forKey: .newspaperGiftRiskChanceRange)
        riskMaximum = try c.decode(Int.self, forKey: .riskMaximum)
        riskWeightScale = try c.decode(Int.self, forKey: .riskWeightScale)
        riskGeneralWeights = try c.decode([Int].self, forKey: .riskGeneralWeights)
        riskBirthChanceRange = try c.decode(Double.self, forKey: .riskBirthChanceRange)
        riskEffectReference = try c.decode(Double.self, forKey: .riskEffectReference)
        queenInfluencePerRiskStep = try c.decodeIfPresent(Double.self, forKey: .queenInfluencePerRiskStep) ?? 0.005
        villageShareAtVillageMaximum = try c.decodeIfPresent(Double.self, forKey: .villageShareAtVillageMaximum) ?? 0.875
        villageShareAtHouseholdMaximum = try c.decodeIfPresent(Double.self, forKey: .villageShareAtHouseholdMaximum) ?? 0.0625
        moodHouseholdInfluenceShift = try c.decodeIfPresent(Double.self, forKey: .moodHouseholdInfluenceShift) ?? 0.02
    }

    public func validate(householdWeights: [Int]) throws {
        let ratios = [villageShareAtVillageMaximum, villageShareAtHouseholdMaximum]
        let increase = queenInfluencePerRiskStep * Double(riskMaximum) * 2
        guard riskMaximum > 0, riskWeightScale > 0,
              riskGeneralWeights.count == 7, householdWeights.count == 7,
              queenInfluencePerRiskStep.isFinite, queenInfluencePerRiskStep >= 0,
              moodHouseholdInfluenceShift.isFinite, (0...0.02).contains(moodHouseholdInfluenceShift),
              increase.isFinite, ratios.allSatisfy({ $0.isFinite && (0...1).contains($0) }) else {
            throw RiskConfigurationError.invalidInfluenceDistribution
        }
        let scale = Double(riskWeightScale)
        for (general, household) in zip(riskGeneralWeights, householdWeights) {
            let villageShare = Double(general) / scale
            let householdShare = Double(household) / scale
            guard villageShare >= 0, householdShare >= 0,
                  villageShare + householdShare <= 1,
                  villageShare + householdShare > 0,
                  villageShare + householdShare >= increase else {
                throw RiskConfigurationError.invalidInfluenceDistribution
            }
        }
    }
    public static let defaults = RiskConfig()
}
