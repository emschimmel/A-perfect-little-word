import Shared

enum MoodRulesApplier {
    static func apply(_ config: MoodConfig) {
        Balance.moodBoostDurationMinutes = config.moodBoostDurationMinutes
        Balance.moodPenaltyDurationMinutes = config.moodPenaltyDurationMinutes
        Balance.outgrownWorkSkillLevel = config.outgrownWorkSkillLevel
        Balance.newAdultMoodInfluence = config.newAdultMoodInfluence
        Balance.childWishWaitingDays = config.childWishWaitingDays
        Balance.childWishMoodStepDays = config.childWishMoodStepDays
        Balance.childWishMinimumInfluences = config.childWishMinimumInfluences
        Balance.childWishMaximumInfluences = config.childWishMaximumInfluences
        Balance.birthMoodPenaltyMultiplier = config.birthMoodPenaltyMultiplier
        Balance.moodHappyProductionMultiplier = config.moodHappyProductionMultiplier
        Balance.moodAngryProductionMultiplier = config.moodAngryProductionMultiplier
        Balance.moodHappyLearningMultiplier = config.moodHappyLearningMultiplier
        Balance.moodAngryLearningMultiplier = config.moodAngryLearningMultiplier
    }
}
