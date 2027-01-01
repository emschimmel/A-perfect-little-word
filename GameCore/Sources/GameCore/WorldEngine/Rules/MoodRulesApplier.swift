import Shared

enum MoodRulesApplier {
    static func apply(_ config: MoodConfig) {
        Balance.moodBoostDurationMinutes = config.moodBoostDurationMinutes
        Balance.moodPenaltyDurationMinutes = config.moodPenaltyDurationMinutes
        Balance.outgrownWorkSkillLevel = config.outgrownWorkSkillLevel
        Balance.birthMoodPenaltyMultiplier = config.birthMoodPenaltyMultiplier
        Balance.moodHappyProductionMultiplier = config.moodHappyProductionMultiplier
        Balance.moodAngryProductionMultiplier = config.moodAngryProductionMultiplier
        Balance.moodHappyLearningMultiplier = config.moodHappyLearningMultiplier
        Balance.moodAngryLearningMultiplier = config.moodAngryLearningMultiplier
    }
}
