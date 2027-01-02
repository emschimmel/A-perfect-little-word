import Foundation

/// Codable simulation state. Construct a new village with a seed or restore it
/// using Codable; no UI snapshots are persisted as the source of truth.
public struct World: Codable, Sendable {
    struct NewspaperIssue: Codable, Sendable {
        var publicationDay: Int
        var events: [GameEventView]
        var foodAdvertisements: [NewspaperFoodAdvertisement]? = nil
        var advertisements: [NewspaperAdvertisement]? = nil
        var restaurantAdvertisements: [NewspaperRestaurantAdvertisement]? = nil
    }

    struct NewspaperRestaurantAdvertisement: Codable, Sendable {
        var restaurantID: ID
        var restaurantName: String
    }

    struct NewspaperFoodTrip: Codable, Sendable {
        enum Phase: String, Codable, Sendable { case planned, toDonor, toRecipient, toWork }
        enum Direction: String, Codable, Sendable { case collect, deliver }
        var day: Int
        var donorHouseID: ID
        var recipientHouseID: ID
        var maximumAmount: Int
        var departureMinute: Int
        var phase: Phase
        var product: NewspaperAdvertisedProduct? = nil
        var subtype: String? = nil
        var direction: Direction? = nil
        var donorIsQueen: Bool? = nil
    }

    struct NewspaperFoodAdvertisement: Codable, Sendable {
        var houseID: ID
        var houseName: String
        var kind: NewspaperFoodAdvertisementKind
        var amount: Int
    }

    struct NewspaperAdvertisement: Codable, Sendable {
        var houseID: ID
        var houseName: String
        var kind: NewspaperFoodAdvertisementKind
        var product: NewspaperAdvertisedProduct
        var subtype: String? = nil
        var amount: Int
        var isQueen: Bool = false
    }

    struct ImmigrantSiblingLink: Codable, Sendable {
        var siblingID: ID
        var familyHomeID: ID
    }

    struct HousingTaxAssessment: Codable, Sendable {
        var personID: ID
        var houseID: ID
        var wageExempt: Bool
    }

    struct HouseholdFoodWageCredit: Codable, Sendable {
        var houseID: ID
        var amount: Int
    }

    struct MorningFoodWagePlan: Codable, Sendable {
        var day: Int
        var personIDs: [ID]
    }

    struct SkillProgress: Codable, Sendable {
        var skill: Skill
        var progress: Int
    }

    struct ResidentSkillExperience: Codable, Sendable {
        var skill: Skill
        var xp: Double
    }

    struct SchoolLessonAttendance: Codable, Sendable {
        var day: Int
        var schoolID: ID
        var teacherID: ID
        var pupilID: ID
        var studySkill: Skill
        var teacherSkill: Int
        var schoolLevel: Int
        var minutes: Double
        // D-614: aggregation must not discard when this lesson last occurred.
        // Missing in saves written before this field was introduced.
        var lastLessonMinute: Int? = nil
        // True if either participant was following a divine school order.
        // Optional for attendance recorded before divine lessons existed.
        var divineLesson: Bool? = nil
        // Weighted at the time of teaching; nil for earlier saved lessons.
        var teacherMoodMinutes: Double? = nil
        var pupilMoodMinutes: Double? = nil
    }

    struct SchoolPencilTarget: Codable, Sendable {
        var day: Int
        var skill: Skill
        var lastLessonMinute: Int? = nil
    }

    struct HouseholdDinner: Codable, Sendable {
        var day: Int
        var location: DinnerLocation
        var servedPersonIDs: [ID]
    }

    enum WorkKind: String, Codable, Sendable {
        case wood, iron, stone, hunting, plant, farm, craftWood, craftIron, craftStone, teacher, student, builder, market, errand, restaurant
        var skill: Skill {
            switch self {
            case .wood: return .woodGathering
            case .iron: return .ironGathering
            case .stone: return .stoneGathering
            case .hunting: return .hunting
            case .plant, .farm: return .farming
            case .craftWood: return .woodWorking
            case .craftIron: return .ironWorking
            case .craftStone: return .stoneWorking
            case .teacher, .student: return .teaching
            case .builder: return .buildingEfficiency
            case .market: return .trading
            case .errand: return .trading
            case .restaurant: return .cooking
            }
        }
        var objectKind: WorkRules.ObjectKind? {
            switch self {
            case .wood: return .tree
            case .iron: return .iron
            case .stone: return .stone
            case .hunting: return .wildAnimal
            case .plant: return .plant
            default: return nil
            }
        }
        var activity: WorkerActivity {
            switch self {
            case .wood: return .gatheringWood
            case .iron: return .gatheringIron
            case .stone: return .gatheringStone
            case .hunting: return .hunting
            case .plant: return .gatheringPlants
            case .farm: return .farming
            case .craftWood: return .craftingWood
            case .craftIron: return .craftingIron
            case .craftStone: return .craftingStone
            case .teacher: return .teaching
            case .student: return .studying
            case .builder: return .building
            case .market: return .trading
            case .errand: return .buyingFood
            case .restaurant: return .restaurant
            }
        }
    }

    enum CarriedCraftOutput: Codable, Sendable, Equatable {
        case goods(Int)
        case farmItem(FarmItem, Int)
        case tool(ToolKind, Int)
        case product(SoldProduct, Int)
        case bricks(Int)
    }

    // D-586/D-588: a craft order can span days and several 60-minute units.
    // Optional on Job so older saved worlds remain decodable.
    struct DivineCraft: Codable, Sendable {
        var cutoff: Int
        var completedUnits = 0
        var minutesRemaining = 0
        // Optional for active orders written before minute-based settlement.
        // Such saves can reconstruct progress from their completed units.
        var workedMinutes: Int? = nil
        var creditedOutput: Int? = nil
        var moodWeightedMinutes: Double? = nil
        var unavailableOutput: Int? = nil
        var fairBonusRemainder: Double? = nil
        var fairBonusOutput: Int? = nil
    }

    // D-586/D-588: a gathering order can span the normal dinner cutoff while
    // completing its current object and retaining minute-prorated output.
    // Optional on Job so older saved worlds remain decodable.
    struct DivineGathering: Codable, Sendable {
        var cutoff: Int
        var workedMinutes = 0
        var creditedOutput = 0
        // Older active orders accrued neutral work before mood was tracked.
        var moodWeightedMinutes: Double? = nil
        var fairBonusRemainder: Double? = nil
        var currentTargetID: ID? = nil
        var unitStarted = false
        // Set only after arrival at the selected workplace. Optional so old
        // saves decode as not yet working.
        var workStarted: Bool? = nil
        var lateArrivalUnitAvailable = false
    }

    // D-586/D-588: a divine farm order uses the ordinary full-workday farm
    // duration, prorating the existing per-worker daily output as work accrues.
    // Optional on Job so older saved worlds remain decodable.
    struct DivineFarm: Codable, Sendable {
        var cutoff: Int
        var workedMinutes = 0
        var creditedOutput = 0
        var fairBonusRemainder: Double? = nil
        var workStarted = false
        var lateArrivalUnitAvailable = false
        var lastWorkDay: Int? = nil
    }

    // Missing in older saves. Work is credited to the project each minute;
    // the counters prevent re-crediting it after a save or interruption.
    struct DivineConstruction: Codable, Sendable {
        var cutoff: Int
        var workedMinutes = 0
        var creditedUnits = 0
        var fairBonusRemainder: Double? = nil
        var workStarted = false
        var lastWorkDay: Int? = nil
    }

    // Optional on Job: old saves did not contain divine school orders.
    struct DivineSchool: Codable, Sendable {
        var issuedDay: Int
        var firstSchoolDay: Int
    }

    struct Job: Codable, Sendable {
        var kind: WorkKind
        var buildingID: ID?
        var skill: Int
        var output: Int = 0
        var pupils: [ID] = []
        var studySkill: Skill? = nil
        var productTool: ToolKind? = nil
        var productFarmItem: FarmItem? = nil
        var product: SoldProduct? = nil
        var reservedCraftInput: Int? = nil
        var reservedNails: Int? = nil
        // D-584: distinguish a visitor-ordered craft from a full-day job.
        // Optional for saved worlds from before resident craft orders.
        var visitorCraftOrder: Bool? = nil
        // Optional for saves from before level-zero divine gathering orders.
        var visitorGatheringOrder: Bool? = nil
        var divineGathering: DivineGathering? = nil
        var divineCraft: DivineCraft? = nil
        var divineFarm: DivineFarm? = nil
        // D-597/D-598: optional so older saved jobs continue to decode.
        var divineMarket: DivineMarket? = nil
        var divineConstruction: DivineConstruction? = nil
        var divineSchool: DivineSchool? = nil
        var finished = false
        var returnMinute = Balance.dinnerMinute
        var farmWorkMinutes: Int? = nil
        var farmCreditedOutput: Int? = nil
        var farmStartMinute: Double? = nil
        var farmElapsedMinutes: Double? = nil
        // Weighted work already accrued; absent in saves predating mood effects.
        var farmWeightedMinutes: Double? = nil
        // Newspaper trips may delay ordinary work; consumed when the resident
        // actually reaches the workplace so travel time is not credited.
        var newspaperLateWorkStartMinute: Int? = nil
        var newspaperWorkFraction: Double? = nil
        // Keeps a prorated newspaper craft refund with its original household.
        var reservedCraftHouseID: ID? = nil
    }

    struct Journey: Codable, Sendable {
        enum Purpose: String, Codable, Sendable { case workplace, exploration, target, home, shopping, eggs, fair }
        var purpose: Purpose
        var points: [GridPoint]
        var next = 1
        var remainingOnEdge = 0.0
        var targetID: ID? = nil
        var stepMinutes: [Double]? = nil
        /// D-595: pace (minutes per standard house-width) fixed when this route
        /// started. Absent in saves from before D-595, so such a journey
        /// finishes its current route at the D-392 pace; never rewrite it.
        var walkingMinutesPerHouseWidth: Double? = Balance.walkingMinutesPerHouseWidth

        /// The pace this route is walked at (D-392 for pre-D-595 journeys).
        var pace: Double { walkingMinutesPerHouseWidth ?? Balance.legacyWalkingMinutesPerHouseWidth }
    }

    struct Gatherable: Codable, Sendable {
        var id: ID
        var kind: WorkRules.ObjectKind
        var position: GridPoint
        // Absent in older saves and for non-tree objects.
        var fruitTree: FruitTree? = nil
    }

    struct TrainStation: Codable, Sendable {
        var id: ID
        var position: GridPoint
        var appearance: BuildingAppearance
    }

