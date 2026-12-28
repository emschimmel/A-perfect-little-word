import Foundation

public struct MoodConfig: Codable, Sendable, Equatable {
    public var moodBoostDurationMinutes: Int
    public var moodPenaltyDurationMinutes: Int
    public var birthMoodPenaltyMultiplier: Double
    public var moodHappyProductionMultiplier: Double
    public var moodAngryProductionMultiplier: Double
    public var moodHappyLearningMultiplier: Double
    public var moodAngryLearningMultiplier: Double

    public init(moodBoostDurationMinutes: Int = 360, moodPenaltyDurationMinutes: Int = 360, birthMoodPenaltyMultiplier: Double = 0.75, moodHappyProductionMultiplier: Double = 1.1, moodAngryProductionMultiplier: Double = 0.9, moodHappyLearningMultiplier: Double = 1.1, moodAngryLearningMultiplier: Double = 0.9) {
        self.moodBoostDurationMinutes = moodBoostDurationMinutes
        self.moodPenaltyDurationMinutes = moodPenaltyDurationMinutes
        self.birthMoodPenaltyMultiplier = birthMoodPenaltyMultiplier
        self.moodHappyProductionMultiplier = moodHappyProductionMultiplier
        self.moodAngryProductionMultiplier = moodAngryProductionMultiplier
        self.moodHappyLearningMultiplier = moodHappyLearningMultiplier
        self.moodAngryLearningMultiplier = moodAngryLearningMultiplier
    }
    public static let defaults = MoodConfig()
}
