import Foundation

public struct ScavengerAndVisitorConfig: Codable, Sendable, Equatable {
    public var hotelStayPrice: Int
    public var hotelCheckoutMinute: Int
    public var hotelWakeMinute: Int
    public var hotelRoomsPerFloor: Int
    public var scavengerCollectBonusMultiplier: Int
    public var scavengerGatheredRewardSources: Int
    public var scavengerDailyQuestCount: Int
    public var scavengerMinimumFindCount: Int
    public var scavengerDailyCandidateCount: Int
    public var scavengerDailyPotentialPlacementCount: Int
    public var scavengerMaximumFindNumerator: Int
    public var scavengerMaximumFindDenominator: Int
    public var scavengerOutsideFindDenominator: Int
    public var scavengerDoRewardFood: Int
    public var scavengerCraftRewardMinutes: Int
    public var scavengerReferenceWorkbenchLevel: Int
    public var scavengerReferenceCastleLevel: Int
    public var visitorGatheringXPPerItem: Int
    public var visitorXPPerLevel: Int

    public init(hotelStayPrice: Int = 100, hotelCheckoutMinute: Int = 600, hotelWakeMinute: Int = 420, hotelRoomsPerFloor: Int = 3, scavengerCollectBonusMultiplier: Int = 2, scavengerGatheredRewardSources: Int = 4, scavengerDailyQuestCount: Int = 10, scavengerMinimumFindCount: Int = 3, scavengerDailyCandidateCount: Int = 30, scavengerDailyPotentialPlacementCount: Int = 6, scavengerMaximumFindNumerator: Int = 3, scavengerMaximumFindDenominator: Int = 5, scavengerOutsideFindDenominator: Int = 2, scavengerDoRewardFood: Int = 100, scavengerCraftRewardMinutes: Int = 240, scavengerReferenceWorkbenchLevel: Int = 1, scavengerReferenceCastleLevel: Int = 1, visitorGatheringXPPerItem: Int = 1, visitorXPPerLevel: Int = 10) {
        self.hotelStayPrice = hotelStayPrice
        self.hotelCheckoutMinute = hotelCheckoutMinute
        self.hotelWakeMinute = hotelWakeMinute
        self.hotelRoomsPerFloor = hotelRoomsPerFloor
        self.scavengerCollectBonusMultiplier = scavengerCollectBonusMultiplier
        self.scavengerGatheredRewardSources = scavengerGatheredRewardSources
        self.scavengerDailyQuestCount = scavengerDailyQuestCount
        self.scavengerMinimumFindCount = scavengerMinimumFindCount
        self.scavengerDailyCandidateCount = scavengerDailyCandidateCount
        self.scavengerDailyPotentialPlacementCount = scavengerDailyPotentialPlacementCount
        self.scavengerMaximumFindNumerator = scavengerMaximumFindNumerator
        self.scavengerMaximumFindDenominator = scavengerMaximumFindDenominator
        self.scavengerOutsideFindDenominator = scavengerOutsideFindDenominator
        self.scavengerDoRewardFood = scavengerDoRewardFood
        self.scavengerCraftRewardMinutes = scavengerCraftRewardMinutes
        self.scavengerReferenceWorkbenchLevel = scavengerReferenceWorkbenchLevel
        self.scavengerReferenceCastleLevel = scavengerReferenceCastleLevel
        self.visitorGatheringXPPerItem = visitorGatheringXPPerItem
        self.visitorXPPerLevel = visitorXPPerLevel
    }
    public static let defaults = ScavengerAndVisitorConfig()
}