    var seed: UInt64
    var rng: SplitMix64
    var fruitTreeRNG: SplitMix64? = nil
    var day = 1
    var minute = 0
    var earlyBreakfastPlanDay: Int? = nil
    var earlyBreakfastHouseIDs: [ID]? = nil
    var earlyDepartureDay: Int? = nil
    var earlyDepartureResidentIDs: [ID]? = nil
    // Missing in saves from before per-minute school tracking. A migration
    // during school hours starts reliable tracking on the following day.
    var schoolLessonTrackingStartedDay: Int? = 1
    /// Day for which daily earning/production snapshots are complete; nil in legacy saves.
    var dailyDataDay: Int? = 1
    /// Day the existing person work flags were reset for; nil in legacy saves.
    var workStateDay: Int? = 1
    var nextID: ID = 1
    var villageName: String
    var queenName: String
    var main: Building
    var queenFood = Balance.startFoodMainBuilding
    var queenFoodInventory: FoodInventory? = nil
    var foodCompositionRNG: SplitMix64? = nil
    var homeCookingRNG: SplitMix64? = nil
    // Missing in saves made before the whole-egg inventory migration.
    var foodWholeItemMigrationVersion: Int? = nil
    var people: [Person]
    var houses: [House]
    var buildings: [Building]
    var gatherables: [Gatherable]
    var roads = StarterLayout.sorted(StarterLayout.roadCells)
    // Missing in pre-D-671 worlds. Set only after the entire layout and
    // every affected journey have been migrated successfully.
    var roadWideningVersion: Int? = nil
    var squareCells = StarterLayout.sorted(StarterLayout.squareCells)
    var squareFootpaths: [GridPoint]? = nil
    var coops: [Coop] = []
    var coopScheduledDay = 0
    var cats: [Cat] = []
    var mice: [Mouse] = []
    var resourceOrdinal = Balance.initialObjectsPerKind * WorkRules.ObjectKind.allCases.count
    var collectedKinds: [WorkRules.ObjectKind] = []
    var immigrationNextArrivalDay: Int? = nil
    struct PendingChildMove: Codable, Sendable {
        var childID: ID
        var destinationID: ID
    }
    var lastFoodPrice: Int? = nil
    /// D-421: the priority builder chosen by the morning planner, kept so
    /// same-day replanning can reconstruct the seller designation. Absent in
    /// older saves; `personID` is nil when no priority builder was chosen.
    struct PriorityBuilderRecord: Codable, Sendable {
        var day: Int
        var personID: ID?
    }
    var priorityBuilderRecord: PriorityBuilderRecord? = nil
    var acceleratedChildIDs: [ID]? = nil
    var brickLearnerID: ID? = nil // Obsolete since D-427 (drawn anew daily); kept so old saves decode.
    var generalRiskLevel: Int? = nil // D-417; nil in older saves means zero.
    var strictness: QueenStrictness = .friendly
    var queenFocus: QueenFocus? = QueenFocus.none // D-936; nil in old saves means none.
    var queenFarmPlan: QueenFarmPlan? = nil
    var pendingChildMoves: [PendingChildMove] = []
    var queenEarned = 0
    var housingTaxAssessedDay: Int? = nil
    var housingTaxAssessments: [HousingTaxAssessment]? = nil
    var housingTaxExemptionsResolved: Bool? = nil
    var foodWagePaidIDs: [ID]? = nil
    // D-604/D-611: per-workday claims survive midnight and saves.
    var divineBuilderWageClaims: [DivineBuilderWageClaim]? = nil
    var foodWageCredits: [HouseholdFoodWageCredit]? = nil
    var foodWageProhibitions: [FoodWageProfessionProhibition]? = nil
    var morningFoodWagePlan: MorningFoodWagePlan? = nil
    var queenDinnerPaidDay: Int? = nil
    struct RestaurantDinner: Codable, Sendable {
        var restaurantID: ID
        var houseID: ID
        var personIDs: [ID]
        var terrace: Bool
        var floor: Int? = nil
        var day: Int
        var endsMinute: Int
    }
    var restaurantDinners: [RestaurantDinner]? = nil
    // D-725 (restaurants): absent in old saves; stock remains owned by its
    // originating household until consumed or returned.
    var restaurantStocks: [RestaurantStock]? = nil
    // Breakfast plans do not move or reserve stock until Work starts pickup.
    // Optional for saves from before restaurant planning.
    var restaurantBreakfastPlan: RestaurantBreakfastPlan? = nil
    var additionalRestaurantBreakfastPlans: [RestaurantBreakfastPlan]? = nil
    // D-756: absent in pre-feast saves; present while a feast and its stall
    // transactions are active.
    var feastDayState: FeastDayState? = nil
    // Missing in older saves; the fair wallet survives between editions.
    var fairState: FairState? = FairState()
    struct FairResidentTrip: Codable, Sendable {
        enum Phase: String, Codable, Sendable {
            case outbound, toStall, visiting, toRide, waitingForRide, riding, fromRide, fromStall, returning
        }
        let day: Int
        let adultID: ID
        var childIDs: [ID]
        let homeID: ID
        let outwardPoints: [GridPoint]
        var stallPoints: [GridPoint]? = nil
        var rideAttraction: FairWalkAttraction? = nil
        var ridePoints: [GridPoint]? = nil
        var rideStartMinute: Int? = nil
        var rideEndMinute: Int? = nil
        var staffSide: FairFoodStallSide? = nil
        let returnMinute: Int
        var phase: Phase
        // Retains the route's site for delayed trips after fair week.
        var movementBoundarySite: FairSite? = nil
    }
    // Optional for saves from before resident fair journeys.
    var fairResidentTrips: [FairResidentTrip]? = nil
    // Absent by default and in old saves. This is not a LAN crossing permit.
    var fairResidentMovementBoundary: FairResidentMovementBoundary? = nil
    var queenSpent = 0
    var queenSpentToday = 0
    var queenWood = 0
    var queenIron = 0
    var queenStone = 0
    var queenGoods = 0
    var queenWool: Int? = nil
    var queenIdentifiedGoods: [ProductSalesDay.Amount]? = nil
    var queenNails = 0
    struct QueenMarketTrip: Codable, Sendable {
        enum Phase: String, Codable, Sendable { case planned, outbound, waiting, returning, done }
        var day: Int
        var phase: Phase
        var marketID: ID?
        var position: GridPoint
        var journey: Journey?
        var visited: [ID] = []
        var plannedClose: Int? = nil
        var departureMinute: Int? = nil
        var bridgeRequested = false
        var usesCarriage: Bool? = nil
    }
    // Optional for saves created before queen travel was tracked.
    var queenMarketTrip: QueenMarketTrip? = nil
    struct QueenVisitTrip: Codable, Sendable {
        enum Phase: String, Codable, Sendable { case openingBridge, outbound, visiting, returning, done }
        var day: Int
        var phase: Phase
        var buildingID: ID?
        var position: GridPoint
        var journey: Journey?
        var returnJourney: Journey? = nil
        var duration: Int
        var visitEnd: Int?
        var bridgeRequested = false
        var usesCarriage: Bool? = nil
    }
    var queenVisitTrip: QueenVisitTrip? = nil
    struct QueenCourt: Codable, Sendable {
        var room: CastleRoom
        var nextChange: Int?
        var wasAway: Bool
        var rng: SplitMix64
    }
    var queenCourt: QueenCourt? = nil
    // D-824: temporary positive mood boost expiry (absolute minute). Nil in older saves.
    var queenMoodBoostUntilMinute: Int? = nil
    // A positive step from angry is neutral rather than immediately happy.
    var queenMoodNeutralBoostUntilMinute: Int? = nil
    // D-822: consecutive opportunity days with buyRatio == 0.
    var queenMarketOpportunityStreakNoBuy: Int? = nil
    struct QueenMarketMoodDay: Codable, Sendable {
        var day: Int
        var hadOpportunity: Bool
        var bought: Bool
        var legacy: Bool
    }
    var queenMarketMoodDay: QueenMarketMoodDay? = nil
    var queenMoodPenaltyUntilMinute: Int? = nil
    struct CastleBridge: Codable, Sendable {
        var state: DrawbridgeState = .closed
        var changedAt: Int = 0
        var openUntil: Int? = nil
    }
    var castleBridge = CastleBridge()
    struct JesterState: Codable, Sendable {
        var day: Int
        var cycle: Int
        var room: CastleRoom
        var animation: JesterAnimation
        var attended: Bool
        var goodMood: Bool
    }
    var jesterState: JesterState? = nil
    struct CastleStableState: Codable, Sendable {
        var horseIDs: [ID]
        var keeperID: ID
    }
    // Missing in legacy saves; GameEngine allocates stable IDs without drawing RNG.
    var castleStable: CastleStableState? = nil
    // D-720: cosmetic meadows; added once for existing saves.
    var meadows: [Meadow]? = nil
    // D-820/D-821: permanent station; absent in saves predating its migration.
    var trainStation: TrainStation? = nil
    // Missing in saves made before the bus service was introduced.
    var busService: BusService? = nil
    // D-765–D-770: nil in worlds saved before the hotel was introduced.
    var hotel: VisitorHotelState? = nil
    var remoteHotelBookingReceipts: [RemoteHotelBookingReceipt]? = nil
    var visitorRemoteHotelClaim: VisitorRemoteHotelClaim? = nil
    // D-434: every market trades; one MarketDay per market. `marketDay` is the
    // day selected by `activeMarketDay` (default: the first) for single-market logic.
    var marketDays: [MarketDay]? = nil
    var activeMarketDay: Int? = nil
    // Missing in legacy worlds: do not silently infer or overwrite an inventory.
    var visitorInventory: [VisitorItem]? = nil
    var remoteVisitorDeliveries: [RemoteVisitorDeliveryRecord]? = nil
    var pendingVisitorAcquisitions: [RemoteVisitorAcquisitionRequest]? = nil
    var receivedVisitorDeliveries: [ReceivedVisitorDelivery]? = nil
    var remoteVisitorRejections: [RemoteVisitorRejection]? = nil
    var receivedVisitorRejections: [ReceivedVisitorRejection]? = nil
    var receivedRemoteVisitorDeposits: [ReceivedRemoteVisitorDeposit]? = nil
    var completedRemoteVisitorItemTransfers: [UUID]? = nil
    var pendingRemoteResidentInstructions: [RemoteResidentInstructionRequest]? = nil
    var completedRemoteResidentInstructions: [RemoteResidentInstructionReply]? = nil
    var receivedRemoteResidentInstructions: [ReceivedRemoteResidentInstruction]? = nil
    var receivedDeferredRemoteResidentRewards: [DeferredRemoteResidentReward]? = nil
    var pendingRemoteVillageActions: [RemoteVillageActionRequest]? = nil
    var completedRemoteVillageActions: [RemoteVillageActionReply]? = nil
    var receivedRemoteVillageActions: [ReceivedRemoteVillageAction]? = nil
    var pendingRemoteFairActions: [RemoteFairActionRequest]? = nil
    var completedRemoteFairActions: [RemoteFairActionReply]? = nil
    var pendingRemoteScavengerHuntSearches: [RemoteScavengerHuntSearchRequest]? = nil
    var completedRemoteScavengerHuntSearches: [RemoteScavengerHuntSearchReply]? = nil
    var receivedRemoteScavengerHuntSearches: [ReceivedRemoteScavengerHuntSearch]? = nil
    var pendingRemoteScavengerHuntSearchSettlements: [PendingRemoteScavengerHuntSearchSettlement]? = nil
    var visitorAction: VisitorAction? = nil
    var remoteVisitorBusActions: [RemoteVisitorBusAction]? = nil
    var receivedRemoteVisitorBusCommands: [ReceivedRemoteVisitorBusCommand]? = nil
    var remoteVisitorGatheringTarget: RemoteVisitorGatheringTarget? = nil
    var remoteVisitorCraftingTarget: RemoteVisitorCraftingTarget? = nil
    // D-629: per-save toggle; absent in legacy worlds means disabled.
    var scavengerHuntEnabled: Bool? = nil
    // D-627: exact-save daily hunt, including generated definitions,
    // completion/reward flags and search-object positions. Absent in legacy saves.
    var scavengerHuntState: ScavengerHuntDayState? = nil
    // Earned but unpresented rewards survive daily resets and setting changes.
    var scavengerHuntPendingRewards: [ScavengerHuntPendingReward]? = nil
    // Missing in legacy worlds: no visitor work has yet been tracked.
    var visitorSkillProgress: VisitorSkillProgress? = nil
    // Missing in older worlds: XP uses the D-632/D-634 scale.
    var skillProgressVersion: Int? = nil
    var marketDay: MarketDay? {
        get { marketDays.flatMap { $0.indices.contains(activeMarketDay ?? 0) ? $0[activeMarketDay ?? 0] : nil } }
        set {
            guard let newValue else { marketDays = nil; activeMarketDay = nil; return }
            if var days = marketDays, days.indices.contains(activeMarketDay ?? 0) {
                days[activeMarketDay ?? 0] = newValue; marketDays = days
            } else { marketDays = (marketDays ?? []) + [newValue] }
        }
    }
    var allMarketOffers: [MarketOffer] { (marketDays ?? []).flatMap(\.offers) }
    var firstMarketEligibleDay: Int? = 2 // D-388: initial food is tradable; starts next day.
    var firstMarketBuilt = false
    var firstMarketProject: MarketProject? = nil
    var constructionProject: ConstructionProject? = nil
    var deferredConstructionProject: ConstructionProject? = nil // D-421: paused without cancellation.
    // D-780: additional projects; nil in saves created before parallel construction.
    var additionalConstructionProjects: [ConstructionProject]? = nil
    var allConstructionProjects: [ConstructionProject] {
        [constructionProject, deferredConstructionProject].compactMap { $0 } +
            (additionalConstructionProjects ?? [])
    }

    func constructionProject(id: ID) -> ConstructionProject? {
        allConstructionProjects.first { $0.building.id == id }
    }

