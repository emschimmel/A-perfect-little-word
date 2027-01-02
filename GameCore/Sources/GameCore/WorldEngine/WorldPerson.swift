import Foundation

extension World {
    struct FairResidentVisit: Codable, Sendable {
        let day: Int
        let escortID: ID?
    }

    struct FairResidentSouvenir: Codable, Sendable {
        let kind: FairSouvenirKind
        let purchasedAtMinute: Int
    }

    struct PlannedBusDeparture: Codable, Sendable {
        var day: Int
        var minute: Int
        var workplaceID: ID
    }

    struct OutgrownWorkMood: Codable, Sendable {
        var skill: Skill
        var untilMinute: Int
    }

    struct PendingHouseStorageMood: Codable, Sendable {
        var positive: Bool
        var durationMinutes: Int
    }

    struct OrdinaryWorkPlan: Codable, Sendable {
        enum Interest: String, Codable, Sendable { case village, household, queen }

        struct Option: Codable, Equatable, Sendable {
            var kind: WorkKind
            var buildingID: ID?
            var level: Int
            var blocked: Bool
            var survival: Bool
            var villageNeed: Bool
            var unhappy: Bool
            var expectedFood: Int
        }

        struct Context: Codable, Equatable, Sendable {
            var houseID: ID
            var influence: RiskInfluenceView
            var strictness: QueenStrictness
            var queenMood: MoodView?
            var queenGoodMood: Bool
            var options: [Option]
            var hungry: Bool
            var protectFoodProducer: Bool
            var needsUpgradeWood: Bool
            var canCraftBricks: Bool
            var prioritizeFoodSale: Bool
            var materialsNeeded: [WorkKind]
            var reservedKind: WorkKind?
        }

        var context: Context
        var interest: Interest
        var queenDecision: QueenStrictness?
    }

    struct EducationPlan: Codable, Sendable {
        struct Context: Codable, Equatable, Sendable {
            var houseID: ID
            var houseLevel: Int
            var residents: [ID]
            var occupiedSlots: Int
            var kind: WorkerKind
            var influence: RiskInfluenceView
            var strictness: QueenStrictness
            var focus: QueenFocus
            var queenMood: MoodView?
            var queenGoodMood: Bool
            var schools: [ID]
            var canAffordRestaurant: Bool
            var availableSubjects: [Skill]?
            var needsBricks: Bool?
            var foodOverstocked: Bool?
        }

        var context: Context
        var interest: OrdinaryWorkPlan.Interest
        var queenDecision: QueenStrictness?
    }

    struct ChildWishPlan: Codable, Sendable {
        struct Context: Codable, Equatable, Sendable {
            struct Builder: Codable, Equatable, Sendable {
                var id: ID
                var level: Int
            }
            indirect enum UpgradeState: Codable, Equatable, Sendable {
                case value(wood: Int, iron: Int, bricks: Int, budget: Int,
                           restartPayment: Bool?, builders: [Builder])
            }
            var homeID: ID
            var homeLevel: Int
            var freeSlots: Int
            var hasPartner: Bool
            var eligiblePartnerIDs: [ID]
            var influence: Double
            var riskInfluence: RiskInfluenceView
            var upgradeState: UpgradeState? = nil
        }

        var context: Context
        var personalInterestLeads: Bool
    }

    struct IndependenceMood: Codable, Sendable {
        struct Plan: Codable, Sendable {
            enum Interest: String, Codable, Sendable {
                case personal, village, household, queen
            }

            var homeID: ID
            var destinationIDs: [ID]
            var riskInfluence: RiskInfluenceView
            var personalInfluence: Double
            var personalInterestLeads: Bool
            var constructionSite: GridPoint? = nil
            var eligibleBuilderIDs: [ID]? = nil
            var leadingInterest: Interest? = nil

            var isPersonalInterestLeading: Bool {
                leadingInterest.map { $0 == .personal } ?? personalInterestLeads
            }
        }

