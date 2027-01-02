//
//  WorldSnapshot.swift
//  GameCore
//
//  Engine <-> UI data contract, schemaVersion 99 (roles/shared/data-contract.md).
//

import Foundation

public typealias ID = Int64

// MARK: - Basic enums

public enum Sex: String, Codable, Sendable, CaseIterable { case male, female }
public enum WorkerKind: String, Codable, Sendable { case child, adult }
public enum QueenFocus: String, Codable, CaseIterable, Sendable { case none, moreResidents, buildFarms, learnMore }

public enum WorkerActivity: String, Codable, Sendable {
    case gatheringWood, gatheringIron, gatheringStone
    case craftingWood, craftingIron, craftingStone
    case building, upgrading
    case studying, teaching, playing
    case trading, hunting, farming, gatheringPlants, collectingEggs
    case buyingFood, sleeping, idle, dead
    case restaurant
}

public enum Skill: String, Codable, Sendable, CaseIterable {
    case woodWorking, ironWorking, stoneWorking, buildingEfficiency
    case woodGathering, ironGathering, stoneGathering
    case hunting, farming, trading, teaching
    // D-733: resident and school skill.
    // TODO(design): restaurants are separate open work.
    case cooking
}

public struct SkillLevel: Codable, Hashable, Sendable, Identifiable {
    public var skill: Skill
    public var level: Int
    public var id: Skill { skill }
}

/// Read-only resident progress. At the cap, nextLevelXP is nil.
public struct SkillProgressView: Codable, Hashable, Sendable, Identifiable {
    public var skill: Skill
    public var level: Int
    public var currentXP: Double
    public var nextLevelXP: Int?
    public var id: Skill { skill }

    static func threshold(for level: Int) -> Int? {
        level >= Balance.maximumWorkSkill ? nil :
            Balance.residentXPThreshold(level: level)
    }

    static func legacyViews(_ levels: [SkillLevel]) -> [SkillProgressView] {
        Skill.allCases.compactMap { skill in
            guard let item = levels.first(where: { $0.skill == skill }) else { return nil }
            return SkillProgressView(skill: skill, level: item.level, currentXP: 0,
                                     nextLevelXP: threshold(for: item.level))
        }
    }
}

public enum ResourceKind: String, Codable, Sendable, CaseIterable {
    case wood, iron, stone, food, luxury
}

public struct ResourceAmount: Codable, Hashable, Sendable {
    public var resource: ResourceKind
    public var amount: Int
}

public struct ItemPrice: Codable, Hashable, Sendable {
    public var item: String
    public var price: Int
}

public enum BuildingType: String, Codable, Sendable, CaseIterable {
    case main, house, school
    case forge, stoneMasonry, woodWorker
    case farmPlants, farmAnimals, chickenCoop
    case woodGathererOffice, ironGathererOffice, stoneGathererOffice, huntingOffice
    case market
    case restaurant
}

public enum FarmType: String, Codable, Hashable, Sendable, CaseIterable {
    case cows, chickens, pigs, goats, sheep, grain, potatoes, corn

    var buildingType: BuildingType {
        switch self {
        case .cows, .chickens, .pigs, .goats, .sheep: return .farmAnimals
        case .grain, .potatoes, .corn: return .farmPlants
        }
    }
}

public enum BuildingStatus: String, Codable, Sendable {
    case idle, active, upgrading, underConstruction
}

/// Integer grid position (D-392); one cell is one house-width.
public struct GridPoint: Codable, Hashable, Sendable {
    public var x: Int
    public var y: Int

    public init(x: Int, y: Int) {
        self.x = x
        self.y = y
    }
}

/// Per-building presentation choices (D-376); hex strings such as "#a0522d".
public struct BuildingAppearance: Codable, Hashable, Sendable {
    public var wallColorHex: String
    public var roofColorHex: String?    // nil when the building has no roof
    public var layoutIndex: Int         // 0 = standard
    public var houseSkinIndex: Int? = nil // nil preserves the pre-v16 house layout's appearance
}

// MARK: - Seasons and weather (D-390)

public enum Season: String, Codable, Sendable, CaseIterable { case summer, autumn, winter, spring }
public enum Weather: String, Codable, Sendable, CaseIterable { case sunny, rain, storm, snow, heatwave }

public struct SeasonView: Codable, Hashable, Sendable {
    public var season: Season
    public var dayInSeason: Int         // 1...20
    public var weather: Weather
    public var temperatureCelsius: Int  // includes the night offset
    public var slipChance: Double       // 0...0.75, winter only
    public var hasSnowCover: Bool
    public var isPondFrozen: Bool
    public var hasFallenLeaves: Bool
    public var hasBirdNests: Bool
    public var hasPondSwimmers: Bool
    public var babyAnimalBoost: Bool
}

// MARK: - Worker, house, building

/// Location of an allocated household dinner, not a map-grid position.
public enum DinnerLocation: String, Codable, Sendable {
    case diningRoom, garden
}

public enum MoodView: String, Codable, Hashable, Sendable {
    case angry, neutral, happy
}

public struct ResidentDeathTime: Codable, Hashable, Sendable {
    public var day: Int
    public var minuteOfDay: Int
}

public struct WorkerView: Codable, Identifiable, Hashable, Sendable {
    public var id: ID
    public var name: String
    public var sex: Sex
    public var kind: WorkerKind
    public var age: Int?                // child: highest skill level (D-343)
    public var isDead: Bool             // D-349
    public var activity: WorkerActivity
    public var activityText: String     // Legacy display value; activity is the localized presentation key.
    public var skills: [SkillLevel]
    public var homeID: ID?
    public var homeName: String?
    public var workplaceID: ID?
    public var workplaceName: String?
    public var studyingSkill: Skill?
    public var earnedYesterday: Int?
    public var position: GridPoint?     // nil indoors or aboard the bus (v60)
    public var destination: GridPoint?  // current target
    public var route: [GridPoint]        // current grid cell, then remaining cells; empty when stationary
    public var insideBuildingID: ID?
    public var isRidingBus: Bool? = nil
    public var knownObjectCount: Int    // D-393 per-worker knowledge
    public var hasUmbrella: Bool
    public var isTanned: Bool           // heatwave visual (D-390)
    /// Fraction 0..<1 of the first route step (route[0] -> route[1]) already walked at this minute; 0 when there is no route.
    public var routeProgress: Double
    /// In-game minutes each route step takes (road steps are faster); count == route.count - 1, empty without a route.
    public var routeStepMinutes: [Double]
    /// Do not extrapolate during a slip (including a fair group member's slip)
    /// or near an opt-in fair resident boundary.
    public var isRouteDelayed: Bool
    // v14
    /// Highest skill level (0 without skills). Adults have no `age` (TODO(design): adult age is not specified).
    public var highestSkillLevel: Int? = nil
    /// Coins this worker's sales brought in today; nil when this day is not tracked.
    public var earnedToday: Int? = nil
    /// Resources actually collected or produced today; nil when this day is not tracked.
    public var productionToday: [ResourceAmount]? = nil
    /// Non-nil only for a fed resident currently at home during dinner.
    public var dinnerLocation: DinnerLocation? = nil
    /// False for residents not currently pregnant; nil in older snapshots.
    public var isPregnant: Bool? = nil
    /// Language for this immigrant's first 180 days; nil for other residents or after expiry.
    public var conversationLanguage: String? = nil
    /// Recorded death event time, or nil if unavailable or the resident is alive.
    public var deathTime: ResidentDeathTime? = nil
    // Missing on old snapshots; the public fallback cannot recover historical XP.
    var skillProgressStorage: [SkillProgressView]? = nil
    /// Known skills in Skill.allCases order. Earlier snapshots show zero XP
    /// because they do not contain the information needed to reconstruct it.
    public var skillProgress: [SkillProgressView] {
        skillProgressStorage ?? SkillProgressView.legacyViews(skills)
    }
    /// Current mood for display; nil means unknown and must not be inferred.
    public var mood: MoodView? = nil
    /// Known parents only; nil means no parent relationship is known.
    public var knownParentIDs: [ID]? = nil
    /// Known immigrant sibling, if present.
    public var knownSiblingID: ID? = nil
    /// Recorded birth or original immigrant family home, or nil if unknown.
    public var knownFamilyHomeID: ID? = nil
    /// Most recent recorded adoptive home, or nil if unknown.
    public var knownAdoptiveHomeID: ID? = nil
    /// The latest unexpired purchased fair souvenir, if any (D-916).
    public var fairSouvenir: FairSouvenirKind? = nil
    /// Assigned construction site name, or nil when unknown or not building.
    public var constructionTargetName: String? = nil
    /// Assigned craft product, or nil when unknown or not crafting.
    public var craftingProduct: VisitorItemKind? = nil

