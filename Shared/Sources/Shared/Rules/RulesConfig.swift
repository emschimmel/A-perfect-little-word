import Foundation

public struct IntRangeConfig: Codable, Sendable, Equatable {
    public var min: Int
    public var max: Int
    public init(min: Int = 0, max: Int = 0) { self.min = min; self.max = max }
    public static let defaults = IntRangeConfig()
}

public struct DoubleRangeConfig: Codable, Sendable, Equatable {
    public var min: Double
    public var max: Double
    public init(min: Double = 0, max: Double = 0) { self.min = min; self.max = max }
    public static let defaults = DoubleRangeConfig()
}

public struct RulesConfig: Codable, Sendable, Equatable {
    public var time_and_calendar: TimeAndCalendarConfig
    public var starter: StarterConfig
    public var gathering_and_resources: GatheringAndResourcesConfig
    public var scavenger_and_visitor: ScavengerAndVisitorConfig
    public var skills_and_school: SkillsAndSchoolConfig
    public var production_and_crafting: ProductionAndCraftingConfig
    public var queen: QueenConfig
    public var castle_and_court: CastleAndCourtConfig
    public var market_and_economy: MarketAndEconomyConfig
    public var food_restaurant_and_cooking: FoodRestaurantAndCookingConfig
    public var farming: FarmingConfig
    public var housing_and_construction: HousingAndConstructionConfig
    public var chicken: ChickenConfig
    public var cat: CatConfig
    public var mood: MoodConfig
    public var transport_and_movement: TransportAndMovementConfig
    public var population: PopulationConfig
    public var newspaper: NewspaperConfig
    public var risk: RiskConfig

    public init(time_and_calendar: TimeAndCalendarConfig = .defaults, starter: StarterConfig = .defaults, gathering_and_resources: GatheringAndResourcesConfig = .defaults, scavenger_and_visitor: ScavengerAndVisitorConfig = .defaults, skills_and_school: SkillsAndSchoolConfig = .defaults, production_and_crafting: ProductionAndCraftingConfig = .defaults, queen: QueenConfig = .defaults, castle_and_court: CastleAndCourtConfig = .defaults, market_and_economy: MarketAndEconomyConfig = .defaults, food_restaurant_and_cooking: FoodRestaurantAndCookingConfig = .defaults, farming: FarmingConfig = .defaults, housing_and_construction: HousingAndConstructionConfig = .defaults, chicken: ChickenConfig = .defaults, cat: CatConfig = .defaults, mood: MoodConfig = .defaults, transport_and_movement: TransportAndMovementConfig = .defaults, population: PopulationConfig = .defaults, newspaper: NewspaperConfig = .defaults, risk: RiskConfig = .defaults) {
        self.time_and_calendar = time_and_calendar
        self.starter = starter
        self.gathering_and_resources = gathering_and_resources
        self.scavenger_and_visitor = scavenger_and_visitor
        self.skills_and_school = skills_and_school
        self.production_and_crafting = production_and_crafting
        self.queen = queen
        self.castle_and_court = castle_and_court
        self.market_and_economy = market_and_economy
        self.food_restaurant_and_cooking = food_restaurant_and_cooking
        self.farming = farming
        self.housing_and_construction = housing_and_construction
        self.chicken = chicken
        self.cat = cat
        self.mood = mood
        self.transport_and_movement = transport_and_movement
        self.population = population
        self.newspaper = newspaper
        self.risk = risk
    }
    public static let defaults = RulesConfig()
}
