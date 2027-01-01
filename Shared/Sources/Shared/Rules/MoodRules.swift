import Foundation

public enum MoodConfigurationError: LocalizedError {
    case invalidOutgrownWorkSkill

    public var errorDescription: String? {
        "The outgrown-work skill threshold must be within the supported skill range."
    }
}

public struct MoodConfig: Codable, Sendable, Equatable {
    public var moodBoostDurationMinutes: Int
    public var moodPenaltyDurationMinutes: Int
    public var birthMoodPenaltyMultiplier: Double
    public var moodHappyProductionMultiplier: Double
    public var moodAngryProductionMultiplier: Double
    public var moodHappyLearningMultiplier: Double
    public var moodAngryLearningMultiplier: Double
    public var outgrownWorkSkillLevel: Int

    public init(moodBoostDurationMinutes: Int = 360, moodPenaltyDurationMinutes: Int = 360, birthMoodPenaltyMultiplier: Double = 0.75, moodHappyProductionMultiplier: Double = 1.1, moodAngryProductionMultiplier: Double = 0.9, moodHappyLearningMultiplier: Double = 1.1, moodAngryLearningMultiplier: Double = 0.9, outgrownWorkSkillLevel: Int = 20) {
        self.moodBoostDurationMinutes = moodBoostDurationMinutes
        self.moodPenaltyDurationMinutes = moodPenaltyDurationMinutes
        self.birthMoodPenaltyMultiplier = birthMoodPenaltyMultiplier
        self.moodHappyProductionMultiplier = moodHappyProductionMultiplier
        self.moodAngryProductionMultiplier = moodAngryProductionMultiplier
        self.moodHappyLearningMultiplier = moodHappyLearningMultiplier
        self.moodAngryLearningMultiplier = moodAngryLearningMultiplier
        self.outgrownWorkSkillLevel = outgrownWorkSkillLevel
    }

    private enum CodingKeys: String, CodingKey {
        case moodBoostDurationMinutes, moodPenaltyDurationMinutes, birthMoodPenaltyMultiplier
        case moodHappyProductionMultiplier, moodAngryProductionMultiplier
        case moodHappyLearningMultiplier, moodAngryLearningMultiplier, outgrownWorkSkillLevel
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        moodBoostDurationMinutes = try c.decode(Int.self, forKey: .moodBoostDurationMinutes)
        moodPenaltyDurationMinutes = try c.decode(Int.self, forKey: .moodPenaltyDurationMinutes)
        birthMoodPenaltyMultiplier = try c.decode(Double.self, forKey: .birthMoodPenaltyMultiplier)
        moodHappyProductionMultiplier = try c.decode(Double.self, forKey: .moodHappyProductionMultiplier)
        moodAngryProductionMultiplier = try c.decode(Double.self, forKey: .moodAngryProductionMultiplier)
        moodHappyLearningMultiplier = try c.decode(Double.self, forKey: .moodHappyLearningMultiplier)
        moodAngryLearningMultiplier = try c.decode(Double.self, forKey: .moodAngryLearningMultiplier)
        outgrownWorkSkillLevel = try c.decodeIfPresent(Int.self, forKey: .outgrownWorkSkillLevel) ?? 20
    }

    public func validate(maximumWorkSkill: Int) throws {
        guard (1...max(1, maximumWorkSkill)).contains(outgrownWorkSkillLevel),
              maximumWorkSkill >= 1 else {
            throw MoodConfigurationError.invalidOutgrownWorkSkill
        }
    }
    public static let defaults = MoodConfig()
}