    enum CodingKeys: String, CodingKey {
        case id, name, sex, kind, age, isDead, activity, activityText, skills
        case homeID, homeName, workplaceID, workplaceName, studyingSkill, earnedYesterday
        case position, destination, route, insideBuildingID, isRidingBus, knownObjectCount, hasUmbrella, isTanned
        case routeProgress, routeStepMinutes, isRouteDelayed, highestSkillLevel, earnedToday
        case productionToday, dinnerLocation, isPregnant, conversationLanguage, deathTime
        case skillProgressStorage = "skillProgress", mood, knownParentIDs, knownSiblingID, knownFamilyHomeID, knownAdoptiveHomeID, fairSouvenir
        case constructionTargetName, craftingProduct
    }
}

/// A current-state projection, not the last birth decision or a prediction.
public struct BirthConsideration: Codable, Hashable, Sendable {
    public var freeSlots: Int
    public var adultWomen: Int
    public var hasAdultMale: Bool
    public var children: Int
    public var foodAvailable: Int
    public var foodRequired: Int
    public var riskEffect: Double
    /// Possible strictness outcomes if the existing checks reach a queen decision.
    public var scenarios: [BirthConsiderationScenario]
    /// Unborn babies occupying slots; nil in older snapshots.
    public var reservedSlots: Int? = nil
    /// Adult women not currently pregnant, before household eligibility checks.
    public var eligibleWomen: Int? = nil
}

public enum BirthBlocker: String, Codable, Hashable, Sendable {
    case noAdultWoman, allWomenPregnant, noSpace, noPartner, relatedPartner, insufficientFood, queenChildLimit, queenChildSafety
}

public struct BirthConsiderationScenario: Codable, Hashable, Sendable {
    public var strictness: QueenStrictness
    public var blockers: [BirthBlocker]
    /// Conditional birth-roll probability, nil when this scenario is blocked.
    public var chance: Double?
}

public struct HouseView: Codable, Identifiable, Hashable, Sendable {
    public var id: ID
    public var name: String
    public var level: Int
    public var capacity: Int
    public var residentIDs: [ID]
    public var residentNames: [String]
    public var householdBudget: Int
    public var inventory: [ResourceAmount]
    public var taxPerDay: Int
    public var isStarving: Bool
    public var riskLevel: Int
    public var effectiveRisk: Double
    public var position: GridPoint
    public var appearance: BuildingAppearance
    // v14
    public var catNames: [String]? = nil // cats living in this house, by cat ID
    public var catCount: Int? = nil
    /// Known only when the required start timestamp is available.
    public var occupiedDays: Int? = nil
    public var emptyDays: Int? = nil
    /// Residents' resources actually collected or produced today.
    public var collectedToday: [ResourceAmount]? = nil
    /// Nil for snapshots predating v24. Newly produced snapshots always have it.
    public var birthConsideration: BirthConsideration? = nil
    /// Active immigrant household language; nil outside its first 180 days.
    public var immigrantLanguage: String? = nil
    /// Kinds definitely absent from household stock; nil in snapshots before v35.
    public var missingVisitorItemKinds: [VisitorItemKind]? = nil
    /// Nil for older snapshots or invalid stock that cannot be represented safely.
    public var visitorHouseStock: VisitorHouseStock? = nil
    /// D-944 planned influence distribution; not yet used by gameplay decisions.
    public var riskInfluence: RiskInfluenceView? = nil
}

public struct BuildingView: Codable, Identifiable, Hashable, Sendable {
    public var id: ID
    public var name: String?
    public var type: BuildingType
    public var level: Int
    public var status: BuildingStatus
    public var assignedWorkerIDs: [ID]
    public var workerCapacity: Int
    public var upgradeProgress: Double?
    public var upgradeTargetLevel: Int?
    public var position: GridPoint
    public var appearance: BuildingAppearance
    // v14; duration counters are completed days, retained from the previous day.
    public var consecutiveIdleDays: Int? = nil
    public var consecutiveActiveDays: Int? = nil
    /// Whether anyone actually worked here during the current tracked day.
    public var hasWorkedToday: Bool? = nil
    /// Resources actually collected or produced today; nil when this day is not tracked.
    public var producedToday: [ResourceAmount]? = nil
    /// D-506/D-507: nil for non-farms.
    public var farmType: FarmType? = nil
    public var farmStock: Int? = nil
    public var farmFoodInventory: FoodInventory? = nil
}

// MARK: - Queen, castle, jester (D-367...D-376, D-398)

/// Named strictness levels in the D-90 order (D-398).
public enum QueenStrictness: String, Codable, Sendable, CaseIterable {
    case friendly, lessEasy, medium, moreStrict, strict, veryStrict, extremelyStrict
}

public enum CastleRoom: String, Codable, Sendable, CaseIterable {
    case throneRoom, kitchen, diningHall, balcony, dungeon
    case treasury, bedroom, staffQuarters
}

public enum DrawbridgeState: String, Codable, Sendable { case closed, opening, open, closing }

public enum JesterAnimation: String, Codable, Sendable { case handstand, juggling, playingWithFood }

public enum StaffRole: String, Codable, Sendable { case chef, guardDuty, servant, prisoner }

public struct CastleStaffView: Codable, Hashable, Sendable {
    public var role: StaffRole
    public var count: Int
}

public struct CastleRoomView: Codable, Hashable, Sendable, Identifiable {
    public var room: CastleRoom
    public var staff: [CastleStaffView]
    public var chestCount: Int          // treasury: two plus one per 10000 earned coins (D-468)
    public var id: CastleRoom { room }
}

public struct JesterView: Codable, Hashable, Sendable {
    public var room: CastleRoom
    public var animation: JesterAnimation?  // nil while idle
    public var cycleIndex: Int              // saved with the game (D-374)
    public var minutesIntoCycle: Int
}

public enum CastleHorseLocation: String, Codable, Sendable { case stable, carriage }

public struct CastleHorseView: Codable, Hashable, Sendable, Identifiable {
    public var id: ID
    public var homeStall: Int
    public var location: CastleHorseLocation
}

public enum CastleKeeperLocation: String, Codable, Sendable { case stable, staffBedroom }
public enum CastleKeeperRole: String, Codable, Sendable { case horseGroom }

public struct CastleKeeperView: Codable, Hashable, Sendable, Identifiable {
    public var id: ID
    public var name: String
    public var role: CastleKeeperRole
    public var location: CastleKeeperLocation
    public var bedroomRoom: CastleRoom
}

public struct CastleStableView: Codable, Hashable, Sendable {
    public var id: ID                    // Stable is part of the castle; shares its stable entity ID.
    public var name: String
    public var horses: [CastleHorseView] // ordered by home stall
    public var keeper: CastleKeeperView
}