    mutating func addConstructionProject(_ project: ConstructionProject) -> Bool {
        guard constructionProject(id: project.building.id) == nil,
              firstMarketProject?.building.id != project.building.id else { return false }
        if constructionProject == nil {
            constructionProject = project
        } else {
            additionalConstructionProjects = (additionalConstructionProjects ?? []) + [project]
        }
        return true
    }

    mutating func updateConstructionProject(_ project: ConstructionProject) -> Bool {
        if constructionProject?.building.id == project.building.id {
            constructionProject = project
        } else if deferredConstructionProject?.building.id == project.building.id {
            deferredConstructionProject = project
        } else if let i = additionalConstructionProjects?.firstIndex(where: { $0.building.id == project.building.id }) {
            additionalConstructionProjects?[i] = project
        } else {
            return false
        }
        return true
    }

    mutating func removeConstructionProject(id: ID) {
        if constructionProject?.building.id == id {
            if let deferred = deferredConstructionProject {
                constructionProject = deferred
                deferredConstructionProject = nil
            } else if var projects = additionalConstructionProjects, !projects.isEmpty {
                constructionProject = projects.removeFirst()
                additionalConstructionProjects = projects
            } else {
                constructionProject = nil
            }
        } else if deferredConstructionProject?.building.id == id {
            deferredConstructionProject = nil
        } else {
            additionalConstructionProjects?.removeAll { $0.building.id == id }
        }
    }
    var workplaceDemandStreaks: [WorkplaceDemandStreak]? = nil // D-449; nil in older saves means no streak.
    var restaurantConstructionPlan: RestaurantConstructionPlan? = nil
    var blockedWorkplaceChoices: [BlockedWorkplaceChoice]? = nil
    var blockedWorkplaceChoicesDay: Int? = nil // D-449; nil in older saves means no streak.
    // Missing records in older saves are unknown, not zero sales.
    var productSalesToday: ProductSalesDay? = nil
    var productSalesYesterday: ProductSalesDay? = nil
    var productStockYesterday: ProductStockDay? = nil
    var queenBricks = 0
    var queenFences = 0
    var queenGrindingStones = 0
    var queenTools: [ToolKind] = []
    var mainLevel = Balance.starterLevel
    var simulationError: String? = nil
    /// A simulation failure that requires intervention before advancing further.
    public var failure: String? { simulationError }
    var events: [GameEventView] = []
    var newEvents: [GameEventView] = []
    // Missing in saves written before the newspaper was introduced.
    var newspaperIssue: NewspaperIssue? = nil
    var gameOver = false

    /// Language chosen when the world was created (D-426); nil in old saves means English.
    var language: NameLanguage? = nil