        var existingHouseIDs: [ID]
        var firstMoveCompleted: Bool
        var plan: Plan? = nil
        var plannedHouseID: ID? = nil
    }

    struct Person: Codable, Sendable {
        var id: ID
        var name: String
        var sex: Sex
        var kind: WorkerKind
        var homeID: ID?
        var skills: [SkillLevel]
        var missedMeals = 0
        var isDead = false
        var pendingHouseStorageMoods: [PendingHouseStorageMood]? = nil
        var queenIndependenceMoodPending: Bool? = nil
        var queenResidentPlannedHouseID: ID? = nil
        // Nil for worlds saved before newspaper reading was tracked.
        var newspaperReadDay: Int? = nil
        var newspaperFoodTrip: NewspaperFoodTrip? = nil
        var knownObjects: [ID] = []
        var job: Job? = nil
        var journey: Journey? = nil
        var position: GridPoint? = nil
        var residentBusTrip: ResidentBusTrip? = nil
        var plannedBusDeparture: PlannedBusDeparture? = nil
        var workErrand: WorkErrand? = nil
        // D-531: suppress the automatic shopping errand on arrival after an
        // explicitly requested home journey. Optional for older saved worlds.
        var visitorReturningHome: Bool? = nil
        // D-586: after an input shortage remain home until breakfast.
        // Optional for worlds saved before divine work orders.
        var divineSleeping: Bool? = nil
        // D-569: a replaced building order must not lose its earned food wage.
        var divineBuilderWageDay: Int? = nil
        // D-531: an interrupted resident may need a deferred evening meal;
        // nil in older saves.
        var visitorDeferredDinnerDay: Int? = nil
        // D-571: a late visitor work instruction waits for the next morning.
        var visitorDeferredWork: WorkKind? = nil
        var carriedResource: ResourceKind? = nil
        var carriedAmount = 0
        var carriedFoodInventory: FoodInventory? = nil
        var carriedWool: Int? = nil
        var carriedFruit: FoodInventory? = nil
        // Optional for saves made before divine farm interruption accounting.
        var residentFarmSettlement: ResidentFarmSettlement? = nil
        var carriedTools: [ToolKind] = []
        var carriedBricks = 0
        var carriedUpgradeWood: Int? = nil
        var carriedUpgradeIron: Int? = nil
        var carriedCraftStone: Int? = nil
        var carriedFarmItems: [FarmItem]? = nil
        var carriedProducts: [ProductSalesDay.Amount]? = nil
        // D-364: interrupted market property stays with the resident,
        // independently of the current job. Absent in older saved worlds.
        var carriedMarketProperty: MarketProperty? = nil
        var additionalMarketProperties: [MarketProperty]? = nil
        var marketPropertyBundles: [MarketProperty] {
            get { (carriedMarketProperty.map { [$0] } ?? []) + (additionalMarketProperties ?? []) }
            set {
                carriedMarketProperty = newValue.first
                additionalMarketProperties = newValue.count > 1 ? Array(newValue.dropFirst()) : nil
            }
        }
        // D-596: earned output from a replaced divine craft remains separately
        // typed in transit, so a later job cannot reinterpret it on arrival.
        // Optional for saves written before interrupted-craft output tracking.
        var carriedCraftOutputs: [CarriedCraftOutput]? = nil
        // D-364: visitor gifts remain separately typed and identified in transit.
        // Missing in older worlds means there were no tracked carried gifts.
        var carriedVisitorGifts: [VisitorItem]? = nil
        var collectedToday = 0
        var collectedKind: WorkRules.ObjectKind? = nil
        // D-971/D-62: independent of the current job, whose counter can be
        // reset after its output has been delivered and settled.
        var sameDayGatheringDay: Int? = nil
        var sameDayGatheringCount: Int? = nil
        var workedToday = false
        // D-956/D-968: work credit is separate from actual collected objects.
        var gatheringErrandCreditDay: Int? = nil
        var gatheringErrandWorkplaceIDs: [ID]? = nil
        // D-971: persist the last attempted option set so reload and unchanged
        // opportunities cannot repeatedly reroll the same replacement.
        var sameDayWorkReplanDay: Int? = nil
        var sameDayWorkReplanOptions: [String]? = nil
        var sameDayWorkReplanPreviousKind: WorkKind? = nil
        var restaurantWorkedDay: Int? = nil
        var earnedToday: Int? = 0
        var earnedYesterday: Int? = nil
        var productionToday: [ResourceAmount]? = []
        var schoolAttendedToday: Bool? = false
        // Actual matched school participation. Kept independently of the
        // current job so an interruption or save cannot erase the lesson.
        // Missing in older saves.
        var schoolLessonAttendance: [SchoolLessonAttendance]? = nil
        // D-614: last actual lesson, independent of the current assignment.
        var schoolPencilTarget: SchoolPencilTarget? = nil
        var toolAllocationDay: Int? = nil
        var slipDelayUntil: Int? = nil
        var shoppedToday = false
        var schoolProgress: [SkillProgress] = []
        var schoolStudiedSkills: [Skill]? = nil
        // D-632: nil denotes a pre-XP save. School remainder is migrated
        // lazily and proportionally on the first award to each skill.
        var skillExperience: [ResidentSkillExperience]? = nil
        var schoolDaysAttended: Int? = 0 // D-420; nil in older saves.
        var adultAbsentSince: Int? = nil
        var wantsOwnHome: Bool? = nil
        var independenceMood: IndependenceMood? = nil
        var queenTransferred: Bool? = nil
        var familyTransferFromHomeID: ID? = nil // D-418: prevent immediate transfer loops.
        var pregnancyDueDay: Int? = nil // D-522; absent in older saves.
        var pregnancyBabySex: Sex? = nil // D-646; absent when not pregnant or in older saves.
        var pregnancyFatherID: ID? = nil
        // D-899: nil means the parent is not known, including in older saves.
        var biologicalMotherID: ID? = nil
        var biologicalFatherID: ID? = nil
        var familyParentIDs: [ID]? = nil
        var knownPartnerIDs: [ID]? = nil
        var birthHomeID: ID? = nil
        var adoptiveHomeID: ID? = nil
        var immigrantSibling: ImmigrantSiblingLink? = nil
        var immigrantLanguage: String? = nil
        var immigrationDay: Int? = nil
        // D-824: temporary positive mood boost expiry (absolute minute). Nil in older saves.
        var moodBoostUntilMinute: Int? = nil
        // D-825: temporary negative mood expiry (absolute minute). Nil in older saves.
        var moodPenaltyUntilMinute: Int? = nil
        var workConditionMoodUntilMinute: Int? = nil
        var childWishSinceMinute: Int? = nil
        var notHappyWithoutChildWishSinceMinute: Int? = nil
        var childWishPlan: ChildWishPlan? = nil
        var outgrownWorkMoods: [OutgrownWorkMood]? = nil
        var ordinaryWorkPlan: OrdinaryWorkPlan? = nil
        var educationPlan: EducationPlan? = nil
        // D-823: first absolute minute mood became not-happy (angry/neutral) continuously.
        var notHappySinceMinute: Int? = nil
        // D-828: restaurant-eaten positive boost expiry (absolute minute). Nil in older saves.
        var restaurantMoodBoostUntilMinute: Int? = nil
        // Optional for saves from before resident fair admission.
        var fairVisit: FairResidentVisit? = nil
        var fairMealDay: Int? = nil
        var fairLearningBonusDays: [Int]? = nil
        var fairWorkBonusDays: [Int]? = nil
        var fairSouvenirs: [FairResidentSouvenir]? = nil
        var tools: [Tool] = []

        func hasGatheringErrandCredit(at workplaceID: ID, on day: Int) -> Bool {
            gatheringErrandCreditDay == day && gatheringErrandWorkplaceIDs?.contains(workplaceID) == true
        }
    }
}