public struct CastleView: Codable, Hashable, Sendable {
    public var id: ID                    // main-building entity ID (renaming/appearance edits, D-218/D-376)
    public var name: String             // main-building name (D-426)
    public var level: Int               // main-building level (no maximum)
    public var position: GridPoint
    public var bridge: DrawbridgeState
    public var bridgeMinutesLeft: Int
    public var queenRoom: CastleRoom
    public var queenActivityText: String
    public var queenTargetBuildingID: ID?   // click navigation target (D-347/D-375)
    public var rooms: [CastleRoomView]
    public var jester: JesterView?
    public var stable: CastleStableView? = nil // nil only for snapshots before v26 (D-550)
    public var appearance: BuildingAppearance
    public var queenPosition: GridPoint? = nil
    public var queenRoute: [GridPoint]? = nil
    public var queenRouteProgress: Double? = nil
    public var queenRouteStepMinutes: [Double]? = nil
    public var carriagePosition: GridPoint? = nil // required in v27; main-building anchor when home
    public var carriageRoute: [GridPoint]? = nil
    public var carriageRouteProgress: Double? = nil
    public var carriageRouteStepMinutes: [Double]? = nil
}

public struct QueenView: Codable, Hashable, Sendable {
    public var name: String
    public var mood: MoodView? = nil
    public var mainBuildingLevel: Int
    public var moneySpentTotal: Int
    public var moneyEarnedTotal: Int
    public var spentToday: Int
    public var food: Int
    public var strictness: QueenStrictness
    public var focus: QueenFocus

    public init(name: String, mood: MoodView? = nil, mainBuildingLevel: Int, moneySpentTotal: Int,
                moneyEarnedTotal: Int, spentToday: Int, food: Int, strictness: QueenStrictness,
                focus: QueenFocus = .none) {
        self.name = name; self.mood = mood; self.mainBuildingLevel = mainBuildingLevel
        self.moneySpentTotal = moneySpentTotal; self.moneyEarnedTotal = moneyEarnedTotal
        self.spentToday = spentToday; self.food = food; self.strictness = strictness; self.focus = focus
    }

    private enum CodingKeys: String, CodingKey {
        case name, mood, mainBuildingLevel, moneySpentTotal, moneyEarnedTotal, spentToday, food, strictness, focus
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name); mood = try c.decodeIfPresent(MoodView.self, forKey: .mood)
        mainBuildingLevel = try c.decode(Int.self, forKey: .mainBuildingLevel)
        moneySpentTotal = try c.decode(Int.self, forKey: .moneySpentTotal)
        moneyEarnedTotal = try c.decode(Int.self, forKey: .moneyEarnedTotal)
        spentToday = try c.decode(Int.self, forKey: .spentToday); food = try c.decode(Int.self, forKey: .food)
        strictness = try c.decode(QueenStrictness.self, forKey: .strictness)
        if mood == nil { mood = .neutral }
        focus = try c.decodeIfPresent(QueenFocus.self, forKey: .focus) ?? .none
    }
}

// MARK: - Market, school, coop

/// One of the market's 10 sale places (D-432/D-433). Places 0...3 are priority
/// places for food, wood, stone, iron; 4...9 are free places.
public struct MarketStallView: Codable, Hashable, Sendable {
    public var index: Int
    public var priorityKind: ResourceKind?  // nil for a free place
    public var sellerID: ID?                // nil: nobody uses the place today
    public var item: String?                // goods offered (a tool or farm item name, else the resource)
    public var price: Int?
    public var foodKind: FoodKind? = nil
    public var foodInventory: FoodInventory? = nil
}

public struct MarketView: Codable, Identifiable, Hashable, Sendable {
    public var id: ID
    public var buildingID: ID
    public var prices: [ItemPrice]
    public var workerIDs: [ID]
    public var isOpen: Bool
    public var unusedDays: Int          // collapses after 10 unused days (D-718; D-31/D-432)
    public var stalls: [MarketStallView] // v12: always 10, ordered by `index`
}

public struct SchoolView: Codable, Hashable, Sendable {
    public var buildingID: ID
    public var teacherIDs: [ID]
    public var pupilIDs: [ID]
    public var isInSession: Bool
    public var playgroundIDs: [ID]      // D-87/D-394
}

public struct CoopAnimalView: Codable, Hashable, Sendable {
    public var name: String
    public var isRooster: Bool
    public var isChick: Bool
    public var motherName: String?
    public var isBroody: Bool
    public var id: ID? = nil            // v14
    /// True during a full nest visit, including when also broody; nil in older snapshots.
    public var isLaying: Bool? = nil
    /// Zero-based physical nest assignment; nil when the hen has no assigned nest.
    public var nestBox: Int? = nil
    /// Absolute in-game minute for the scheduled visit; nil without a plan.
    public var layingDueMinute: Int? = nil
    /// Absolute in-game minute when the current 30-minute visit began.
    public var layingVisitStartMinute: Int? = nil
    /// Eggs currently incubating under this hen; nil in snapshots before v49.
    public var broodyEggCount: Int? = nil
}

public struct CoopView: Codable, Identifiable, Hashable, Sendable {
    public var id: ID
    public var buildingID: ID
    public var animals: [CoopAnimalView]
    public var eggsUncollected: Int
    public var broodyDaysLeft: Int
    public var eggsLaidToday: Int? = nil // v14
    public var eggsIncubating: Int? = nil // v14: eggs a broody hen sits on
    public var foodStock: Int? = nil // v45: nil in older snapshots
    public var foodInventory: FoodInventory? = nil
}

// MARK: - Animals (D-428)

public enum AnimalKind: String, Codable, Sendable, CaseIterable { case cat, mouse, rooster, hen, chick }

/// An animal with the same smooth route fields as `WorkerView` (see data-contract.md, v9/v11).
public struct AnimalView: Codable, Identifiable, Hashable, Sendable {
    public var id: ID
    public var name: String?            // nil for mice
    public var kind: AnimalKind
    public var position: GridPoint?     // nil = inside the coop (chickens at night)
    public var route: [GridPoint]       // current cell, then remaining cells; empty when stationary
    public var routeProgress: Double    // 0..<1 of the first step already walked
    public var routeStepMinutes: [Double] // in-game minutes per step; no road speed bonus for animals
    public var homeID: ID? = nil        // v14: cat's house
    public var chickenGroupLeaderID: ID? = nil // v21: actual outdoor group leader
}

// MARK: - Gatherable map objects (D-62/D-392)

public enum GatherableKind: String, Codable, Hashable, Sendable, CaseIterable {
    case tree, iron, stone, wildAnimal, plant
}

public enum FruitTreeKind: String, Codable, Hashable, Sendable {
    case ordinary, apple, pear
}

public struct GatherableView: Codable, Identifiable, Hashable, Sendable {
    public var id: ID
    public var kind: GatherableKind
    public var position: GridPoint
    public var treeKind: FruitTreeKind? = nil
    public var bearsFruit: Bool? = nil
}

public struct MeadowView: Codable, Identifiable, Hashable, Sendable {
    public var id: ID
    public var name: String
    public var position: GridPoint
    public var horseIDs: [ID]
    public var horseNames: [String]
}

public struct TrainStationView: Codable, Hashable, Sendable {
    public var id: ID
    public var position: GridPoint
    public var appearance: BuildingAppearance
}

public struct BusStopView: Codable, Identifiable, Hashable, Sendable {
    public var id: ID { buildingID }
    public var buildingID: ID
    public var road: GridPoint
    public var offsetX: Int
    public var offsetY: Int
    public var isStation: Bool = false
}

public struct BusVehicleView: Codable, Hashable, Sendable {
    public var position: GridPoint
    public var route: [GridPoint]
    public var routeProgress: Double
    public var routeStepMinutes: [Double]
    public var waitingMinutes: Double
    public var passengerIDs: [ID]
}