    public init(seed: UInt64, language: NameLanguage = .english, start: GameStartConfiguration = .standard) {
        Balance.debugCollapseAfterDays = start.startCollapseAfterDays
        var random = SplitMix64(seed: seed)
        // All initial names are drawn without replacement across entity types (D-58/D-219).
        var names = PersonNames.female + PersonNames.male.filter { !PersonNames.female.contains($0) }
        var usedBuildingNames = Set<String>()
        func name(sex: Sex? = nil) -> String {
            let eligible = names.indices.filter { index in
                guard !usedBuildingNames.contains(names[index].lowercased()) else { return false }
                return sex.map { PersonNames.names(for: $0).contains(names[index]) } ?? true
            }
            if eligible.isEmpty {
                for candidateSex in sex.map({ [$0] }) ?? [.female, .male] {
                    if let picked = PersonNames.pick(sex: candidateSex, used: usedBuildingNames, rng: &random) {
                        usedBuildingNames.insert(picked.lowercased())
                        return picked
                    }
                }
                preconditionFailure("No unique starter name is available")
            }
            let index = eligible[Int.random(in: eligible.indices, using: &random)]
            let picked = names.remove(at: index)
            usedBuildingNames.insert(picked.lowercased())
            return picked
        }
        var id: ID = 1
        func allocateID() -> ID { defer { id += 1 }; return id }
        func buildingName(_ type: BuildingType) -> String {
            let picked = BuildingNames.pick(type: type, language: language, used: usedBuildingNames, rng: &random) ?? ""
            usedBuildingNames.insert(picked.lowercased())
            return picked
        }
        let villageNames = language == .dutch
            ? ["Oepsdorp", "Koekjesdam", "Suffelgem", "Rareburen", "Knetterveen", "Pannenkoekstad", "Mopperwijk", "Dwaalhuizen"]
            : ["Oopsington", "Wobbleton", "Puddlewick", "Muddleford", "Noodle Hollow", "Bumbleborough", "Sillyshire", "Pickle Vale"]
        let villageName = villageNames[Int.random(in: villageNames.indices, using: &random)]
        usedBuildingNames.insert(villageName.lowercased())
        let queenName = name(sex: .female)
        let main = Building(id: allocateID(), name: buildingName(.main), type: .main, position: StarterLayout.main)
        let positions = [StarterLayout.school, StarterLayout.woodOffice, StarterLayout.ironOffice,
                         StarterLayout.stoneOffice, StarterLayout.huntingOffice]
        var objectOccupied = StarterLayout.starterRoads.union(StarterLayout.starterSquareCells)
            .union(StarterLayout.starterFootpaths).union(StarterLayout.waterCells)
            .union(StarterLayout.castleBuffer(around: main.position))
            .union([main.position, StarterLayout.coop] + StarterLayout.houses + positions)
        guard let stationSite = TrainStationLayout.site(
            squareCells: StarterLayout.starterSquareCells,
            roads: StarterLayout.starterRoads,
            occupied: objectOccupied
        ) else {
            preconditionFailure("Starter village has no safe train-station site")
        }
        objectOccupied.formUnion(stationSite.roadExtension)
        objectOccupied.insert(stationSite.position)
        let additionalHousePositions = StarterLayout.buildingPositions(
            roads: StarterLayout.starterRoads.union(stationSite.roadExtension),
            occupied: objectOccupied
        )
        let extraHouseCount = max(2, start.startHouses) - StarterLayout.houses.count
        let housePositions = StarterLayout.houses + Array(additionalHousePositions.prefix(extraHouseCount))
        let invalidStarterHousing = additionalHousePositions.count < extraHouseCount
        let missingExtraOccupations = extraHouseCount > 0 && start.extraHouseRandomOccupations.isEmpty
        objectOccupied.formUnion(housePositions)
        var houses: [House] = []
        for position in housePositions {
            var house = House(id: allocateID(), name: buildingName(.house), position: position,
                  food: 0,
                  budget: start.startHouseBudget ?? (Balance.starterCoinsPerAdult * Balance.starterHouseCapacity),
                  occupiedSince: 0)
            house.level = start.startHouseLevel
            house.wood = start.startWoodPerHouse
            house.stone = start.startStonePerHouse
            house.iron = start.startIronPerHouse
            house.goods = start.startGoodsPerHouse
            house.nails = start.startNailsPerHouse
            house.bricks = start.startBricksPerHouse
            house.wool = start.startWoolPerHouse > 0 ? start.startWoolPerHouse : nil
            house.foodProductionToday = 0
            house.foodProductionTrackingDay = 1
            houses.append(house)
        }
        let types: [BuildingType] = [.school, .woodGathererOffice, .ironGathererOffice,
                                     .stoneGathererOffice, .huntingOffice]
        let buildings = types.enumerated().map { index, type in
            var building = Building(id: allocateID(), name: buildingName(type), type: type, position: positions[index])
            building.level = start.startBuildingLevel
            return building
        }
        var trades: [Skill] = [.woodGathering, .ironGathering, .stoneGathering, .hunting]
        trades.shuffle(using: &random) // D-145
        var people: [Person] = []
        for house in houses {
            for sex in [Sex.male, .female] {
                let skill = !trades.isEmpty ? trades.removeLast() :
                    start.extraHouseRandomOccupations.randomElement(using: &random)
                var skills = [SkillLevel(skill: .buildingEfficiency, level: start.startBuildingSkill)]
                if let skill, skill != .buildingEfficiency {
                    skills.append(SkillLevel(skill: skill, level: start.startTradeSkill))
                }
                people.append(Person(id: allocateID(), name: name(sex: sex), sex: sex, kind: .adult,
                                     homeID: house.id, skills: skills))
            }
        }
        for index in houses.indices { // D-429: resident count x daily need x days
            let residents = people.filter { $0.homeID == houses[index].id }
            let defaultFood = residents.reduce(0) { $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay) } * Balance.startFoodDaysPerHouse
            houses[index].food = start.startFoodPerHouse ?? defaultFood
        }
        var ordinal = 0
        var gatherables: [Gatherable] = []
        var treeRNG = FruitTree.initialRNG(seed: seed)
        for kind in [WorkRules.ObjectKind.tree, .wildAnimal, .stone, .iron, .plant] {
            for _ in 0..<max(0, start.startObjectsPerKind) {
                var position: GridPoint
                repeat {
                    position = StarterLayout.resourcePosition(ordinal: ordinal, rng: &random)
                    ordinal += 1
                } while objectOccupied.contains(position)
                objectOccupied.insert(position)
                let tree = kind == .tree ? FruitTree.draw(using: &treeRNG) : nil
                gatherables.append(Gatherable(id: allocateID(), kind: kind, position: position, fruitTree: tree))
            }
        }
        self.seed = seed
        self.skillProgressVersion = 1
        self.language = language
        self.rng = random
        self.fruitTreeRNG = treeRNG
        self.foodWholeItemMigrationVersion = 1
        self.villageName = villageName
        self.queenName = queenName
        self.main = main
        self.houses = houses
        self.buildings = buildings
        self.gatherables = gatherables
        self.resourceOrdinal = ordinal
        self.people = people
        self.visitorInventory = []
        self.productSalesToday = ProductSalesDay(day: 1, amounts: [])
        // D-395: one centrally located starter coop. Use a vacant anchor.
        let coopPosition = StarterLayout.coop
        let coop = Building(id: allocateID(), name: buildingName(.chickenCoop), type: .chickenCoop, position: coopPosition)
        self.buildings.append(coop)
        let occupied = StarterLayout.waterCells.union(StarterLayout.starterSquareCells)
            .union(StarterLayout.starterFootpaths).union([main.position] + houses.map(\.position) +
            self.buildings.map(\.position) + gatherables.map(\.position) + [stationSite.position])
        self.roads = StarterLayout.sorted(StarterLayout.starterRoads.union(stationSite.roadExtension))
        self.squareCells = StarterLayout.sorted(StarterLayout.starterSquareCells)
        self.squareFootpaths = StarterLayout.sorted(StarterLayout.starterFootpaths)
        let marketPositions = StarterLayout.buildingPositions(roads: Set(self.roads), occupied: occupied)
            .filter { max(abs(Double($0.x) - Double(main.position.x)),
                          abs(Double($0.y) - Double(main.position.y))) >= 6 }
        let marketCount = max(0, start.startMarkets)
        if marketCount > 0 {
            guard !marketPositions.isEmpty else {
                preconditionFailure("Starter village has no available market position")
            }
            for i in 0..<min(marketCount, marketPositions.count) {
                let marketPosition = marketPositions[(Int(seed % UInt64(marketPositions.count)) + i) % marketPositions.count]
                var market = Building(id: allocateID(), name: buildingName(.market),
                                       type: .market, position: marketPosition)
                market.level = start.startBuildingLevel
                self.buildings.append(market)
            }
        }
        self.firstMarketBuilt = marketCount > 0
        let farmCount = max(0, start.startFarms)
        if farmCount > 0 {
            let farmOccupied = Set(self.roads).union(self.squareCells).union(self.squareFootpaths ?? []).union(StarterLayout.waterCells).union([main.position]).union(self.houses.map(\.position)).union(self.buildings.map(\.position)).union(self.gatherables.map(\.position))
            let farmPositions = StarterLayout.buildingPositions(roads: Set(self.roads), occupied: farmOccupied)
                .filter { max(abs(Double($0.x) - Double(main.position.x)), abs(Double($0.y) - Double(main.position.y))) >= 6 }
            for i in 0..<min(farmCount, farmPositions.count) {
                let isAnimal: Bool = [.cows, .chickens, .pigs, .goats, .sheep].contains(start.startFarmType)
                var farm = Building(id: allocateID(), name: buildingName(isAnimal ? .farmAnimals : .farmPlants), type: isAnimal ? .farmAnimals : .farmPlants, position: farmPositions[i])
                farm.level = start.startBuildingLevel
                farm.farmType = start.startFarmType
                farm.farmStock = 0
                self.buildings.append(farm)
            }
        }
        var birds: [Chicken] = []
        birds.append(Chicken(id: allocateID(), name: name(sex: .male),
                             kind: .rooster, birthDay: day, birthMinute: minute))
        for _ in 0..<max(0, start.startCoopHens) {
            birds.append(Chicken(id: allocateID(), name: name(sex: .female),
                                 kind: .hen, birthDay: day, birthMinute: minute))
        }
        self.coops = [Coop(buildingID: coop.id, animals: birds)]
        self.cats = houses.map { house in
            Cat(id: allocateID(), name: name(), homeID: house.id, position: house.position)
        }
        self.castleStable = CastleStableState(
            horseIDs: (0..<Balance.stableHorseCount).map { _ in allocateID() },
            keeperID: allocateID())
        self.trainStation = TrainStation(
            id: allocateID(),
            position: stationSite.position,
            appearance: houses.first?.appearance
                ?? BuildingAppearance(wallColorHex: "#c9a27a", roofColorHex: "#8b3a2f", layoutIndex: 0)
        )
        var productRNG = random
        let products = FairFoodProduct.allCases
        self.fairState?.stallProducts.west = products[Int.random(in: products.indices, using: &productRNG)]
        self.fairState?.stallProducts.east = products[Int.random(in: products.indices, using: &productRNG)]
        self.rng = random
        self.nextID = id
        if var laidOut = RoadWideningMigration.prepare(
            self, expandedRoads: Set(self.roads), reserved: [stationSite.position]
        ) {
            laidOut.roadWideningVersion = 2
            self = laidOut
        } else {
            self.simulationError = "Road layout could not create the starter village."
        }
        if invalidStarterHousing {
            self.simulationError = "Not enough road-adjacent space for the configured starter houses."
        } else if missingExtraOccupations {
            self.simulationError = "No occupations are configured for the extra starter residents."
        }
    }

    /// Finds a free road-frontage site for a new house or workplace (D-406).
    /// Construction is responsible for reserving this site before starting work.
    func newBuildingPosition() -> GridPoint? {
        let positions = newBuildingPositions()
        guard !positions.isEmpty else { return nil }
        return positions[Int(seed % UInt64(positions.count))]
    }

    func newBuildingPositions() -> [GridPoint] {
        var occupied = StarterLayout.waterCells.union([main.position] + houses.map(\.position) + buildings.map(\.position) + gatherables.map(\.position))
        occupied.formUnion(squareCells)
        occupied.formUnion(squareFootpaths ?? [])
        if let service = busService { occupied.formUnion(service.stationFootprint) }
        if let trainStation { occupied.insert(trainStation.position) }
        if let hotel { occupied.insert(hotel.position) }
        if let project = firstMarketProject { occupied.insert(project.building.position) }
        for project in allConstructionProjects where project.isNew { occupied.insert(project.building.position) }
        occupied.formUnion(fairSiteClearance)
        for building in buildings where building.type == .restaurant {
            if let terrace = restaurantTerracePosition(for: building, occupied: occupied) {
                occupied.insert(terrace)
            }
        }
        return StarterLayout.buildingPositions(roads: Set(roads), occupied: occupied).filter {
            squareFootpaths == nil ||
                max(abs(Double($0.x) - Double(main.position.x)),
                    abs(Double($0.y) - Double(main.position.y))) >= 6
        }
    }

    /// Reserved/used terrace tile next to a restaurant (D-749).
    func restaurantTerracePosition(for building: Building, occupied: Set<GridPoint>? = nil) -> GridPoint? {
        guard building.type == .restaurant, building.level >= 10 else { return nil }
        var blocked = occupied ?? StarterLayout.waterCells.union([main.position] + houses.map(\.position) + buildings.map(\.position) + gatherables.map(\.position))
        blocked.formUnion(roads)
        blocked.formUnion(squareCells)
        blocked.formUnion(squareFootpaths ?? [])
        if let service = busService { blocked.formUnion(service.stationFootprint) }
        if let trainStation { blocked.insert(trainStation.position) }
        if let hotel { blocked.insert(hotel.position) }
        let deltas = [(0, 1), (1, 0), (-1, 0), (0, -1)]
        let candidates = deltas.map { dx, dy -> GridPoint in
            var p = building.position
            p.x += dx
            p.y += dy
            return p
        }
        return candidates.first(where: { !blocked.contains($0) })
    }

    /// Minutes per remaining route step and the walked fraction of the first step (derived, not saved).
    func routeTimes(_ journey: Journey?) -> (progress: Double, steps: [Double]) {
        guard let journey, journey.next >= 1, journey.next < journey.points.count else { return (0, []) }
        let steps = (journey.next..<journey.points.count).map { index -> Double in
            journeyStepMinutes(journey, at: index - 1)
        }
        let progress = journey.remainingOnEdge > 0 ? min(max(1 - journey.remainingOnEdge / steps[0], 0), 0.999999) : 0
        return (progress, steps)
    }

    func journeyStepMinutes(_ journey: Journey, at index: Int) -> Double {
        if let stepMinutes = journey.stepMinutes,
           stepMinutes.count == max(0, journey.points.count - 1),
           stepMinutes.indices.contains(index),
           stepMinutes[index].isFinite, stepMinutes[index] > 0 {
            return stepMinutes[index]
        }
        return edgeMinutes(from: journey.points[index], to: journey.points[index + 1], pace: journey.pace)
    }

    /// D-392/D-370 time for one grid step at a given pace (minutes per house-width).
    func edgeMinutes(from a: GridPoint, to b: GridPoint,
                     pace: Double = Balance.walkingMinutesPerHouseWidth) -> Double {
        let length = a.x != b.x && a.y != b.y ? sqrt(2.0) : 1.0
        let road = roads.contains(a) && roads.contains(b) ? Balance.roadTravelMultiplier : 1.0
        return length * pace * road
    }

    /// D-595: a new route that continues over (or reverses along) the current
    /// edge of `journey` is a subsequent route, so it uses the current pace.
    /// Converts `minutes` on that edge at the journey's own pace into minutes
    /// at the current pace, preserving the walked fraction of the edge.
    func currentPaceEdgeMinutes(_ minutes: Double, onCurrentEdgeOf journey: Journey) -> Double? {
        guard journey.next >= 1, journey.next < journey.points.count else { return nil }
        let duration = journeyStepMinutes(journey, at: journey.next - 1)
        guard duration.isFinite, duration > 0, minutes.isFinite, minutes >= 0, minutes <= duration else { return nil }
        let current = edgeMinutes(from: journey.points[journey.next - 1], to: journey.points[journey.next])
        return minutes / duration * current
    }

    private func didWorkToday(_ person: Person, at building: Building) -> Bool {
        if person.hasGatheringErrandCredit(at: building.id, on: day) { return true }
        if let gathered = person.afterSchoolGatheringWorked(day: day) { return gathered }
        if person.workedToday || person.schoolAttendedToday == true { return true }
        guard let job = person.job, job.buildingID == building.id, !job.finished,
              minute >= Balance.workStartMinute else { return false }
        if job.kind == .market {
            let hasOffer = (marketDays ?? []).contains { day in
                day.buildingID == building.id && day.offers.contains { $0.sellerID == person.id }
            }
            return hasOffer && person.journey == nil && person.position == building.position
        }
        if job.kind == .teacher || job.kind == .student {
            guard person.journey == nil, person.position == building.position else { return false }
            let teacher: Person?
            if job.kind == .teacher {
                teacher = person
            } else {
                teacher = people.first { candidate in
                    candidate.job?.kind == .teacher && candidate.job?.buildingID == building.id &&
                        candidate.job?.pupils.contains(person.id) == true &&
                        candidate.journey == nil && candidate.position == building.position
                }
            }
            guard let teacher else { return false }
            return teacher.job?.pupils.contains { pupilID in
                people.contains { pupil in
                    pupil.id == pupilID && !pupil.isDead &&
                        pupil.job?.kind == .student && pupil.journey == nil &&
                        pupil.position == building.position
                }
            } == true
        }
        guard [.farm, .craftWood, .craftIron, .craftStone, .builder].contains(job.kind) else { return false }
        return person.journey == nil && person.position == building.position
    }

    /// Derived animal positions and walking data (D-428); animals never use the road bonus.
    func animalViews() -> [AnimalView] {
        func timing(_ journey: AnimalJourney?, speed: Double) -> (route: [GridPoint], progress: Double, steps: [Double]) {
            guard let journey, journey.next >= 1, journey.next < journey.points.count else { return ([], 0, []) }
            let points = Array(journey.points[(journey.next - 1)...])
            let steps = zip(points, points.dropFirst()).enumerated().map { index, pair -> Double in
                let (a, b) = pair
                let edge = journey.next - 1 + index
                if let saved = journey.stepMinutes, saved.count == journey.points.count - 1,
                   saved[edge].isFinite, saved[edge] > 0 { return saved[edge] }
                return (a.x != b.x && a.y != b.y ? 2.0.squareRoot() : 1.0) * journey.pace * speed
            }
            var count = steps.count
            if let boundary = fairResidentMovementBoundary, boundary.stopsAnimals {
                for index in steps.indices {
                    let remaining = index == 0 ? journey.remaining : 0
                    if boundary.stopsAnimal(from: points[index], to: points[index + 1],
                                            remaining: remaining, duration: steps[index]) {
                        count = index
                        break
                    }
                }
            }
            guard count > 0 else { return ([], 0, []) }
            let progress = journey.remaining > 0 ? min(max(1 - journey.remaining / steps[0], 0), 0.999999) : 0
            return (Array(points.prefix(count + 1)), progress, Array(steps.prefix(count)))
        }
        var views: [AnimalView] = []
        for cat in cats.sorted(by: { $0.id < $1.id }) {
            let t = timing(cat.journey, speed: 1)
            views.append(AnimalView(id: cat.id, name: cat.name, kind: .cat, position: cat.position, route: t.route, routeProgress: t.progress, routeStepMinutes: t.steps, homeID: cat.homeID))
        }
        for mouse in mice.sorted(by: { $0.id < $1.id }) {
            let t = timing(mouse.journey, speed: Balance.mouseSpeedFactor)
            views.append(AnimalView(id: mouse.id, name: nil, kind: .mouse, position: mouse.position, route: t.route, routeProgress: t.progress, routeStepMinutes: t.steps))
        }
        for coop in coops {
            for bird in coop.animals.sorted(by: { $0.id < $1.id }) {
                guard let group = coop.foragingGroups?.first(where: { $0.animalIDs.contains(bird.id) }) else { continue }
                let members = coop.animals.filter { group.animalIDs.contains($0.id) }.sorted { $0.id < $1.id }
                let roosters = members.filter { $0.kind == .rooster }
                let hens = members.filter { $0.kind == .hen }
                let chicks = members.filter { $0.kind == .chick }
                let leader: ID?
                if let saved = group.leaderID, group.animalIDs.contains(saved) {
                    leader = saved
                } else if let rooster = roosters.first {
                    leader = rooster.id
                } else if !hens.isEmpty {
                    let groupKey = UInt64(bitPattern: group.animalIDs.min() ?? coop.buildingID)
                    leader = hens[Int((seed ^ groupKey) % UInt64(hens.count))].id
                } else {
                    leader = chicks.first?.id
                }
                let kind: AnimalKind = bird.kind == .rooster ? .rooster : (bird.kind == .hen ? .hen : .chick)
                var route: [GridPoint] = [], progress = 0.0, steps: [Double] = []
                if group.nestJourney != nil {
                    let journey = timing(group.nestJourney, speed: 1)
                    route = journey.route; progress = journey.progress; steps = journey.steps
                } else if let from = group.movedFrom, let at = group.movedAtMinute, from != group.position {
                    // D-428 display only; D-595 slows the walk of a move made under the current rules.
                    let step = (from.x != group.position.x && from.y != group.position.y ? 2.0.squareRoot() : 1.0) *
                        (group.movedPace ?? Balance.legacyWalkingMinutesPerHouseWidth)
                    let elapsed = Double(minute - at)
                    if elapsed >= 0 && elapsed < step {
                        route = [from, group.position]; steps = [step]
                        progress = min(elapsed / step, 0.999999)
                    }
                }
                views.append(AnimalView(id: bird.id, name: bird.name, kind: kind, position: route.first ?? group.position, route: route, routeProgress: progress, routeStepMinutes: steps, chickenGroupLeaderID: leader))
            }
        }
        return views
    }

    var livingResidentCount: Int { people.filter { !$0.isDead }.count }

    func fairEditionStartDay(for candidateDay: Int) -> Int? {
        guard let start = WorldCalendar.fairEditionStartDay(day: candidateDay) else { return nil }
        if let decision = fairState?.decision(for: start), !decision.held { return nil }
        return start
    }

    var fairEditionStartDay: Int? { fairEditionStartDay(for: day) }
    var isFairWeek: Bool { fairEditionStartDay != nil }
    var isFairOpen: Bool { isFairWeek && minute >= Balance.fairOpenMinute && minute < Balance.fairCloseMinute }

    var daysUntilNextFairEdition: Int? {
        guard day > 0, var offset = WorldCalendar.daysUntilFair(day: day) else { return nil }
        while true {
            let (candidateDay, overflow) = day.addingReportingOverflow(offset)
            guard !overflow, let start = WorldCalendar.fairEditionStartDay(day: candidateDay) else { return nil }
            if fairState?.decision(for: start)?.held == false {
                let (next, nextOverflow) = offset.addingReportingOverflow(Balance.daysPerSeason * 4)
                guard !nextOverflow else { return nil }
                offset = next
                continue
            }
            return offset
        }
    }

    // TODO(design): D-932 occupancy uses saved grid positions, not interpolated route progress; confirm this meaning.
    func currentFairSiteVisitorCount(site: FairSite) -> Int {
        guard let cells = site.cells else { return 0 }
        return people.filter { person in
            guard !person.isDead, let position = person.position else { return false }
            return cells.contains(position)
        }.count
    }

    mutating func updateFairSecondStallOpening(site: FairSite) {
        // D-932: latch only during public fair hours; day equality resets it next day.
        guard isFairOpen, currentFairSiteVisitorCount(site: site) > Balance.fairSecondStallVisitorThreshold,
              fairState?.secondStallOpenedDay != day else { return }
        fairState?.openSecondStall(day: day)
    }

    func isFairStallOpen(_ side: FairFoodStallSide) -> Bool {
        guard isFairOpen, case .reserved = GameEngine(projecting: self).fairSiteAvailability() else { return false }
        return side == .west || fairState?.secondStallOpenedDay == day
    }

    func riskInfluence(for house: House) -> RiskInfluenceView {
        let step = QueenStrictness.allCases.firstIndex(of: strictness) ?? 0
        let scale = Double(Balance.riskWeightScale)
        let general = Double(Balance.riskGeneralWeights[step]) / scale
        let household = Double(Balance.riskHouseholdWeights[step]) / scale
        let queen = 1 - general - household
        let maximum = Double(Balance.riskMaximum)
        let villageLevel = Double(min(max(generalRiskLevel ?? 0, 0), Balance.riskMaximum))
        let householdLevel = Double(min(max(house.riskLevel ?? 0, 0), Balance.riskMaximum))
        let x = villageLevel / maximum
        let y = householdLevel / maximum
        let increase = Balance.queenInfluencePerRiskStep * maximum
        let villageAtVillageMaximum = (1 - queen - increase) * Balance.villageShareAtVillageMaximum
        let villageAtHouseholdMaximum = (1 - queen - increase) * Balance.villageShareAtHouseholdMaximum
        let villageAtBothMaximum = (1 - queen - 2 * increase) * general / (general + household)
        let baseVillageShare = (1 - x) * (1 - y) * general
            + x * (1 - y) * villageAtVillageMaximum
            + (1 - x) * y * villageAtHouseholdMaximum
            + x * y * villageAtBothMaximum
        let queenShare = queen + Balance.queenInfluencePerRiskStep * (villageLevel + householdLevel)
        let shift = hasOutgrownWorkMood(houseID: house.id)
            ? min(baseVillageShare, Balance.moodHouseholdInfluenceShift) : 0
        let villageShare = baseVillageShare - shift
        return RiskInfluenceView(village: villageShare, household: 1 - queenShare - villageShare, queen: queenShare)
    }

    func effectiveRisk(for house: House) -> Double {
        let step = QueenStrictness.allCases.firstIndex(of: strictness) ?? 0
        let weighted = (generalRiskLevel ?? 0) * Balance.riskGeneralWeights[step] +
            (house.riskLevel ?? 0) * Balance.riskHouseholdWeights[step]
        return Double(weighted) / Double(Balance.riskWeightScale)
    }

    func riskEffect(for house: House) -> Double {
        let risk = effectiveRisk(for: house)
        return risk * risk * risk / (Balance.riskEffectReference * Balance.riskEffectReference)
    }

    private func isPlayingAtSchool(_ person: Person, school: Building) -> Bool {
        !person.isDead && person.kind == .child && person.schoolAttendedToday == true &&
            minute >= Balance.schoolEndMinute && minute < Balance.dinnerMinute &&
            person.job?.kind == .student && person.job?.buildingID == school.id &&
            person.job?.finished == false && person.position == school.position && person.journey == nil
    }

    func workerView(_ person: Person, weather: Weather, deathTime: ResidentDeathTime? = nil) -> WorkerView {
        let home = houses.first { $0.id == person.homeID }
        let feastStall = !person.isDead && feastDayState?.day == day
            ? feastDayState?.stalls.first { $0.sellerID == person.id }
            : nil
        let feastStallPosition: GridPoint? = feastStall.map { stall in
            switch stall.location {
            case .square(let point), .street(let point): point
            }
        }
        let age: Int? = person.kind == .child ? person.skills.map(\.level).max() ?? 0 : nil
        let activity: WorkerActivity
        if person.isDead {
            activity = .dead
        } else if person.divineSleeping == true && person.position == nil && person.journey == nil {
            activity = .sleeping
        } else if feastStall != nil {
            activity = .trading
        } else if person.journey?.purpose == .shopping || (person.shoppedToday && person.journey?.purpose == .home) {
            activity = .buyingFood
        } else if let school = buildings.first(where: { $0.id == person.job?.buildingID && $0.type == .school }),
                  isPlayingAtSchool(person, school: school) {
            activity = .playing
        } else if person.job?.finished == false, let kind = person.job?.kind {
            activity = kind.activity
        } else {
            activity = .idle
        }
        let workplace = buildings.first { $0.id == person.job?.buildingID }
        let isInsideWorkplace = feastStall == nil && person.journey == nil && person.position != nil &&
            person.position == workplace?.position &&
            ![BuildingType.farmPlants, .farmAnimals, .market].contains(where: { $0 == workplace?.type })
        let isOnBus = person.residentBusTrip?.phase == .riding
        let diningRestaurant = (restaurantDinners ?? []).first { dinner in
            !person.isDead && dinner.day == day && dinner.endsMinute > minute && dinner.personIDs.contains(person.id) &&
                person.journey == nil && person.residentBusTrip == nil &&
                buildings.contains { $0.id == dinner.restaurantID && $0.type == .restaurant &&
                    $0.position == person.position }
        }?.restaurantID
        let isOutdoors = (person.position != nil || feastStallPosition != nil) && !person.isDead && !isInsideWorkplace &&
            diningRestaurant == nil && !isOnBus
        // A malformed saved route must not be extrapolated or sliced as if it
        // were a verified resident path when a boundary can stop entry.
        let invalidBoundaryJourney = !person.isDead &&
            (fairResidentMovementBoundary?.hasResidentFootprint == true ||
             fairResidentMovementBoundary?.stopsNewEntry == true) &&
            (person.journey.map { journey in
                !fairResidentMovementBoundary!.validResidentJourney(journey, in: self) ||
                    person.position != journey.points[journey.next - 1]
            } ?? false)
        let routeTiming = person.isDead || invalidBoundaryJourney
            ? (progress: 0.0, steps: [Double]()) : routeTimes(person.journey)
        let homeID: ID? = person.isDead ? nil : home?.id
        let destination: GridPoint? = person.isDead ? nil : person.journey?.points.last
        let route: [GridPoint]
        if person.isDead || invalidBoundaryJourney {
            route = []
        } else if let journey = person.journey {
            route = Array(journey.points[max(0, journey.next - 1)...])
        } else {
            route = []
        }
        let insideBuildingID: ID? = isOutdoors || isOnBus ? nil :
            (diningRestaurant ?? (isInsideWorkplace ? workplace?.id : homeID))
        let now = (day - 1) * Balance.minutesPerDay + minute
        let boundaryDelay = !person.isDead && (person.journey.map {
            fairResidentMovementBoundary?.preventsInterpolation($0, in: self) == true
        } ?? false)
        // A fair journey advances as one group: a slip by any living member
        // pauses every member, not only the person whose timer is active.
        let groupSlipDelay = !person.isDead && person.journey?.purpose == .fair &&
            (fairResidentTrips ?? []).contains { trip in
                (trip.adultID == person.id || trip.childIDs.contains(person.id)) &&
                    people.contains { member in
                        !member.isDead &&
                            (member.id == trip.adultID || trip.childIDs.contains(member.id)) &&
                            (member.slipDelayUntil.map { now < $0 } ?? false)
                    }
            }
        let isDelayed = invalidBoundaryJourney || boundaryDelay ||
            (!routeTiming.steps.isEmpty &&
             (groupSlipDelay || (person.slipDelayUntil.map { now < $0 } ?? false)))
        let activityText = person.isDead ? "Died" : (activity == .idle ? "Idle" : activity.rawValue)
        let highestSkillLevel = person.skills.map(\.level).max() ?? 0
        let earnedToday = dailyDataDay == day ? person.earnedToday : nil
        let productionToday = dailyDataDay == day ? person.productionToday : nil
        let workplaceID: ID? = person.isDead || feastStall != nil ? nil : workplace?.id
        let workplaceName: String? = person.isDead || feastStall != nil ? nil : workplace?.name
        let constructionTargetName: String?
        let craftingProduct: VisitorItemKind?
        if !person.isDead, feastStall == nil, let job = person.job, !job.finished {
            if job.kind == .builder, let targetID = job.buildingID {
                constructionTargetName = houses.first(where: { $0.id == targetID })?.name ??
                    buildings.first(where: { $0.id == targetID })?.name ??
                    constructionProject(id: targetID)?.building.name
            } else {
                constructionTargetName = nil
            }
            if [.craftWood, .craftIron, .craftStone].contains(job.kind) {
                let raw = job.productFarmItem?.rawValue ?? job.productTool?.rawValue ?? job.product?.rawValue
                craftingProduct = raw.flatMap(VisitorItemKind.init(rawValue:))
            } else {
                craftingProduct = nil
            }
        } else {
            constructionTargetName = nil
            craftingProduct = nil
        }
        let studyTarget: Skill? = person.job?.kind == .student ? person.job?.studySkill : nil
        let currentPosition: GridPoint? = isOutdoors ? (feastStallPosition ?? person.position) : nil
        let umbrella = isOutdoors && (weather == .rain || weather == .storm)
        let tanned = isOutdoors && weather == .heatwave
        let dinnerLocation: DinnerLocation?
        if !person.isDead, person.journey == nil, person.position == nil,
           minute >= Balance.dinnerMinute, minute < Balance.dinnerEndMinute,
           let dinner = home?.dinner, dinner.day == day,
           dinner.servedPersonIDs.contains(person.id) {
            dinnerLocation = dinner.location
        } else {
            dinnerLocation = nil
        }
        let (souvenirDuration, souvenirDurationOverflow) =
            Balance.fairSouvenirCarryDays.multipliedReportingOverflow(by: Balance.minutesPerDay)
        let fairSouvenir = !person.isDead && !souvenirDurationOverflow && souvenirDuration > 0
            ? person.fairSouvenirs?.last(where: {
                $0.purchasedAtMinute >= 0 && $0.purchasedAtMinute <= now &&
                    now - $0.purchasedAtMinute < souvenirDuration
            })?.kind : nil
        return WorkerView(
            id: person.id, name: person.name, sex: person.sex, kind: person.kind,
            age: age, isDead: person.isDead, activity: activity,
            activityText: activityText, skills: person.skills,
            homeID: homeID, homeName: person.isDead ? nil : home?.name,
            workplaceID: workplaceID, workplaceName: workplaceName,
            studyingSkill: studyTarget, earnedYesterday: person.earnedYesterday,
            position: currentPosition, destination: destination, route: route,
            insideBuildingID: insideBuildingID, isRidingBus: isOnBus, knownObjectCount: person.knownObjects.count,
            hasUmbrella: umbrella, isTanned: tanned,
            routeProgress: routeTiming.progress, routeStepMinutes: routeTiming.steps,
            isRouteDelayed: isDelayed, highestSkillLevel: highestSkillLevel,
            earnedToday: earnedToday, productionToday: productionToday,
            dinnerLocation: dinnerLocation,
            isPregnant: !person.isDead && person.pregnancyDueDay != nil,
            conversationLanguage: activeImmigrantLanguage(person.immigrantLanguage,
                                                           arrivalDay: person.immigrationDay),
            deathTime: person.isDead ? deathTime : nil,
            skillProgressStorage: person.skillProgressViews,
            mood: resolvedMood(for: person),
            knownParentIDs: knownParentIDs(of: person).isEmpty ? nil : knownParentIDs(of: person).sorted(),
            knownSiblingID: person.immigrantSibling?.siblingID,
            knownFamilyHomeID: person.birthHomeID ?? person.immigrantSibling?.familyHomeID,
            knownAdoptiveHomeID: person.adoptiveHomeID,
            fairSouvenir: fairSouvenir, constructionTargetName: constructionTargetName,
            craftingProduct: craftingProduct)
    }

    func activeImmigrantLanguage(_ language: String?, arrivalDay: Int?) -> String? {
        guard let language, let arrivalDay, day >= arrivalDay,
              day - arrivalDay < Balance.immigrantLanguageDays else { return nil }
        return language
    }

    /// Arrays are stable: workers and houses by name then ID; buildings by ID.
    /// `newEvents` contains events produced by the most recent advance call.
    public func snapshot() -> WorldSnapshot {
        let conditions = WorldCalendar.conditions(seed: seed, day: day, minute: minute)
        let season = WorldCalendar.season(day: day)
        let appearance = BuildingAppearance(wallColorHex: "#c9a27a", roofColorHex: "#8b3a2f", layoutIndex: 0)
        func aggregateProduction(_ entries: [[ResourceAmount]]) -> [ResourceAmount] {
            ResourceKind.allCases.compactMap { kind in
                let amount = entries.flatMap { $0 }.filter { $0.resource == kind }.reduce(0) { $0 + $1.amount }
                return amount == 0 ? nil : ResourceAmount(resource: kind, amount: amount)
            }
        }
        let houseViews: [HouseView] = houses.map { house -> HouseView in
            let residents: [Person] = people.filter { !$0.isDead && $0.homeID == house.id }.sorted { $0.id < $1.id }
            let residentIDs: [ID] = residents.map { $0.id }
            let residentNames: [String] = residents.map { $0.name }
            let adultCount = residents.filter { $0.kind == WorkerKind.adult }.count
            let starving = residents.contains { $0.missedMeals > 0 }
            let inventory = [ResourceAmount(resource: .food, amount: house.food),
                             ResourceAmount(resource: .wood, amount: house.wood),
                             ResourceAmount(resource: .iron, amount: house.iron),
                             ResourceAmount(resource: .stone, amount: house.stone),
                             ResourceAmount(resource: .luxury, amount: house.goods + house.nails + house.bricks + house.tools.count + (house.farmItems?.count ?? 0))]
            var view = HouseView(id: house.id, name: house.name, level: house.level,
                capacity: Balance.houseCapacity(level: house.level), residentIDs: residentIDs,
                residentNames: residentNames, householdBudget: house.budget,
                inventory: inventory, taxPerDay: adultCount * Balance.starterHousingTaxPerAdult,
                isStarving: starving, riskLevel: house.riskLevel ?? 0, effectiveRisk: effectiveRisk(for: house), position: house.position, appearance: house.appearance ?? appearance,
                birthConsideration: birthConsideration(for: house))
            view.immigrantLanguage = activeImmigrantLanguage(house.immigrantLanguage,
                                                              arrivalDay: house.immigrationDay)
            view.missingVisitorItemKinds = house.missingVisitorItemKinds
            view.visitorHouseStock = house.visitorStock
            view.riskInfluence = riskInfluence(for: house)
            return view
        }.sorted { $0.name == $1.name ? $0.id < $1.id : $0.name < $1.name }
        var deathTimes: [ID: ResidentDeathTime] = [:]
        for event in events where event.kind == .villagerDeath {
            guard let id = event.facts.first(where: { $0.key == "subject" })?.entityID,
                  deathTimes[id] == nil else { continue }
            deathTimes[id] = ResidentDeathTime(day: event.day, minuteOfDay: event.minuteOfDay)
        }
        var workerViews: [WorkerView] = []
        for person in people {
            workerViews.append(workerView(person, weather: conditions.weather, deathTime: deathTimes[person.id]))
        }
        workerViews.sort { $0.name == $1.name ? $0.id < $1.id : $0.name < $1.name }
        let houseViewsWithDailyData: [HouseView] = houseViews.map { house -> HouseView in
            var view = house
            let catsForHouse = cats.filter { $0.homeID == house.id }.sorted { $0.id < $1.id }
            view.catNames = catsForHouse.map(\.name)
            view.catCount = catsForHouse.count
            if let since = houses.first(where: { $0.id == house.id })?.occupiedSince {
                view.occupiedDays = house.residentIDs.isEmpty ? nil : max(0, ((day - 1) * Balance.minutesPerDay + minute - since) / Balance.minutesPerDay)
            }
            if let since = houses.first(where: { $0.id == house.id })?.vacantSince {
                view.emptyDays = house.residentIDs.isEmpty ? max(0, ((day - 1) * Balance.minutesPerDay + minute - since) / Balance.minutesPerDay) : nil
            }
            if dailyDataDay == day {
                let residents = people.filter { !$0.isDead && $0.homeID == house.id && $0.kind == .adult }
                if residents.allSatisfy({ $0.productionToday != nil }) {
                    view.collectedToday = aggregateProduction(residents.compactMap(\.productionToday))
                }
            }
            return view
        }
        let buildingViews = buildings.sorted { $0.id < $1.id }.map { building in
            let assigned = people.filter { !$0.isDead && $0.job?.buildingID == building.id && $0.job?.finished == false && $0.job?.kind != .student }.map(\.id)
            let currentWorkers = people.filter { !$0.isDead && $0.job?.buildingID == building.id }
            let hasWorkedToday: Bool? = dailyDataDay == day
                ? (workStateDay == day && ((building.type == .farmPlants || building.type == .farmAnimals)
                    ? building.farmWorkedDay == day
                    : (building.type == .market && building.marketWorkedDay == day) ||
                        currentWorkers.contains { didWorkToday($0, at: building) } ||
                        people.contains {
                            !$0.isDead && $0.hasGatheringErrandCredit(at: building.id, on: day)
                        }))
                : nil
            let isFarm = building.type == .farmPlants || building.type == .farmAnimals
            let production: [ResourceAmount]? = dailyDataDay != day ? nil : isFarm
                ? (building.farmProductionDay == day && (building.farmProductionAmount ?? 0) > 0
                    ? [ResourceAmount(resource: .food, amount: building.farmProductionAmount ?? 0)] : [])
                : (currentWorkers.allSatisfy({ $0.productionToday != nil })
                    ? aggregateProduction(currentWorkers.compactMap(\.productionToday)) : nil)
            return BuildingView(id: building.id, name: building.name, type: building.type, level: building.level,
                status: constructionProject(id: building.id) != nil ? .upgrading : (assigned.isEmpty ? .idle : .active), assignedWorkerIDs: assigned, workerCapacity: Balance.workerCapacity(level: building.level),
                upgradeProgress: nil, upgradeTargetLevel: nil, position: building.position, appearance: building.appearance ?? BuildingAppearance(wallColorHex: appearance.wallColorHex, roofColorHex: building.type == .market ? nil : appearance.roofColorHex, layoutIndex: appearance.layoutIndex),
                consecutiveIdleDays: building.consecutiveIdleDays,
                consecutiveActiveDays: building.consecutiveActiveDays,
                hasWorkedToday: hasWorkedToday, producedToday: production,
                farmType: building.farmType,
                farmStock: building.farmType == nil ? nil : (building.farmStock ?? 0),
                farmFoodInventory: building.farmType == nil ? nil :
                    (building.farmFoodInventory ?? FoodInventory(amounts: (building.farmStock ?? 0) > 0
                        ? [FoodAmount(kind: building.farmType?.foodKind ?? .bread, quantity: building.farmStock ?? 0)] : [])))
        }
        let seasonView = SeasonView(season: season, dayInSeason: WorldCalendar.dayInSeason(day: day),
            weather: conditions.weather, temperatureCelsius: conditions.temperature, slipChance: conditions.slipChance,
            hasSnowCover: season == .winter, isPondFrozen: season == .winter,
            hasFallenLeaves: season == .autumn, hasBirdNests: season == .spring,
            hasPondSwimmers: season == .summer, babyAnimalBoost: season == .spring)
        let trip = queenMarketTrip.flatMap { $0.day == day ? $0 : nil }
        let visit = queenVisitTrip.flatMap { $0.day == day ? $0 : nil }
        let visiting = visit?.phase == .visiting
        let visitOutdoors = visit?.phase == .outbound || visit?.phase == .returning
        let queenMarket = trip?.phase == .waiting ? buildings.first { $0.id == trip?.marketID } : nil
        let queenJourney = visitOutdoors ? visit?.journey : trip?.journey
        let queenPosition = visitOutdoors ? visit?.position : trip?.position
        let outbound = visit?.phase == .outbound || (!visitOutdoors && trip?.phase == .outbound)
        let returning = visit?.phase == .returning || (!visitOutdoors && trip?.phase == .returning)
        var queenRoutePoints = queenJourney.map { Array($0.points[max(0, $0.next - 1)...]) }
        var queenRouteTiming = routeTimes(queenJourney)
        if outbound && queenPosition == main.position && queenJourney?.remainingOnEdge == 0 && castleBridge.state != .open {
            queenRoutePoints = queenPosition.map { [$0] }
            queenRouteTiming = (0, [])
        } else if returning && castleBridge.state != .open,
                  let points = queenRoutePoints, points.last == main.position {
            queenRoutePoints = Array(points.dropLast())
            queenRouteTiming.steps = Array(queenRouteTiming.steps.prefix(max(0, points.count - 2)))
        }
        let queenOutdoors = visitOutdoors || trip?.phase == .outbound || trip?.phase == .returning
        let queenRoom: CastleRoom = {
            if minute < Balance.queenBreakfastMinute || minute >= Balance.queenBedtimeMinute { return .bedroom }
            if minute < Balance.queenEarliestDepartureMinute ||
                (minute >= Balance.dinnerMinute && minute < Balance.queenDinnerEndMinute) { return .diningHall }
            return queenCourt?.room ?? .throneRoom
        }()
        let activity = queenOutdoors ? "Travelling" : (visiting ? "Visiting" : (queenMarket != nil ? "At market" :
            (minute < Balance.queenBreakfastMinute || minute >= Balance.queenBedtimeMinute ? "Sleeping" :
                ((minute >= Balance.queenBreakfastMinute && minute < Balance.queenEarliestDepartureMinute) ||
                 (minute >= Balance.dinnerMinute && minute < Balance.queenDinnerEndMinute) ? "Eating" : "At home"))))
        let absoluteMinute = (day - 1) * Balance.minutesPerDay + minute
        let bridgeLeft = castleBridge.state == .open ? max(0, (castleBridge.openUntil ?? absoluteMinute) - absoluteMinute) : 0
        let jester: JesterView = {
            guard minute >= Balance.queenBreakfastMinute, minute < Balance.queenBedtimeMinute else {
                return JesterView(room: .staffQuarters, animation: nil, cycleIndex: jesterState?.cycle ?? 0, minutesIntoCycle: 0)
            }
            let elapsed = minute - Balance.queenBreakfastMinute
            let cycleMinutes = Balance.jesterPerformanceMinutes + Balance.jesterRestMinutes
            let phase = elapsed % cycleMinutes
            guard let state = jesterState, state.day == day, state.cycle == elapsed / cycleMinutes else {
                return JesterView(room: .staffQuarters, animation: nil, cycleIndex: elapsed / cycleMinutes, minutesIntoCycle: phase)
            }
            return JesterView(room: phase < Balance.jesterPerformanceMinutes ? state.room : .staffQuarters,
                              animation: phase < Balance.jesterPerformanceMinutes ? state.animation : nil,
                              cycleIndex: state.cycle, minutesIntoCycle: phase)
        }()
        let carriageAway = visit?.usesCarriage == true &&
            [.outbound, .visiting, .returning].contains(visit?.phase) ||
            trip?.usesCarriage == true &&
            [.outbound, .waiting, .returning].contains(trip?.phase)
        let stable = castleStable.map { stableState in
            CastleStableView(
                id: main.id, name: "Castle Stable",
                horses: stableState.horseIDs.enumerated().map { index, horseID in
                    CastleHorseView(id: horseID, homeStall: index + 1,
                        location: carriageAway && index < Balance.carriageHorseCount ? .carriage : .stable)
                },
                keeper: CastleKeeperView(
                    id: stableState.keeperID, name: "Paardenverzorger", role: .horseGroom,
                    location: minute >= Balance.castleHorseKeeperWorkHours.startMinute &&
                        minute < Balance.castleHorseKeeperWorkHours.endMinute ? .stable : .staffBedroom,
                    bedroomRoom: .staffQuarters))
        }
        let carriageJourney: Journey? = {
            if visit?.usesCarriage == true,
               [.outbound, .returning].contains(visit?.phase) { return visit?.journey }
            if trip?.usesCarriage == true,
               [.outbound, .returning].contains(trip?.phase) { return trip?.journey }
            return nil
        }()
        let carriagePosition: GridPoint = {
            if let visit, visit.usesCarriage == true,
               [.outbound, .visiting, .returning].contains(visit.phase) { return visit.position }
            if let trip, trip.usesCarriage == true,
               [.outbound, .waiting, .returning].contains(trip.phase) { return trip.position }
            return main.position
        }()
        let carriageRouteTiming = routeTimes(carriageJourney)
        let queenWalkPosition = queenOutdoors && !carriageAway ? queenPosition : nil
        let castle = CastleView(id: main.id, name: main.name, level: mainLevel, position: main.position, bridge: castleBridge.state, bridgeMinutesLeft: bridgeLeft, queenRoom: queenRoom,
            queenActivityText: activity, queenTargetBuildingID: visiting ? visit?.buildingID : queenMarket?.id,
            rooms: CastleRoom.allCases.map { room in
                let staff: [CastleStaffView]
                switch room {
                case .kitchen: staff = [.init(role: .chef, count: 3)]
                case .staffQuarters: staff = [.init(role: .guardDuty, count: 4), .init(role: .servant, count: 3)]
                case .dungeon: staff = [.init(role: .prisoner, count: 2)]
                default: staff = []
                }
                let chestCount = room == .treasury ? 2 + max(0, queenEarned) / 10_000 : 0
                return CastleRoomView(room: room, staff: staff, chestCount: chestCount)
            },
            jester: jester, stable: stable, appearance: main.appearance ?? appearance,
            queenPosition: queenWalkPosition,
            queenRoute: queenWalkPosition == nil ? nil : queenRoutePoints,
            queenRouteProgress: queenWalkPosition == nil ? nil : queenRouteTiming.progress,
            queenRouteStepMinutes: queenWalkPosition == nil ? nil : queenRouteTiming.steps,
            carriagePosition: carriagePosition,
            carriageRoute: carriageJourney.map { Array($0.points[max(0, $0.next - 1)...]) },
            carriageRouteProgress: carriageJourney == nil ? nil : carriageRouteTiming.progress,
            carriageRouteStepMinutes: carriageJourney == nil ? nil : carriageRouteTiming.steps)
        let visibleScavengerHunt: ScavengerHuntDayState? = {
            guard scavengerHuntEnabled == true,
                  scavengerHuntState?.day == day,
                  !WorldCalendar.isNight(minute: minute) else { return nil }
            return scavengerHuntState
        }()
        let meadowViews = (meadows ?? []).map {
            MeadowView(id: $0.id, name: $0.name, position: $0.position, horseIDs: $0.horseIDs, horseNames: $0.horseNames)
        }
        let restaurantDinnerViews = (restaurantDinners ?? []).filter { $0.day == day && $0.endsMinute > minute }.map {
            RestaurantDinnerView(restaurantID: $0.restaurantID, houseID: $0.houseID,
                                 personIDs: $0.personIDs, terrace: $0.terrace, floor: $0.floor)
        }
        let feastView: FeastDayView? = {
            guard let state = feastDayState, state.day == day,
                  WorldCalendar.isFeastDay(day: day) else { return nil }
            let stalls = state.stalls.sorted { $0.id < $1.id }.map { stall -> FeastStallView in
                let position: GridPoint
                let isStreet: Bool
                switch stall.location {
                case .square(let point): position = point; isStreet = false
                case .street(let point): position = point; isStreet = true
                }
                let restaurantID: ID?
                let isFood: Bool
                switch stall.kind {
                case .goods: restaurantID = nil; isFood = false
                case .food(let id): restaurantID = id; isFood = true
                }
                let offer = stall.offer
                let item = offer.map { value in
                    value.tool?.rawValue ?? value.farmItem?.rawValue ??
                        value.product?.rawValue ?? value.resource.rawValue
                }
                return FeastStallView(id: stall.id, sellerID: stall.sellerID,
                    isFoodStall: isFood, restaurantID: restaurantID, position: position,
                    isStreetLocation: isStreet, item: item, remaining: offer?.remaining ?? 0,
                    price: offer?.price, foodInventory: offer?.foodInventory,
                    unsettledCoins: stall.unsettledCoins)
            }
            let purchases = state.mealPurchases.sorted {
                $0.minute == $1.minute ? $0.id < $1.id : $0.minute < $1.minute
            }.map { purchase in
                FeastMealPurchaseView(id: purchase.id, stallID: purchase.stallID,
                    buyerID: purchase.buyerID,
                    meal: purchase.meal == .breakfast ? .breakfast : .dinner,
                    minute: purchase.minute, price: purchase.price, food: purchase.food)
            }
            return FeastDayView(day: day, ordinaryBusinessesClosed: true,
                busServiceClosed: true, queenAndJesterAttend: true,
                residentsCelebrate: true, jesterMakesResidentsExtraCheerful: true,
                decorationsAndMusicActive: minute >= Balance.sunriseMinute &&
                    minute < Balance.restaurantCloseMinute,
                stalls: stalls, mealPurchases: purchases,
                queenPosition: state.queenPosition, jesterPosition: state.jesterPosition)
        }()
        var result = WorldSnapshot(schemaVersion: 99, villageName: villageName, queenGoodMood: queenGoodMood,
            immigrationEnabled: immigrationNextArrivalDay != nil, generalRiskLevel: generalRiskLevel ?? 0, day: day,
            dayProgress: Double(minute) / Double(Balance.minutesPerDay), isPaused: false, speed: 1,
            season: seasonView, roads: StarterLayout.sorted(Set(roads)), squareCells: StarterLayout.sorted(Set(squareCells)), workers: workerViews, houses: houseViewsWithDailyData, buildings: buildingViews,
            castle: castle, queen: QueenView(name: queenName, mood: resolvedQueenMood(),
                mainBuildingLevel: mainLevel, moneySpentTotal: queenSpent, moneyEarnedTotal: queenEarned,
                spentToday: queenSpentToday, food: queenFood, strictness: strictness, focus: queenFocus ?? .none),
            markets: buildings.filter { $0.type == .market }.sorted { $0.id < $1.id }.map { market in
                // Offers belong to the market day of this building (D-434).
                // D-726: preserve reservations in state, but do not expose
                // ordinary offers or stalls while the market is closed.
                let marketDay = WorldCalendar.ordinaryBusinessesClosedForFeast(day: day)
                    ? nil : (marketDays ?? []).first { $0.buildingID == market.id }
                let visibleOffers = (marketDay?.offers ?? []).filter { offer in
                    !people.contains {
                        $0.id == offer.sellerID && $0.job?.kind == .market &&
                            $0.job?.finished == true && $0.visitorReturningHome == true
                    }
                }
                let presentSeller = visibleOffers.contains { offer in
                    offer.remaining > 0 && (marketDay?.dynamicStalls != true || offer.stall != nil) && people.contains {
                        $0.id == offer.sellerID && !$0.isDead && $0.position == market.position &&
                            $0.journey == nil && $0.residentBusTrip == nil &&
                            $0.job?.kind == .market && $0.job?.buildingID == market.id &&
                            $0.job?.finished == false
                    }
                }
                return MarketView(id: market.id, buildingID: market.id, prices: visibleOffers.map {
                    ItemPrice(item: $0.resource.rawValue, price: $0.price)
                }, workerIDs: visibleOffers.map(\.sellerID),
                    isOpen: presentSeller && minute >= Balance.workStartMinute && minute < (marketDay?.closeMinute ?? 0), unusedDays: market.unusedDays,
                    stalls: (0..<Balance.marketOfferSlots).map { index in
                        let offer = visibleOffers.first { $0.stall == index && $0.remaining > 0 }
                        return MarketStallView(index: index,
                            priorityKind: index < Balance.marketPriorityKinds.count ? Balance.marketPriorityKinds[index] : nil,
                            sellerID: offer?.sellerID, item: offer.map { $0.tool?.rawValue ?? $0.farmItem?.rawValue ?? $0.resource.rawValue },
                            price: offer?.price, foodKind: offer?.foodKind, foodInventory: offer?.foodInventory)
                    })
            }, school: buildings.first { $0.type == .school }.map { school in
                let schoolID = school.id
                let teachers = people.filter { !$0.isDead && $0.job?.kind == .teacher && $0.job?.buildingID == schoolID && $0.job?.finished == false }.map(\.id)
                let pupils = people.filter { !$0.isDead && $0.job?.kind == .student && $0.job?.buildingID == schoolID && $0.job?.finished == false }.map(\.id)
                let playground = people.filter { isPlayingAtSchool($0, school: school) }.map(\.id).sorted()
                return SchoolView(buildingID: schoolID, teacherIDs: teachers, pupilIDs: pupils,
                    isInSession: minute >= Balance.workStartMinute && minute < Balance.schoolEndMinute && !teachers.isEmpty && !pupils.isEmpty,
                    playgroundIDs: playground)
            }, coops: coops.map { coop in
                CoopView(id: coop.buildingID, buildingID: coop.buildingID,
                    animals: coop.animals.map { bird in
                        let layingPlan = (coop.layingPlans ?? []).first { $0.henID == bird.id }
                        return CoopAnimalView(name: bird.name, isRooster: bird.kind == .rooster,
                            isChick: bird.kind == .chick,
                            motherName: coop.animals.first { $0.id == bird.motherID }?.name,
                            isBroody: coop.eggs.contains { $0.broodyHenID == bird.id },
                            id: bird.id,
                            isLaying: layingPlan?.visitStart != nil,
                            nestBox: layingPlan?.nestBox ?? bird.broodyNestBox,
                            layingDueMinute: layingPlan?.dueMinute,
                            layingVisitStartMinute: layingPlan?.visitStart,
                            broodyEggCount: coop.eggs.filter { $0.broodyHenID == bird.id }.count)
                    }, eggsUncollected: coop.eggs.count,
                    broodyDaysLeft: coop.eggs.compactMap { $0.hatchDay }.map { max(0, $0 - day) }.min() ?? 0,
                    eggsLaidToday: dailyDataDay == day ? events.filter { event in
                        event.day == day && event.kind == .coopLifecycle &&
                            event.facts.contains { $0.key == "action" && $0.text == "laid" } &&
                            event.facts.contains { $0.key == "building" && $0.entityID == coop.buildingID }
                    }.count : nil,
                    eggsIncubating: coop.eggs.filter { $0.broodyHenID != nil }.count,
                    foodStock: coop.foodStock ?? 0,
                    foodInventory: coop.foodInventory ?? FoodInventory(amounts: (coop.foodStock ?? 0) > 0
                        ? [FoodAmount(kind: .chickenLegs, quantity: coop.foodStock ?? 0)] : []))
            }, animals: animalViews(), gatherables: gatherables.sorted { $0.id < $1.id }.map { object in
                let kind: GatherableKind
                switch object.kind {
                case .tree: kind = .tree
                case .iron: kind = .iron
                case .stone: kind = .stone
                case .wildAnimal: kind = .wildAnimal
                case .plant: kind = .plant
                }
                return GatherableView(id: object.id, kind: kind, position: object.position,
                                      treeKind: object.fruitTree.flatMap { FruitTreeKind(rawValue: $0.kind.rawValue) },
                                      bearsFruit: object.fruitTree?.bearsFruit)
            }, meadows: meadowViews,
            trainStation: trainStation.map {
                TrainStationView(id: $0.id, position: $0.position, appearance: $0.appearance)
            },
            busService: busServiceView(),
            visitorAction: visitorAction, visitorSkills: (visitorSkillProgress ?? VisitorSkillProgress()).views,
            scavengerHuntEnabled: scavengerHuntEnabled ?? false,
            scavengerHunt: visibleScavengerHunt,
            scavengerHuntPendingRewards: scavengerHuntPendingRewards ?? [],
            resourceTotals: ResourceKind.allCases.map { kind in
                ResourceAmount(resource: kind, amount: resourceTotal(kind))
            }, newEvents: newEvents, latestEventID: events.last?.id ?? 0, isGameOver: gameOver, savedAt: nil,
            immigrationNextArrivalDay: immigrationNextArrivalDay)
        result.restaurantDinners = restaurantDinnerViews
        result.hotel = hotel
        result.feast = feastView
        let fairStatistics: FairStatisticsView = {
            let recordedEditions = fairState?.editionStatistics ?? []
            let attractionIDs = fairState?.attractionIDs
            let hasUnassignedRideCounts = recordedEditions.contains { edition in
                edition.attractionVisits.contains { count in
                    guard let attractionIDs else { return true }
                    return count.id != attractionIDs.rollerCoaster &&
                        count.id != attractionIDs.carousel
                }
            }
            let editions = recordedEditions.map { edition in
                let hasUnassignedCounts = edition.attractionVisits.contains { count in
                    guard let attractionIDs else { return true }
                    return count.id != attractionIDs.rollerCoaster &&
                        count.id != attractionIDs.carousel
                }
                let attractions = FairWalkAttraction.allCases.map { attraction in
                    let id = attractionIDs?.id(for: attraction)
                    let count = id.flatMap { id in
                        edition.attractionVisits.first { $0.id == id }?.value
                    } ?? 0
                    return FairAttractionCountView(
                        attraction: attraction,
                        attractionID: id,
                        visits: hasUnassignedCounts ? nil : count
                    )
                }
                var counts = Dictionary(uniqueKeysWithValues: edition.foodStallSales.map { ($0.id, $0.value) })
                if let stalls = fairState?.foodStalls, edition.startDay >= stalls.firstEdition {
                    for stall in stalls.stalls where counts[stall.id] == nil { counts[stall.id] = 0 }
                }
                let foodStalls = counts.keys.sorted().map {
                    FairFoodStallCountView(stallID: $0, sales: counts[$0]!)
                }
                return FairEditionStatisticsView(
                    startDay: edition.startDay,
                    attractions: attractions,
                    foodStalls: foodStalls
                )
            }
            let attractions = FairWalkAttraction.allCases.map { attraction in
                let id = attractionIDs?.id(for: attraction)
                let total = id.map { fairState?.totalAttractionVisits(id: $0) ?? 0 } ?? 0
                return FairAttractionStatisticsView(
                    attraction: attraction,
                    attractionID: id,
                    totalVisits: hasUnassignedRideCounts ? nil : total
                )
            }
            let stallIDs = Set(editions.flatMap(\.foodStalls).map(\.stallID)).sorted()
            let foodStalls = stallIDs.map { id in
                FairFoodStallStatisticsView(
                    stallID: id,
                    totalSales: fairState?.totalFoodStallSales(id: id) ?? 0
                )
            }
            return FairStatisticsView(
                editions: editions,
                attractions: attractions,
                foodStalls: foodStalls,
                foodSalesAvailable: !foodStalls.isEmpty
            )
        }()
        let fairSite = GameEngine(projecting: self).fairSiteAvailability().view
        let fairOpen = isFairOpen
        let foodStalls = (fairState?.foodStalls?.stalls ?? []).map { stall in
            let resident = (fairResidentTrips ?? []).first {
                $0.staffSide == stall.side && $0.phase == .visiting
            }
            let stallIsOpen = fairOpen && fairSite.status == .reserved && isFairStallOpen(stall.side)
            return FairFoodStallView(side: stall.side, stallID: stall.id, staffID: stall.staffID,
                                     staffWages: stall.staffWages, isStaffed: stallIsOpen,
                                     staffing: FairStallStaffingView(residentID: stallIsOpen ? resident?.adultID : nil),
                                     isOpen: stallIsOpen)
        }
        let residentRide = (fairResidentTrips ?? []).first(where: { $0.phase == .riding }).flatMap { trip in
            guard let attraction = trip.rideAttraction, let start = trip.rideStartMinute,
                  let end = trip.rideEndMinute else { return nil as FairResidentRideView? }
            return FairResidentRideView(attraction: attraction, riderIDs: [trip.adultID] + trip.childIDs,
                                        startMinute: start, endMinute: end)
        }
        result.fair = FairView(wallet: fairState?.wallet ?? 0,
            editionStartDays: fairState?.editionStartDays ?? [],
            isFairWeek: isFairWeek,
            isOpen: fairOpen,
            residentCount: fairState?.decision(for: WorldCalendar.fairEditionStartDay(day: day) ?? -1)?.residentCount ?? livingResidentCount,
            minimumResidents: Balance.fairMinimumResidents,
            daysUntilNextEdition: daysUntilNextFairEdition,
            admissionPrice: fairState?.admissionPrice ?? Balance.fairAdmissionPrice,
            admissionPriceMinimum: Balance.fairAdmissionPriceMinimum,
            admissionPriceMaximum: Balance.fairAdmissionPriceMaximum,
            parkVisitorsThisEdition: fairState?.parkVisitorCounts.edition,
            parkVisitorsTotal: fairState?.parkVisitorCounts.total,
            parkVisitorsNow: isFairWeek ? (fairState?.sitePlan?.site.map { currentFairSiteVisitorCount(site: $0) } ?? 0) : 0,
            secondStallVisitorThreshold: Balance.fairSecondStallVisitorThreshold,
            stallProducts: FairFoodStallSide.allCases.map { FairFoodStallProductView(side: $0, product: (fairState?.stallProducts ?? FairFoodStallProducts())[$0]) },
            souvenirPrices: fairState?.souvenirPrices ?? FairSouvenirPrices(initialPrice: Balance.fairSouvenirInitialPrice),
            siteAvailability: fairSite,
            statistics: fairStatistics,
            attractionNames: fairState?.attractionNames ?? FairAttractionNames(),
            foodStalls: foodStalls, residentRides: FairResidentRidesView(active: residentRide),
            stallNames: fairState?.stallNames ?? FairStallNames(),
            souvenirStallName: fairState?.souvenirStallName,
            souvenirSales: fairState?.souvenirSales ?? FairSouvenirSales(allTimeKnown: false))
        let riskStep = QueenStrictness.allCases.firstIndex(of: strictness) ?? 0
        result.riskFormula = RiskFormulaView(
            generalWeight: Balance.riskGeneralWeights[riskStep],
            householdWeight: Balance.riskHouseholdWeights[riskStep],
            queenWeight: Balance.riskQueenWeights[riskStep],
            scale: Balance.riskWeightScale)
        if let issue = newspaperIssue {
            let suitable: Set<EventKind> = [.catCatchesMouse, .gatheringChest, .marketOpened,
                .buildingCompleted, .buildingUpgradeCompleted, .skillLevelUp, .feastStarted, .birth]
            let storyEvents = Array(issue.events.filter { suitable.contains($0.kind) }.suffix(3))
            let daysUntilFeast = Balance.daysPerSeason - WorldCalendar.dayInSeason(day: issue.publicationDay)
            let offset = daysUntilFeast == 0 ? Balance.daysPerSeason : daysUntilFeast
            let (feastDay, overflow) = issue.publicationDay.addingReportingOverflow(offset)
            result.newspaper = NewspaperIssueView(publicationDay: issue.publicationDay,
                storyEvent: storyEvents.last,
                foodAdvertisements: issue.foodAdvertisements?.map {
                    NewspaperFoodAdvertisementView(houseID: $0.houseID, houseName: $0.houseName,
                                                   kind: $0.kind, amount: $0.amount)
                }, advertisements: issue.advertisements?.map {
                    NewspaperAdvertisementView(houseID: $0.houseID, houseName: $0.houseName,
                        kind: $0.kind, product: $0.product, subtype: $0.subtype, amount: $0.amount,
                        isQueen: $0.isQueen)
                }, upcomingFeastDay: overflow ? nil : feastDay,
                restaurantAdvertisements: issue.restaurantAdvertisements?.map {
                    NewspaperRestaurantAdvertisementView(restaurantID: $0.restaurantID,
                                                          restaurantName: $0.restaurantName)
                }, storyEvents: storyEvents,
                hasFairAdvertisement: fairEditionStartDay(for: issue.publicationDay) != nil)
        }
        result.squareFootpaths = StarterLayout.sorted(Set(squareFootpaths ?? []))
        if squareFootpaths != nil {
            result.castleClearance = StarterLayout.sorted(
                StarterLayout.castleBuffer(around: main.position).subtracting(roads))
        }
        return result
    }

    private func resourceTotal(_ kind: ResourceKind) -> Int {
        var total = allMarketOffers.filter { $0.resource == kind }.reduce(0) { $0 + $1.remaining }
        for day in marketDays ?? [] {
            switch kind {
            case .food: total += day.queenFood
            case .wood: total += day.queenWood
            case .iron: total += day.queenIron
            case .stone: total += day.queenStone
            case .luxury:
                total += day.queenTools.count + day.queenBricks + (day.queenFarmItems?.count ?? 0)
                total += (day.queenProducts ?? []).reduce(0) { $0 + $1.quantity }
            }
        }
        for person in people {
            if person.carriedResource == kind { total += person.carriedAmount }
            for item in person.marketPropertyBundles.flatMap(\.goods) {
                let resource: ResourceKind
                switch item.product {
                case .food: resource = .food
                case .wood: resource = .wood
                case .iron: resource = .iron
                case .stone: resource = .stone
                default: resource = .luxury
                }
                if resource == kind { total += item.quantity }
            }
            if kind == .food { total += person.residentFarmSettlement?.carriedFood ?? 0 }
            total += (person.residentFarmSettlement?.carriedResources ?? [])
                .filter { $0.resource == kind }.reduce(0) { $0 + $1.amount }
            switch kind {
            case .wood: total += person.carriedUpgradeWood ?? 0
            case .iron: total += person.carriedUpgradeIron ?? 0
            case .stone: total += person.carriedCraftStone ?? 0
            case .luxury:
                total += person.tools.count + person.carriedTools.count + person.carriedBricks + (person.carriedFarmItems?.count ?? 0)
                total += (person.carriedProducts ?? []).reduce(0) { $0 + $1.quantity }
                total += (person.carriedCraftOutputs ?? []).reduce(0) { total, output in
                    switch output {
                    case .goods(let amount), .bricks(let amount),
                         .farmItem(_, let amount), .tool(_, let amount), .product(_, let amount):
                        total + amount
                    }
                }
            case .food: break
            }
        }
        switch kind {
        case .food:
            total += queenFood + houses.reduce(0) { $0 + $1.food } + buildings.reduce(0) { $0 + ($1.farmStock ?? 0) }
            // D-725 (restaurants): these items were withdrawn from household
            // inventory, so count each saved contribution exactly once.
            for stock in restaurantStocks ?? [] {
                for contribution in stock.contributions { total += contribution.food.total }
            }
        case .wood: total += queenWood + houses.reduce(0) { $0 + $1.wood }
        case .iron: total += queenIron + houses.reduce(0) { $0 + $1.iron }
        case .stone: total += queenStone + houses.reduce(0) { $0 + $1.stone }
        case .luxury:
            total += queenGoods + queenNails + queenBricks + queenFences + queenGrindingStones + queenTools.count
            total += houses.reduce(0) { $0 + $1.goods + $1.nails + $1.bricks + $1.tools.count + ($1.farmItems?.count ?? 0) }
        }
        return total
    }
}
