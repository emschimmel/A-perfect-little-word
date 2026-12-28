import Shared

enum VisitorRulesApplier {
    static func apply(_ config: ScavengerAndVisitorConfig) {
        Balance.hotelStayPrice = config.hotelStayPrice
        Balance.hotelCheckoutMinute = config.hotelCheckoutMinute
        Balance.hotelWakeMinute = config.hotelWakeMinute
        Balance.hotelRoomsPerFloor = config.hotelRoomsPerFloor
        Balance.scavengerCollectBonusMultiplier = config.scavengerCollectBonusMultiplier
        Balance.scavengerGatheredRewardSources = config.scavengerGatheredRewardSources
        Balance.scavengerDailyQuestCount = config.scavengerDailyQuestCount
        Balance.scavengerMinimumFindCount = config.scavengerMinimumFindCount
        Balance.scavengerDailyCandidateCount = config.scavengerDailyCandidateCount
        Balance.scavengerDailyPotentialPlacementCount = config.scavengerDailyPotentialPlacementCount
        Balance.scavengerMaximumFindNumerator = config.scavengerMaximumFindNumerator
        Balance.scavengerMaximumFindDenominator = config.scavengerMaximumFindDenominator
        Balance.scavengerOutsideFindDenominator = config.scavengerOutsideFindDenominator
        Balance.scavengerDoRewardFood = config.scavengerDoRewardFood
        Balance.scavengerCraftRewardMinutes = config.scavengerCraftRewardMinutes
        Balance.scavengerReferenceWorkbenchLevel = config.scavengerReferenceWorkbenchLevel
        Balance.scavengerReferenceCastleLevel = config.scavengerReferenceCastleLevel
        Balance.visitorGatheringXPPerItem = config.visitorGatheringXPPerItem
        Balance.visitorXPPerLevel = config.visitorXPPerLevel
    }
}