public struct BusServiceView: Codable, Hashable, Sendable {
    public var station: GridPoint
    public var stationRoad: GridPoint
    public var stops: [BusStopView]
    public var position: GridPoint
    public var route: [GridPoint]
    public var routeProgress: Double
    public var routeStepMinutes: [Double]
    public var waitingMinutes: Double
    /// Resident IDs currently aboard; nil in snapshots before v60.
    public var passengerIDs: [ID]? = nil
    public var secondBus: BusVehicleView? = nil
}

// MARK: - Events (D-204...D-209)

public enum EventKind: String, Codable, Sendable, CaseIterable {
    case gameOver, villagerDeath, queenIntervention, starvationWarning, childAtRisk
    case buildingCollapse, homelessness, birth, adulthood, adoption, move
    case starvationRecovery, skillLevelUp, buildingCompleted, buildingUpgradeCompleted
    case constructionAbandoned, marketOpened, gatheringChest, mouseFoodLoss
    case catCatchesMouse, mouseAppearsOrDies, buildingWorkStarted, marketTrade
    case jobOrStudyAssignment, catAssignedOrRehomed, coopLifecycle
    case slippedOnIce, immigrationArrival, pregnancyStarted, busInstructionFailed, busJourneyFailed
    case feastStarted
}

public enum EventSeverity: String, Codable, Sendable, CaseIterable, Comparable {
    case low, normal, high, critical
    public static func < (a: Self, b: Self) -> Bool {
        allCases.firstIndex(of: a)! < allCases.firstIndex(of: b)!
    }
}

/// One structured fact; names are frozen at event time, IDs may point to removed entities.
public struct EventFact: Codable, Hashable, Sendable {
    public var key: String              // e.g. "subject", "cause", "skill", "level"
    public var text: String?
    public var number: Int?
    public var entityID: ID?
}

public struct GameEventView: Codable, Identifiable, Hashable, Sendable {
    public var id: ID
    public var day: Int
    public var minuteOfDay: Int         // 0..<1440
    public var kind: EventKind
    public var defaultSeverity: EventSeverity
    public var facts: [EventFact]
}

public struct EventQuery: Codable, Hashable, Sendable {
    public var kinds: Set<EventKind>?   // nil = all
    public var minSeverity: EventSeverity?
    public var beforeEventID: ID?       // newest first paging
    public var limit: Int
}

public struct EventPage: Codable, Sendable {
    public var events: [GameEventView]
    public var hasMore: Bool
}

public enum NewspaperFoodAdvertisementKind: String, Codable, Sendable {
    case offer, request
}

public enum NewspaperAdvertisedProduct: String, Codable, Sendable, CaseIterable {
    case food, wood, iron, stone, bricks, nails, shovel, pencil, pickaxe, gun
    case fence, grindingStone, furniture, woodDecoration, ironDecoration, stoneDecoration
}

public struct NewspaperAdvertisementView: Codable, Sendable {
    public var houseID: ID
    public var houseName: String
    public var kind: NewspaperFoodAdvertisementKind
    public var product: NewspaperAdvertisedProduct
    public var subtype: String?
    public var amount: Int
    public var isQueen: Bool? = nil
}

public struct NewspaperFoodAdvertisementView: Codable, Sendable {
    public var houseID: ID
    public var houseName: String
    public var kind: NewspaperFoodAdvertisementKind
    public var amount: Int
}

public struct NewspaperRestaurantAdvertisementView: Codable, Sendable {
    public var restaurantID: ID
    public var restaurantName: String
}

public struct NewspaperIssueView: Codable, Sendable {
    public var publicationDay: Int
    public var storyEvent: GameEventView?
    /// Nil for issues made before advertisements were recorded.
    public var foodAdvertisements: [NewspaperFoodAdvertisementView]? = nil
    /// Optional for compatibility; includes all tradeable product categories.
    public var advertisements: [NewspaperAdvertisementView]? = nil
    /// Next seasonal feast strictly after publication; nil in older snapshots.
    public var upcomingFeastDay: Int? = nil
    /// Nil for issues made before restaurant advertisements were recorded.
    public var restaurantAdvertisements: [NewspaperRestaurantAdvertisementView]? = nil
    /// Up to three suitable events in chronological order; nil in older snapshots.
    public var storyEvents: [GameEventView]? = nil
    /// Whether this issue was published during fair week; nil in older snapshots.
    public var hasFairAdvertisement: Bool? = nil
}

public struct RestaurantDinnerView: Codable, Hashable, Sendable {
    public var restaurantID: ID
    public var houseID: ID
    public var personIDs: [ID]
    public var terrace: Bool
    public var floor: Int? = nil
}

public enum FeastMealView: String, Codable, Sendable {
    case breakfast, dinner
}

public struct FeastStallView: Codable, Sendable, Identifiable {
    public var id: ID
    public var sellerID: ID
    public var isFoodStall: Bool
    public var restaurantID: ID?
    public var position: GridPoint
    public var isStreetLocation: Bool
    public var item: String?
    public var remaining: Int
    public var price: Int?
    public var foodInventory: FoodInventory?
    public var unsettledCoins: Int
}

public struct FeastMealPurchaseView: Codable, Sendable, Identifiable {
    public var id: ID
    public var stallID: ID
    /// Resident ID, or the main-building ID for the queen.
    public var buyerID: ID
    public var meal: FeastMealView
    public var minute: Int
    public var price: Int
    public var food: FoodInventory
}

public struct FeastDayView: Codable, Sendable {
    public var day: Int
    public var ordinaryBusinessesClosed: Bool
    public var busServiceClosed: Bool
    public var queenAndJesterAttend: Bool
    public var residentsCelebrate: Bool
    public var jesterMakesResidentsExtraCheerful: Bool
    public var decorationsAndMusicActive: Bool
    public var stalls: [FeastStallView]
    public var mealPurchases: [FeastMealPurchaseView]
    public var queenPosition: GridPoint? = nil
    public var jesterPosition: GridPoint? = nil
}

// MARK: - Snapshot

public enum FairSiteStatus: String, Codable, Sendable {
    case outsideFairWeek, unavailable, obstructed, reserved
}

/// Grid cells occupied by a reserved site; centers are not entrances or ride access.
public struct FairSiteView: Codable, Equatable, Sendable {
    public let origin: GridPoint
    public let width: Int
    public let depth: Int
    public let coasterCenter: GridPoint
    public let carouselCenter: GridPoint

    fileprivate var isValid: Bool {
        guard width > 0, depth > 0 else { return false }
        let (lastX, ox) = origin.x.addingReportingOverflow(width - 1)
        let (lastY, oy) = origin.y.addingReportingOverflow(depth - 1)
        guard !ox, !oy else { return false }
        return [coasterCenter, carouselCenter].allSatisfy {
            (origin.x...lastX).contains($0.x) && (origin.y...lastY).contains($0.y)
        }
    }
}

public struct FairSiteAvailabilityView: Codable, Equatable, Sendable {
    public let status: FairSiteStatus
    /// Only reserved sites have geometry; this does not establish access.
    public let site: FairSiteView?

    fileprivate var isValid: Bool {
        status == .reserved ? (site?.isValid == true) : site == nil
    }
}

public struct FairAttractionCountView: Codable, Equatable, Sendable {
    public let attraction: FairWalkAttraction
    /// Nil when historical ride counts cannot be assigned to this attraction.
    public let attractionID: ID?
    /// Nil when this count is unknown; zero means no recorded starts.
    public let visits: Int?
}

public struct FairFoodStallCountView: Codable, Equatable, Sendable {
    public let stallID: ID
    public let sales: Int
}

