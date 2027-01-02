import Foundation

public enum MoodConfigurationError: LocalizedError {
    case invalidOutgrownWorkSkill
    case invalidNewAdultMoodInfluence
    case invalidChildWishInfluence

    public var errorDescription: String? {
        switch self {
        case .invalidOutgrownWorkSkill:
            return "The outgrown-work skill threshold must be within the supported skill range."
        case .invalidNewAdultMoodInfluence:
            return "The new-adult mood influence must be a finite fraction between 0 and 1."
        case .invalidChildWishInfluence:
            return "The child-wish waiting periods and influence fractions are invalid."
        }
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
    public var newAdultMoodInfluence: Double
    public var childWishWaitingDays: [Int]
    public var childWishMoodStepDays: Int
    public var childWishMinimumInfluences: [Double]
    public var childWishMaximumInfluences: [Double]

    public init(moodBoostDurationMinutes: Int = 360, moodPenaltyDurationMinutes: Int = 360, birthMoodPenaltyMultiplier: Double = 0.75, moodHappyProductionMultiplier: Double = 1.1, moodAngryProductionMultiplier: Double = 0.9, moodHappyLearningMultiplier: Double = 1.1, moodAngryLearningMultiplier: Double = 0.9, outgrownWorkSkillLevel: Int = 20, newAdultMoodInfluence: Double = 0.33, childWishWaitingDays: [Int] = [10, 20, 30], childWishMoodStepDays: Int = 10, childWishMinimumInfluences: [Double] = [0, 0, 0, 0.05], childWishMaximumInfluences: [Double] = [0.02, 0.10, 0.20, 0.33]) {
        self.moodBoostDurationMinutes = moodBoostDurationMinutes
        self.moodPenaltyDurationMinutes = moodPenaltyDurationMinutes
        self.birthMoodPenaltyMultiplier = birthMoodPenaltyMultiplier
        self.moodHappyProductionMultiplier = moodHappyProductionMultiplier
        self.moodAngryProductionMultiplier = moodAngryProductionMultiplier
        self.moodHappyLearningMultiplier = moodHappyLearningMultiplier
        self.moodAngryLearningMultiplier = moodAngryLearningMultiplier
        self.outgrownWorkSkillLevel = outgrownWorkSkillLevel
        self.newAdultMoodInfluence = newAdultMoodInfluence
        self.childWishWaitingDays = childWishWaitingDays
        self.childWishMoodStepDays = childWishMoodStepDays
        self.childWishMinimumInfluences = childWishMinimumInfluences
        self.childWishMaximumInfluences = childWishMaximumInfluences
    }

    private enum CodingKeys: String, CodingKey {
        case moodBoostDurationMinutes, moodPenaltyDurationMinutes, birthMoodPenaltyMultiplier
        case moodHappyProductionMultiplier, moodAngryProductionMultiplier
        case moodHappyLearningMultiplier, moodAngryLearningMultiplier, outgrownWorkSkillLevel
        case newAdultMoodInfluence
        case childWishWaitingDays, childWishMoodStepDays, childWishMinimumInfluences, childWishMaximumInfluences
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
        newAdultMoodInfluence = try c.decodeIfPresent(Double.self, forKey: .newAdultMoodInfluence) ?? 0.33
        childWishWaitingDays = try c.decodeIfPresent([Int].self, forKey: .childWishWaitingDays) ?? [10, 20, 30]
        childWishMoodStepDays = try c.decodeIfPresent(Int.self, forKey: .childWishMoodStepDays) ?? 10
        childWishMinimumInfluences = try c.decodeIfPresent([Double].self, forKey: .childWishMinimumInfluences) ?? [0, 0, 0, 0.05]
        childWishMaximumInfluences = try c.decodeIfPresent([Double].self, forKey: .childWishMaximumInfluences) ?? [0.02, 0.10, 0.20, 0.33]
    }

    public func validate(maximumWorkSkill: Int) throws {
        guard (1...max(1, maximumWorkSkill)).contains(outgrownWorkSkillLevel),
              maximumWorkSkill >= 1 else {
            throw MoodConfigurationError.invalidOutgrownWorkSkill
        }
        guard newAdultMoodInfluence.isFinite, (0...1).contains(newAdultMoodInfluence) else {
            throw MoodConfigurationError.invalidNewAdultMoodInfluence
        }
        let validBounds = childWishMinimumInfluences.count == childWishWaitingDays.count + 1 &&
            childWishMaximumInfluences.count == childWishMinimumInfluences.count &&
            zip(childWishMinimumInfluences, childWishMaximumInfluences).allSatisfy {
                $0.isFinite && $1.isFinite && (0...1).contains($0) && ($0...1).contains($1)
            }
        guard childWishMoodStepDays > 0, !childWishWaitingDays.isEmpty,
              childWishWaitingDays.allSatisfy({ $0 > 0 }),
              zip(childWishWaitingDays, childWishWaitingDays.dropFirst()).allSatisfy({ $0 < $1 }),
              validBounds else {
            throw MoodConfigurationError.invalidChildWishInfluence
        }
    }
    public static let defaults = MoodConfig()
}