public struct FairEditionStatisticsView: Codable, Equatable, Sendable {
    public let startDay: Int
    public let attractions: [FairAttractionCountView]
    /// From the first staffed edition onward, includes known stalls with zero sales.
    public let foodStalls: [FairFoodStallCountView]
}

public struct FairAttractionStatisticsView: Codable, Equatable, Sendable {
    public let attraction: FairWalkAttraction
    /// Nil when historical ride counts cannot be assigned to this attraction.
    public let attractionID: ID?
    /// Nil if any historical count cannot be assigned to this attraction.
    public let totalVisits: Int?
}

public struct FairFoodStallStatisticsView: Codable, Equatable, Sendable {
    public let stallID: ID
    public let totalSales: Int
}

public struct FairStatisticsView: Codable, Equatable, Sendable {
    public let editions: [FairEditionStatisticsView]
    public let attractions: [FairAttractionStatisticsView]
    /// Includes known stalls with zero sales from schema v89.
    public let foodStalls: [FairFoodStallStatisticsView]
    /// False means no food-stall sales are available, not that sales were zero.
    public let foodSalesAvailable: Bool

    fileprivate func isValid(editionStartDays: [Int], allowsZeroSales: Bool) -> Bool {
        guard editions.map(\.startDay) == editionStartDays,
              foodSalesAvailable == !foodStalls.isEmpty,
              attractions.map(\.attraction) == FairWalkAttraction.allCases,
              attractions.allSatisfy({
                  ($0.attractionID.map { $0 > 0 } ?? true) &&
                      ($0.totalVisits.map { $0 >= 0 } ?? true)
              }),
              editions.allSatisfy({ edition in
                  edition.attractions.map(\.attraction) == FairWalkAttraction.allCases &&
                      edition.attractions.allSatisfy({
                          ($0.attractionID.map { $0 > 0 } ?? true) &&
                              ($0.visits.map { $0 >= 0 } ?? true)
                      }) &&
                      edition.foodStalls.allSatisfy {
                          $0.stallID > 0 && (allowsZeroSales ? $0.sales >= 0 : $0.sales > 0)
                      } &&
                      zip(edition.foodStalls, edition.foodStalls.dropFirst())
                          .allSatisfy { $0.stallID < $1.stallID }
              }),
              foodStalls.allSatisfy({
                  $0.stallID > 0 && (allowsZeroSales ? $0.totalSales >= 0 : $0.totalSales > 0)
              }),
              zip(foodStalls, foodStalls.dropFirst()).allSatisfy({ $0.stallID < $1.stallID })
        else { return false }

        func total(_ values: [Int]) -> Int? {
            var result = 0
            for value in values {
                let (next, overflow) = result.addingReportingOverflow(value)
                guard !overflow else { return nil }
                result = next
            }
            return result
        }

        for attraction in FairWalkAttraction.allCases {
            let attractionTotal = attractions.first { $0.attraction == attraction }
            guard editions.allSatisfy({
                $0.attractions.first { $0.attraction == attraction }?.attractionID ==
                    attractionTotal?.attractionID
            }) else { return false }
            let editionCounts = editions.compactMap {
                $0.attractions.first { $0.attraction == attraction }?.visits
            }
            if editionCounts.count == editions.count {
                guard let totalVisits = attractionTotal?.totalVisits,
                      total(editionCounts.compactMap { $0 }) == totalVisits else { return false }
            } else if attractionTotal?.totalVisits != nil {
                return false
            }
        }

        let allEditionStallIDs = Set(editions.flatMap(\.foodStalls).map(\.stallID))
        guard allEditionStallIDs == Set(foodStalls.map(\.stallID)) else { return false }
        return foodStalls.allSatisfy { stall in
            let sales = editions.flatMap(\.foodStalls).filter { $0.stallID == stall.stallID }.map(\.sales)
            return total(sales) == stall.totalSales
        }
    }
}

public struct FairStallStaffingView: Codable, Equatable, Sendable {
    public let residentID: ID?
}

public struct FairFoodStallProductView: Codable, Equatable, Sendable {
    public let side: FairFoodStallSide
    public let product: FairFoodProduct
}

public struct RiskFormulaView: Codable, Equatable, Sendable {
    public let generalWeight: Int
    public let householdWeight: Int
    public let queenWeight: Int
    public let scale: Int
}

public struct RiskInfluenceView: Codable, Hashable, Sendable {
    public let village: Double
    public let household: Double
    public let queen: Double

    var isValid: Bool {
        let values = [village, household, queen]
        return values.allSatisfy { $0.isFinite && $0 >= 0 && $0 <= 1 }
            && abs(values.reduce(0, +) - 1) < 0.000000001
    }
}

public struct FairFoodStallView: Codable, Equatable, Sendable {
    public let side: FairFoodStallSide
    public let stallID: ID
    public let staffID: ID
    public let staffWages: Int
    public let isStaffed: Bool
    /// Nil for snapshots predating v91; residentID nil means a replacement.
    public var staffing: FairStallStaffingView? = nil
    /// Nil for snapshots predating v95.
    public var isOpen: Bool? = nil
}

public struct FairResidentRideView: Codable, Equatable, Sendable {
    public let attraction: FairWalkAttraction
    public let riderIDs: [ID]
    public let startMinute: Int
    public let endMinute: Int
}

public struct FairResidentRidesView: Codable, Equatable, Sendable {
    public let active: FairResidentRideView?
}

/// Calendar, saved cash, actual counts and site status.
public struct FairView: Codable, Sendable {
    public var wallet: Int
    public var editionStartDays: [Int]
    public var isFairWeek: Bool
    public var isOpen: Bool
    /// Nil for snapshots predating v95; resident population at fair-week start/current projection.
    public var residentCount: Int? = nil
    public var minimumResidents: Int? = nil
    /// Engine-computed days to the next held fair edition; zero during a held edition.
    public var daysUntilNextEdition: Int? = nil
    /// v96 prices are absent only in older snapshots.
    public var admissionPrice: Int? = nil
    public var admissionPriceMinimum: Int? = nil
    public var admissionPriceMaximum: Int? = nil
    /// Nil means the count is not known, rather than zero.
    public var parkVisitorsThisEdition: Int? = nil
    public var parkVisitorsTotal: Int? = nil
    public var parkVisitorsNow: Int? = nil
    public var secondStallVisitorThreshold: Int? = nil
    public var stallProducts: [FairFoodStallProductView]? = nil
    /// Nil for snapshots predating v83.
    public var souvenirPrices: FairSouvenirPrices? = nil
    /// Nil for snapshots predating v85; unknown is not a usable site.
    public var siteAvailability: FairSiteAvailabilityView? = nil
    /// Nil for snapshots predating v86.
    public var statistics: FairStatisticsView? = nil
    /// Nil for snapshots predating v87. Missing custom names use localized defaults.
    public var attractionNames: FairAttractionNames? = nil
    /// Nil for snapshots predating v89; empty before food service is introduced.
    public var foodStalls: [FairFoodStallView]? = nil
    /// Nil for snapshots predating v90; active is nil when no group is riding.
    public var residentRides: FairResidentRidesView? = nil
    /// Nil for snapshots predating v93; unset names use localized defaults.
    public var stallNames: FairStallNames? = nil
    /// Nil means the souvenir stall uses its localized default (D-940).
    public var souvenirStallName: String? = nil
    /// Nil for snapshots predating v93; incomplete totals start at registration.
    public var souvenirSales: FairSouvenirSales? = nil
}

public struct WorldSnapshot: Codable, Sendable {
    private enum CodingKeys: String, CodingKey {
        case schemaVersion, villageName, queenGoodMood, immigrationEnabled, immigrationNextArrivalDay, generalRiskLevel
        case day, dayProgress, isPaused, speed, season, roads, squareCells, squareFootpaths, castleClearance, workers, houses
        case buildings, castle, queen, markets, school, coops, animals, gatherables, meadows, trainStation, busService
        case visitorAction, visitorSkills, scavengerHuntEnabled, scavengerHunt
        case scavengerHuntPendingRewards, resourceTotals, newEvents, latestEventID, isGameOver, savedAt
        case restaurantDinners, feast, fair, hotel, newspaper, riskFormula
    }

    public var schemaVersion: Int       // == 99
    public var villageName: String?
    public var queenGoodMood: Bool?
    public var immigrationEnabled: Bool
    public var generalRiskLevel: Int
    public var day: Int
    public var dayProgress: Double
    public var isPaused: Bool
    public var speed: Double
    public var season: SeasonView
    /// Arrays are sorted by y, then x. Older snapshots may include square cells in roads.
    public var roads: [GridPoint]
    public var squareCells: [GridPoint]
    public var squareFootpaths: [GridPoint] = []
    public var castleClearance: [GridPoint] = []
    public var workers: [WorkerView]
    public var houses: [HouseView]
    public var buildings: [BuildingView]
    public var castle: CastleView
    public var queen: QueenView
    public var markets: [MarketView]   // v13: every market, ordered by building ID (D-434)
    public var market: MarketView? { markets.first } // convenience; not encoded
    public var school: SchoolView?
    public var coops: [CoopView]
    public var animals: [AnimalView]    // cats, mice and foraging chickens, sorted by kind then ID
    public var gatherables: [GatherableView] // all existing objects, sorted by ID
    public var meadows: [MeadowView] = [] // D-720
    public var trainStation: TrainStationView? = nil
    public var busService: BusServiceView? = nil
    public var hotel: VisitorHotelState? = nil
    public var restaurantDinners: [RestaurantDinnerView] = []
    /// Nil outside an active feast and in snapshots created before v63.
    public var feast: FeastDayView? = nil
    /// Nil for snapshots predating v82.
    public var fair: FairView? = nil
    /// D-937: exact D-417 risk weights selected by queen strictness.
    public var riskFormula: RiskFormulaView? = nil
    public var newspaper: NewspaperIssueView? = nil
    public var visitorAction: VisitorAction? = nil
    public var visitorSkills: [VisitorSkillView] = VisitorSkillProgress().views
    public var scavengerHuntEnabled: Bool = false
    /// Daylight-only projection of the saved hunt state; nil at night, while
    /// disabled, before sunrise generation, or for pre-v41 snapshots.
    public var scavengerHunt: ScavengerHuntDayState? = nil
    /// Ordered earned rewards, including at night or when the hunt is disabled.
    public var scavengerHuntPendingRewards: [ScavengerHuntPendingReward] = []
    public var resourceTotals: [ResourceAmount]
    public var newEvents: [GameEventView]   // emitted since the previous snapshot
    public var latestEventID: ID
    public var isGameOver: Bool
    public var savedAt: Date?
    /// Next scheduled attempt, nil when disabled or unavailable in an old snapshot.
    public var immigrationNextArrivalDay: Int? = nil
}

extension WorldSnapshot {
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(schemaVersion, forKey: .schemaVersion)
        try container.encodeIfPresent(villageName, forKey: .villageName)
        try container.encodeIfPresent(queenGoodMood, forKey: .queenGoodMood)
        try container.encode(immigrationEnabled, forKey: .immigrationEnabled)
        try container.encode(immigrationNextArrivalDay, forKey: .immigrationNextArrivalDay)
        try container.encode(generalRiskLevel, forKey: .generalRiskLevel)
        try container.encode(day, forKey: .day)
        try container.encode(dayProgress, forKey: .dayProgress)
        try container.encode(isPaused, forKey: .isPaused)
        try container.encode(speed, forKey: .speed)
        try container.encode(season, forKey: .season)
        try container.encode(roads, forKey: .roads)
        try container.encode(squareCells, forKey: .squareCells)
        try container.encode(squareFootpaths, forKey: .squareFootpaths)
        try container.encode(castleClearance, forKey: .castleClearance)
        try container.encode(workers, forKey: .workers)
        try container.encode(houses, forKey: .houses)
        try container.encode(buildings, forKey: .buildings)
        try container.encode(castle, forKey: .castle)
        try container.encode(queen, forKey: .queen)
        try container.encode(markets, forKey: .markets)
        try container.encodeIfPresent(school, forKey: .school)
        try container.encode(coops, forKey: .coops)
        try container.encode(animals, forKey: .animals)
        try container.encode(gatherables, forKey: .gatherables)
        try container.encode(meadows, forKey: .meadows)
        try container.encodeIfPresent(trainStation, forKey: .trainStation)
        try container.encode(busService, forKey: .busService)
        try container.encodeIfPresent(hotel, forKey: .hotel)
        try container.encode(restaurantDinners, forKey: .restaurantDinners)
        try container.encodeIfPresent(feast, forKey: .feast)
        try container.encodeIfPresent(fair, forKey: .fair)
        try container.encodeIfPresent(riskFormula, forKey: .riskFormula)
        try container.encode(newspaper, forKey: .newspaper)
        try container.encodeIfPresent(visitorAction, forKey: .visitorAction)
        try container.encode(visitorSkills, forKey: .visitorSkills)
        try container.encode(scavengerHuntEnabled, forKey: .scavengerHuntEnabled)
        try container.encode(scavengerHunt, forKey: .scavengerHunt)
        try container.encode(scavengerHuntPendingRewards, forKey: .scavengerHuntPendingRewards)
        try container.encode(resourceTotals, forKey: .resourceTotals)
        try container.encode(newEvents, forKey: .newEvents)
        try container.encode(latestEventID, forKey: .latestEventID)
        try container.encode(isGameOver, forKey: .isGameOver)
        try container.encodeIfPresent(savedAt, forKey: .savedAt)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decode(Int.self, forKey: .schemaVersion)
        villageName = schemaVersion < 18
            ? try container.decodeIfPresent(String.self, forKey: .villageName)
            : try container.decode(String.self, forKey: .villageName)
        queenGoodMood = schemaVersion < 19
            ? try container.decodeIfPresent(Bool.self, forKey: .queenGoodMood)
            : try container.decode(Bool.self, forKey: .queenGoodMood)
        immigrationEnabled = schemaVersion >= 28
            ? try container.decode(Bool.self, forKey: .immigrationEnabled)
            : false
        if schemaVersion >= 45 {
            immigrationNextArrivalDay = try container.decodeIfPresent(Int.self, forKey: .immigrationNextArrivalDay)
            if immigrationEnabled != (immigrationNextArrivalDay != nil) {
                throw DecodingError.dataCorruptedError(forKey: .immigrationNextArrivalDay, in: container,
                    debugDescription: "v45 immigration schedule must match its enabled state")
            }
        } else {
            immigrationNextArrivalDay = nil
        }
        generalRiskLevel = try container.decode(Int.self, forKey: .generalRiskLevel)
        day = try container.decode(Int.self, forKey: .day)
        dayProgress = try container.decode(Double.self, forKey: .dayProgress)
        isPaused = try container.decode(Bool.self, forKey: .isPaused)
        speed = try container.decode(Double.self, forKey: .speed)
        season = try container.decode(SeasonView.self, forKey: .season)
        roads = try container.decode([GridPoint].self, forKey: .roads)
        squareCells = try container.decode([GridPoint].self, forKey: .squareCells)
        squareFootpaths = schemaVersion >= 62
            ? try container.decode([GridPoint].self, forKey: .squareFootpaths) : []
        castleClearance = schemaVersion >= 62
            ? try container.decode([GridPoint].self, forKey: .castleClearance) : []
        workers = try container.decode([WorkerView].self, forKey: .workers).map { worker in
            var worker = worker
            if worker.isDead { worker.mood = nil }
            else if worker.mood == nil { worker.mood = .neutral }
            return worker
        }
        if schemaVersion >= 40 && workers.contains(where: { $0.skillProgressStorage == nil }) {
            throw DecodingError.dataCorruptedError(forKey: .workers, in: container,
                debugDescription: "v40 workers require skillProgress")
        }
        if (schemaVersion == 25 || schemaVersion >= 46) && workers.contains(where: { $0.isPregnant == nil }) {
            throw DecodingError.dataCorruptedError(forKey: .workers, in: container,
                debugDescription: "v25 workers require isPregnant")
        }
        houses = try container.decode([HouseView].self, forKey: .houses)
        if schemaVersion >= 35 && houses.contains(where: { $0.missingVisitorItemKinds == nil }) {
            throw DecodingError.dataCorruptedError(forKey: .houses, in: container,
                debugDescription: "v35 houses require missingVisitorItemKinds")
        }
        if schemaVersion >= 24 && houses.contains(where: { $0.birthConsideration == nil }) {
            throw DecodingError.dataCorruptedError(forKey: .houses, in: container,
                debugDescription: "v24 houses require birthConsideration")
        }
        if (schemaVersion == 25 || schemaVersion >= 46) && houses.contains(where: {
            $0.birthConsideration?.reservedSlots == nil || $0.birthConsideration?.eligibleWomen == nil
        }) {
            throw DecodingError.dataCorruptedError(forKey: .houses, in: container,
                debugDescription: "v25 birth considerations require reservation fields")
        }
        buildings = try container.decode([BuildingView].self, forKey: .buildings)
        castle = try container.decode(CastleView.self, forKey: .castle)
        if schemaVersion >= 26 && castle.stable == nil {
            throw DecodingError.dataCorruptedError(forKey: .castle, in: container,
                debugDescription: "v26 castles require stable data")
        }
        if schemaVersion >= 27 && castle.carriagePosition == nil {
            throw DecodingError.dataCorruptedError(forKey: .castle, in: container,
                debugDescription: "v27 castles require a carriage position")
        }
        queen = try container.decode(QueenView.self, forKey: .queen)
        markets = try container.decode([MarketView].self, forKey: .markets)
        school = try container.decodeIfPresent(SchoolView.self, forKey: .school)
        coops = try container.decode([CoopView].self, forKey: .coops)
        if schemaVersion >= 45 && coops.contains(where: { $0.foodStock == nil }) {
            throw DecodingError.dataCorruptedError(forKey: .coops, in: container,
                debugDescription: "v45 coops require foodStock")
        }
        if schemaVersion >= 47 && coops.contains(where: { $0.animals.contains { $0.isLaying == nil } }) {
            throw DecodingError.dataCorruptedError(forKey: .coops, in: container,
                debugDescription: "v47 coop animals require isLaying")
        }
        if schemaVersion >= 49 && coops.contains(where: { coop in
            coop.animals.contains { animal in
                guard let broodyEggCount = animal.broodyEggCount, broodyEggCount >= 0 else { return true }
                if let nestBox = animal.nestBox, !(0..<Balance.chickenNestBoxes).contains(nestBox) { return true }
                if animal.isLaying == true {
                    guard animal.nestBox != nil, let started = animal.layingVisitStartMinute,
                          let due = animal.layingDueMinute, due >= started else { return true }
                }
                return false
            }
        }) {
            throw DecodingError.dataCorruptedError(forKey: .coops, in: container,
                debugDescription: "v49 coop animals require valid nest and incubation data")
        }
        animals = try container.decode([AnimalView].self, forKey: .animals)
        if schemaVersion < 17 {
            gatherables = try container.decodeIfPresent([GatherableView].self, forKey: .gatherables) ?? []
        } else {
            gatherables = try container.decode([GatherableView].self, forKey: .gatherables)
        }
        if schemaVersion >= 55 {
            meadows = try container.decode([MeadowView].self, forKey: .meadows)
        } else {
            meadows = try container.decodeIfPresent([MeadowView].self, forKey: .meadows) ?? []
        }
        trainStation = schemaVersion >= 77
            ? try container.decodeIfPresent(TrainStationView.self, forKey: .trainStation)
            : nil
        if schemaVersion >= 57 && !container.contains(.busService) {
            throw DecodingError.keyNotFound(CodingKeys.busService,
                DecodingError.Context(codingPath: container.codingPath,
                    debugDescription: "v57 snapshots require busService (null when unavailable)"))
        }
        busService = try container.decodeIfPresent(BusServiceView.self, forKey: .busService)
        hotel = try container.decodeIfPresent(VisitorHotelState.self, forKey: .hotel)
        if schemaVersion >= 60, let busService, busService.passengerIDs == nil {
            throw DecodingError.dataCorruptedError(forKey: .busService, in: container,
                debugDescription: "v60 bus service requires resident passenger IDs")
        }
        restaurantDinners = try container.decodeIfPresent([RestaurantDinnerView].self, forKey: .restaurantDinners) ?? []
        feast = try container.decodeIfPresent(FeastDayView.self, forKey: .feast)
        fair = schemaVersion >= 82
            ? try container.decode(FairView.self, forKey: .fair)
            : try container.decodeIfPresent(FairView.self, forKey: .fair)
        riskFormula = try container.decodeIfPresent(RiskFormulaView.self, forKey: .riskFormula)
        if schemaVersion >= 83 && fair?.souvenirPrices == nil {
            throw DecodingError.dataCorruptedError(forKey: .fair, in: container,
                debugDescription: "v83 fair requires souvenir prices")
        }
        if schemaVersion >= 93 {
            guard let names = fair?.stallNames, names.isValid(),
                  let sales = fair?.souvenirSales, sales.isValid() else {
                throw DecodingError.dataCorruptedError(forKey: .fair, in: container,
                    debugDescription: "v93 fair requires valid stall names and souvenir sales.")
            }
        }
        if schemaVersion >= 95 {
            guard let fair, fair.residentCount != nil, fair.minimumResidents != nil,
                  fair.daysUntilNextEdition != nil, fair.parkVisitorsNow != nil,
                  fair.secondStallVisitorThreshold != nil,
                  fair.stallProducts?.map(\.side) == FairFoodStallSide.allCases,
                  fair.foodStalls?.allSatisfy({ $0.isOpen != nil }) == true,
                  fair.residentCount.map({ $0 >= 0 }) == true,
                  fair.minimumResidents.map({ $0 >= 0 }) == true,
                  fair.daysUntilNextEdition.map({ $0 >= 0 }) == true,
                  fair.parkVisitorsNow.map({ $0 >= 0 }) == true,
                  fair.secondStallVisitorThreshold.map({ $0 >= 0 }) == true,
                  let riskFormula, riskFormula.scale > 0, riskFormula.generalWeight >= 0,
                  riskFormula.generalWeight <= riskFormula.scale, riskFormula.householdWeight >= 0,
                  riskFormula.householdWeight <= riskFormula.scale - riskFormula.generalWeight,
                  riskFormula.queenWeight == riskFormula.scale - riskFormula.generalWeight - riskFormula.householdWeight else {
                throw DecodingError.dataCorruptedError(forKey: .fair, in: container,
                    debugDescription: "v95 snapshot requires fair attendance/product state and risk formula.")
            }
        }
        if schemaVersion >= 96 {
            guard let fair, let price = fair.admissionPrice, price >= 0,
                  fair.admissionPriceMinimum == Balance.fairAdmissionPriceMinimum,
                  fair.admissionPriceMaximum == Balance.fairAdmissionPriceMaximum,
                  fair.souvenirStallName.map({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                      $0.count <= Balance.nameMaximumLength }) ?? true,
                  fair.parkVisitorsThisEdition.map({ $0 >= 0 }) ?? true,
                  fair.parkVisitorsTotal.map({ $0 >= 0 }) ?? true,
                  fair.parkVisitorsThisEdition == nil || !fair.editionStartDays.isEmpty,
                  fair.parkVisitorsThisEdition == nil || fair.parkVisitorsTotal == nil ||
                    fair.parkVisitorsThisEdition! <= fair.parkVisitorsTotal! else {
                throw DecodingError.dataCorruptedError(forKey: .fair, in: container,
                    debugDescription: "v96 fair requires valid admission price and visitor counts.")
            }
            if schemaVersion >= 97 && houses.contains(where: { $0.riskInfluence?.isValid != true }) {
                throw DecodingError.dataCorruptedError(forKey: .houses, in: container,
                    debugDescription: "v97 houses require a valid risk influence distribution.")
            }
        }
        if schemaVersion >= 94, let fair,
           let edition = fair.souvenirSales?.edition,
           edition.startDay != fair.editionStartDays.last {
            throw DecodingError.dataCorruptedError(forKey: .fair, in: container,
                debugDescription: "Fair souvenir edition must match the latest fair edition.")
        }
        if let fair, let availability = fair.siteAvailability {
            guard availability.isValid,
                  (availability.status == .outsideFairWeek) == !fair.isFairWeek else {
                throw DecodingError.dataCorruptedError(forKey: .fair, in: container,
                    debugDescription: "Fair site status and geometry must be consistent.")
            }
        } else if schemaVersion >= 85 {
            throw DecodingError.dataCorruptedError(forKey: .fair, in: container,
                debugDescription: "v85 fair requires site availability.")
        }
        if schemaVersion >= 86 {
            guard let fair, let statistics = fair.statistics,
                  statistics.isValid(editionStartDays: fair.editionStartDays,
                                     allowsZeroSales: schemaVersion >= 89) else {
                throw DecodingError.dataCorruptedError(forKey: .fair, in: container,
                    debugDescription: "v86 fair requires valid per-edition and cumulative statistics.")
            }
        }
        if schemaVersion >= 87 {
            guard let fair, let names = fair.attractionNames, names.isValid() else {
                throw DecodingError.dataCorruptedError(forKey: .fair, in: container,
                    debugDescription: "v87 fair requires valid attraction names.")
            }
            if schemaVersion >= 90 {
                guard let rides = fair.residentRides else {
                    throw DecodingError.dataCorruptedError(forKey: .fair, in: container,
                        debugDescription: "v90 fair requires resident ride state.")
                }
                if let ride = rides.active {
                    let knownWorkerIDs = Set(workers.map(\.id))
                    guard fair.isOpen, fair.siteAvailability?.status == .reserved,
                          !ride.riderIDs.isEmpty, ride.riderIDs.count <= 8,
                          Set(ride.riderIDs).count == ride.riderIDs.count,
                          Set(ride.riderIDs).isSubset(of: knownWorkerIDs),
                          ride.attraction != .rollerCoaster || ride.riderIDs.count == 1,
                          ride.startMinute >= 0, ride.endMinute > ride.startMinute,
                          ride.endMinute <= Balance.minutesPerDay else {
                        throw DecodingError.dataCorruptedError(forKey: .fair, in: container,
                            debugDescription: "v90 fair resident ride is invalid.")
                    }
                }
            }
            if schemaVersion >= 89 {
                guard let stalls = fair.foodStalls,
                      stalls.isEmpty || stalls.map(\.side) == FairFoodStallSide.allCases,
                      stalls.allSatisfy({
                          $0.stallID > 0 && $0.staffID > 0 && $0.staffWages >= 0 &&
                              $0.isStaffed == (fair.isOpen && fair.siteAvailability?.status == .reserved)
                      }),
                      Set(stalls.flatMap { [$0.stallID, $0.staffID] }).count == stalls.count * 2,
                      stalls.allSatisfy({ stall in
                          fair.statistics?.foodStalls.contains { $0.stallID == stall.stallID } == true
                      }) else {
                    throw DecodingError.dataCorruptedError(forKey: .fair, in: container,
                        debugDescription: "v89 fair requires valid food stalls and replacement attendants.")
                }
                if schemaVersion >= 91 {
                    let residentIDs = stalls.compactMap { $0.staffing?.residentID }
                    let knownWorkerIDs = Set(workers.map(\.id))
                    guard stalls.allSatisfy({ $0.staffing != nil }),
                          stalls.allSatisfy({ $0.staffing?.residentID == nil || $0.isStaffed }),
                          Set(residentIDs).count == residentIDs.count,
                          Set(residentIDs).isSubset(of: knownWorkerIDs),
                          residentIDs.isEmpty || fair.isOpen else {
                        throw DecodingError.dataCorruptedError(forKey: .fair, in: container,
                            debugDescription: "v91 fair requires valid resident staffing.")
                    }
                }
            }
        }
        if schemaVersion >= 70 && !container.contains(.newspaper) {
            throw DecodingError.keyNotFound(CodingKeys.newspaper,
                DecodingError.Context(codingPath: container.codingPath,
                    debugDescription: "v70 snapshots require newspaper (null when unavailable)"))
        }
        newspaper = try container.decodeIfPresent(NewspaperIssueView.self, forKey: .newspaper)
        if schemaVersion >= 84, let newspaper, newspaper.hasFairAdvertisement == nil {
            throw DecodingError.dataCorruptedError(forKey: .newspaper, in: container,
                debugDescription: "v84 newspaper requires fair advertisement status")
        }
        visitorAction = schemaVersion >= 29
            ? try container.decodeIfPresent(VisitorAction.self, forKey: .visitorAction)
            : nil
        if schemaVersion >= 38 {
            visitorSkills = try container.decode([VisitorSkillView].self, forKey: .visitorSkills)
        } else if schemaVersion == 37 {
            let levels = try container.decode([SkillLevel].self, forKey: .visitorSkills)
            visitorSkills = levels.map {
                VisitorSkillView(skill: $0.skill, level: $0.level, currentXP: 0,
                    nextLevelXP: $0.level >= Balance.maximumWorkSkill ? nil : Balance.visitorXPThreshold(level: $0.level))
            }
        } else {
            visitorSkills = VisitorSkillProgress().views
        }
        scavengerHuntEnabled = schemaVersion >= 39
            ? try container.decode(Bool.self, forKey: .scavengerHuntEnabled)
            : false
        if schemaVersion >= 41 && !container.contains(.scavengerHunt) {
            throw DecodingError.keyNotFound(CodingKeys.scavengerHunt,
                DecodingError.Context(codingPath: container.codingPath,
                    debugDescription: "v41 snapshots require scavengerHunt (null when unavailable)"))
        }
        scavengerHunt = schemaVersion >= 41
            ? try container.decodeIfPresent(ScavengerHuntDayState.self, forKey: .scavengerHunt)
            : nil
        scavengerHuntPendingRewards = schemaVersion >= 42
            ? try container.decode([ScavengerHuntPendingReward].self, forKey: .scavengerHuntPendingRewards)
            : []
        resourceTotals = try container.decode([ResourceAmount].self, forKey: .resourceTotals)
        newEvents = try container.decode([GameEventView].self, forKey: .newEvents)
        latestEventID = try container.decode(ID.self, forKey: .latestEventID)
        isGameOver = try container.decode(Bool.self, forKey: .isGameOver)
        savedAt = try container.decodeIfPresent(Date.self, forKey: .savedAt)
    }
}

// MARK: - Controller

@MainActor
public protocol GameController: AnyObject {
    var snapshot: WorldSnapshot { get }

    func pause()
    func resume()
    func setSpeed(_ multiplier: Double)
    func setQueenStrictness(_ level: QueenStrictness)
    func events(matching query: EventQuery) async throws -> EventPage
}
