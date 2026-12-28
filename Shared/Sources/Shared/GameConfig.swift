import Foundation
import Yams

public struct GameConfig: Codable, Sendable, Equatable {
    public var global: GlobalSettings
    public var difficulties: DifficultyPresets

    public init(global: GlobalSettings = .init(), difficulties: DifficultyPresets = .init()) {
        self.global = global
        self.difficulties = difficulties
    }

    public func resolvedDifficulty(_ name: String? = nil) -> StartValues {
        let key = name ?? global.defaultDifficulty
        return difficulties.resolved(key)
    }

    public static func load(from url: URL) throws -> GameConfig {
        let text = try String(contentsOf: url, encoding: .utf8)
        return try load(yaml: text)
    }

    public static func load(yaml: String) throws -> GameConfig {
        let decoder = YAMLDecoder()
        return try decoder.decode(GameConfig.self, from: yaml)
    }

    public static func loadBundled(resource: String = "game-config", withExtension ext: String = "yml") throws -> GameConfig {
        guard let url = Bundle.module.url(forResource: resource, withExtension: ext) else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try load(from: url)
    }

    public static func loadBalance(yaml: String) throws -> RulesConfig {
        let decoder = YAMLDecoder()
        let config = try decoder.decode(RulesConfig.self, from: yaml)
        try config.time_and_calendar.fair.validate(
            minutesPerDay: config.time_and_calendar.day.minutesPerDay,
            daysPerSeason: config.time_and_calendar.season_and_weather.daysPerSeason)
        return config
    }

    /// Loads complete, split rule domains from the bundle.
    public static func loadBundledBalance(subdirectory: String = "rules") throws -> RulesConfig {
        guard let urls = Bundle.module.urls(forResourcesWithExtension: "yml", subdirectory: subdirectory), !urls.isEmpty else {
            throw CocoaError(.fileNoSuchFile)
        }
        var merged = ""
        for url in urls.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            merged += "\n" + (try String(contentsOf: url, encoding: .utf8))
        }
        return try loadBalance(yaml: merged)
    }

    /// Loads only the active fair settings, without applying other rule domains.
    public static func loadBundledFairCalendar(
        subdirectory: String = "rules",
        minutesPerDay: Int = TimeAndCalendarDayConfig.defaults.minutesPerDay,
        daysPerSeason: Int = TimeAndCalendarSeasonAndWeatherConfig.defaults.daysPerSeason
    ) throws -> FairCalendarConfig {
        guard let url = Bundle.module.url(forResource: "time-and-calendar", withExtension: "yml", subdirectory: subdirectory) else {
            throw CocoaError(.fileNoSuchFile)
        }
        let bundle = try YAMLDecoder().decode(BundledFairRules.self, from: String(contentsOf: url, encoding: .utf8))
        let fair = bundle.time_and_calendar.fair
        try fair.validate(minutesPerDay: minutesPerDay, daysPerSeason: daysPerSeason)
        return fair
    }
}

private struct StrictKey: CodingKey {
    var stringValue: String
    var intValue: Int? { nil }
    init?(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { return nil }
}

private func requireOnly(_ name: String, in decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: StrictKey.self)
    guard container.allKeys.count == 1, container.allKeys.first?.stringValue == name else {
        throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath,
            debugDescription: "Expected only '\(name)' in bundled fair rules."))
    }
}

private struct BundledFairRules: Decodable {
    let time_and_calendar: Calendar
    init(from decoder: Decoder) throws {
        try requireOnly("time_and_calendar", in: decoder)
        let container = try decoder.container(keyedBy: StrictKey.self)
        time_and_calendar = try container.decode(Calendar.self, forKey: StrictKey(stringValue: "time_and_calendar")!)
    }
    struct Calendar: Decodable {
        let fair: FairCalendarConfig
        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: StrictKey.self)
            let allowed = Set(["day", "season_and_weather", "fair"])
            guard Set(container.allKeys.map(\.stringValue)).isSubset(of: allowed) else {
                throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath,
                    debugDescription: "Unexpected key in bundled time and calendar rules."))
            }
            fair = try container.decode(FairCalendarConfig.self, forKey: StrictKey(stringValue: "fair")!)
        }
    }
}

public struct GlobalSettings: Codable, Sendable, Equatable {
    public var app: AppSettings
    public var visitorDefaults: VisitorDefaults?
    public var names: NameLists?

    public var language: String { app.language }
    public var defaultDifficulty: String { app.defaultDifficulty }

    enum CodingKeys: String, CodingKey {
        case app
        case visitorDefaults = "visitor_defaults"
        case names
    }

    public init(app: AppSettings = .init(), visitorDefaults: VisitorDefaults? = .defaults, names: NameLists? = .defaults) {
        self.app = app
        self.visitorDefaults = visitorDefaults
        self.names = names
    }
}

public struct AppSettings: Codable, Sendable, Equatable {
    public var language: String
    public var defaultDifficulty: String

    enum CodingKeys: String, CodingKey {
        case language
        case defaultDifficulty = "default_difficulty"
    }

    public init(language: String = "dutch", defaultDifficulty: String = "laag") {
        self.language = language
        self.defaultDifficulty = defaultDifficulty
    }
}

public struct VisitorDefaults: Codable, Sendable, Equatable {
    public var name: String
    public var sex: String
    public var skin: String
    public var hair: String
    public var clothes: String

    public init(name: String = "Alex", sex: String = "female", skin: String = "light", hair: String = "brown", clothes: String = "blue") {
        self.name = name
        self.sex = sex
        self.skin = skin
        self.hair = hair
        self.clothes = clothes
    }

    public static let defaults = VisitorDefaults()
}

public struct NameLists: Codable, Sendable, Equatable {
    public var male: [String]
    public var female: [String]
    public var roosters: [String]
    public var hens: [String]

    public init(male: [String] = [], female: [String] = [], roosters: [String] = [], hens: [String] = []) {
        self.male = male
        self.female = female
        self.roosters = roosters
        self.hens = hens
    }

    /// Lege fallback; de echte bron is `game-config.yml`.
    public static let defaults = NameLists()
}

public struct DifficultyPresets: Codable, Sendable, Equatable {
    public var `default`: StartValues
    public var laag: StartValuesPatch?
    public var middel: StartValuesPatch?
    public var hoog: StartValuesPatch?

    public init(`default`: StartValues = .defaults, laag: StartValuesPatch? = .empty, middel: StartValuesPatch? = .empty, hoog: StartValuesPatch? = .empty) {
        self.default = `default`
        self.laag = laag
        self.middel = middel
        self.hoog = hoog
    }

    public func patch(for name: String) -> StartValuesPatch? {
        switch name {
        case "laag": return laag
        case "middel": return middel
        case "hoog": return hoog
        default: return nil
        }
    }

    public func resolved(_ name: String) -> StartValues {
        guard let patch = patch(for: name) else { return `default` }
        return `default`.applying(patch)
    }
}

public struct SimulationSettings: Codable, Sendable, Equatable {
    public var seeds: [Int]?
    public var risks: [Int]?
    public var days: Int?
    public init(seeds: [Int]? = nil, risks: [Int]? = nil, days: Int? = nil) { self.seeds = seeds; self.risks = risks; self.days = days }
}
public struct PopulationSettings: Codable, Sendable, Equatable {
    public var startHouses: Int?
    public var startAdultsPerHouse: Int?
    public var extraHouseRandomOccupations: [String]?
    enum CodingKeys: String, CodingKey { case startHouses = "start_houses"; case startAdultsPerHouse = "start_adults_per_house"; case extraHouseRandomOccupations = "extra_house_random_occupations" }
    public init(startHouses: Int? = nil, startAdultsPerHouse: Int? = nil, extraHouseRandomOccupations: [String]? = nil) { self.startHouses = startHouses; self.startAdultsPerHouse = startAdultsPerHouse; self.extraHouseRandomOccupations = extraHouseRandomOccupations }
}
public struct LevelSettings: Codable, Sendable, Equatable {
    public var startHouseLevel: Int?
    public var startBuildingLevel: Int?
    public var startMainLevel: Int?
    enum CodingKeys: String, CodingKey { case startHouseLevel = "start_house_level"; case startBuildingLevel = "start_building_level"; case startMainLevel = "start_main_level" }
    public init(startHouseLevel: Int? = nil, startBuildingLevel: Int? = nil, startMainLevel: Int? = nil) { self.startHouseLevel = startHouseLevel; self.startBuildingLevel = startBuildingLevel; self.startMainLevel = startMainLevel }
}
public struct SkillSettings: Codable, Sendable, Equatable {
    public var startTradeSkill: Int?
    public var startBuildingSkill: Int?
    enum CodingKeys: String, CodingKey { case startTradeSkill = "start_trade_skill"; case startBuildingSkill = "start_building_skill" }
    public init(startTradeSkill: Int? = nil, startBuildingSkill: Int? = nil) { self.startTradeSkill = startTradeSkill; self.startBuildingSkill = startBuildingSkill }
}
public struct InventorySettings: Codable, Sendable, Equatable {
    public var startFoodPerHouse: Int?
    public var startMainFood: Int?
    public var startHouseBudget: Int?
    public var startWoodPerHouse: Int?
    public var startStonePerHouse: Int?
    public var startIronPerHouse: Int?
    public var startGoodsPerHouse: Int?
    public var startNailsPerHouse: Int?
    public var startBricksPerHouse: Int?
    public var startWoolPerHouse: Int?
    enum CodingKeys: String, CodingKey { case startFoodPerHouse = "start_food_per_house"; case startMainFood = "start_main_food"; case startHouseBudget = "start_house_budget"; case startWoodPerHouse = "start_wood_per_house"; case startStonePerHouse = "start_stone_per_house"; case startIronPerHouse = "start_iron_per_house"; case startGoodsPerHouse = "start_goods_per_house"; case startNailsPerHouse = "start_nails_per_house"; case startBricksPerHouse = "start_bricks_per_house"; case startWoolPerHouse = "start_wool_per_house" }
    public init(startFoodPerHouse: Int? = nil, startMainFood: Int? = nil, startHouseBudget: Int? = nil, startWoodPerHouse: Int? = nil, startStonePerHouse: Int? = nil, startIronPerHouse: Int? = nil, startGoodsPerHouse: Int? = nil, startNailsPerHouse: Int? = nil, startBricksPerHouse: Int? = nil, startWoolPerHouse: Int? = nil) {
        self.startFoodPerHouse = startFoodPerHouse; self.startMainFood = startMainFood; self.startHouseBudget = startHouseBudget; self.startWoodPerHouse = startWoodPerHouse; self.startStonePerHouse = startStonePerHouse; self.startIronPerHouse = startIronPerHouse; self.startGoodsPerHouse = startGoodsPerHouse; self.startNailsPerHouse = startNailsPerHouse; self.startBricksPerHouse = startBricksPerHouse; self.startWoolPerHouse = startWoolPerHouse
    }
}
public struct WorldStartSettings: Codable, Sendable, Equatable {
    public var startFarms: Int?
    public var startFarmType: String?
    public var startMarkets: Int?
    public var startObjectsPerKind: Int?
    public var startCoopHens: Int?
    public var startCollapseAfterDays: Int?
    enum CodingKeys: String, CodingKey { case startFarms = "start_farms"; case startFarmType = "start_farm_type"; case startMarkets = "start_markets"; case startObjectsPerKind = "start_objects_per_kind"; case startCoopHens = "start_coop_hens"; case startCollapseAfterDays = "start_collapse_after_days" }
    public init(startFarms: Int? = nil, startFarmType: String? = nil, startMarkets: Int? = nil, startObjectsPerKind: Int? = nil, startCoopHens: Int? = nil, startCollapseAfterDays: Int? = nil) { self.startFarms = startFarms; self.startFarmType = startFarmType; self.startMarkets = startMarkets; self.startObjectsPerKind = startObjectsPerKind; self.startCoopHens = startCoopHens; self.startCollapseAfterDays = startCollapseAfterDays }
}

public struct StartValues: Codable, Sendable, Equatable {
    public var simulation: SimulationSettings
    public var population: PopulationSettings
    public var levels: LevelSettings
    public var skills: SkillSettings
    public var inventory: InventorySettings
    public var world: WorldStartSettings

    public init(simulation: SimulationSettings = .init(), population: PopulationSettings = .init(), levels: LevelSettings = .init(), skills: SkillSettings = .init(), inventory: InventorySettings = .init(), world: WorldStartSettings = .init()) {
        self.simulation = simulation; self.population = population; self.levels = levels; self.skills = skills; self.inventory = inventory; self.world = world
    }

    public static let defaults = StartValues(
        simulation: .init(seeds: [101,102,103,104,105], risks: [0,3,6], days: 80),
        population: .init(startHouses: 2, startAdultsPerHouse: 2, extraHouseRandomOccupations: ["buildingEfficiency","farming","woodGathering","ironGathering","stoneGathering","hunting"]),
        levels: .init(startHouseLevel: 1, startBuildingLevel: 1, startMainLevel: 1),
        skills: .init(startTradeSkill: 10, startBuildingSkill: 5),
        inventory: .init(startFoodPerHouse: nil, startMainFood: 100, startHouseBudget: nil, startWoodPerHouse: 0, startStonePerHouse: 0, startIronPerHouse: 0, startGoodsPerHouse: 0, startNailsPerHouse: 0, startBricksPerHouse: 0, startWoolPerHouse: 0),
        world: .init(startFarms: 0, startFarmType: "grain", startMarkets: 1, startObjectsPerKind: 4, startCoopHens: 4, startCollapseAfterDays: 10)
    )

    // Flat accessors for existing call sites.
    public var seeds: [Int] { simulation.seeds ?? [] }
    public var risks: [Int] { simulation.risks ?? [] }
    public var days: Int { simulation.days ?? 80 }
    public var startHouses: Int { population.startHouses ?? 2 }
    public var startAdultsPerHouse: Int { population.startAdultsPerHouse ?? 2 }
    public var extraHouseRandomOccupations: [String] { population.extraHouseRandomOccupations ?? [] }
    public var startHouseLevel: Int { levels.startHouseLevel ?? 1 }
    public var startBuildingLevel: Int { levels.startBuildingLevel ?? 1 }
    public var startMainLevel: Int { levels.startMainLevel ?? 1 }
    public var startTradeSkill: Int { skills.startTradeSkill ?? 10 }
    public var startBuildingSkill: Int { skills.startBuildingSkill ?? 5 }
    public var startFoodPerHouse: Int? { inventory.startFoodPerHouse }
    public var startMainFood: Int { inventory.startMainFood ?? 100 }
    public var startHouseBudget: Int? { inventory.startHouseBudget }
    public var startWoodPerHouse: Int { inventory.startWoodPerHouse ?? 0 }
    public var startStonePerHouse: Int { inventory.startStonePerHouse ?? 0 }
    public var startIronPerHouse: Int { inventory.startIronPerHouse ?? 0 }
    public var startGoodsPerHouse: Int { inventory.startGoodsPerHouse ?? 0 }
    public var startNailsPerHouse: Int { inventory.startNailsPerHouse ?? 0 }
    public var startBricksPerHouse: Int { inventory.startBricksPerHouse ?? 0 }
    public var startWoolPerHouse: Int { inventory.startWoolPerHouse ?? 0 }
    public var startFarms: Int { world.startFarms ?? 0 }
    public var startFarmType: String { world.startFarmType ?? "grain" }
    public var startMarkets: Int { world.startMarkets ?? 1 }
    public var startObjectsPerKind: Int { world.startObjectsPerKind ?? 4 }
    public var startCoopHens: Int { world.startCoopHens ?? 4 }
    public var startCollapseAfterDays: Int { world.startCollapseAfterDays ?? 10 }

    public func applying(_ patch: StartValuesPatch) -> StartValues {
        var copy = self
        copy.simulation = .init(seeds: patch.simulation?.seeds ?? simulation.seeds, risks: patch.simulation?.risks ?? simulation.risks, days: patch.simulation?.days ?? simulation.days)
        copy.population = .init(startHouses: patch.population?.startHouses ?? population.startHouses, startAdultsPerHouse: patch.population?.startAdultsPerHouse ?? population.startAdultsPerHouse, extraHouseRandomOccupations: patch.population?.extraHouseRandomOccupations ?? population.extraHouseRandomOccupations)
        copy.levels = .init(startHouseLevel: patch.levels?.startHouseLevel ?? levels.startHouseLevel, startBuildingLevel: patch.levels?.startBuildingLevel ?? levels.startBuildingLevel, startMainLevel: patch.levels?.startMainLevel ?? levels.startMainLevel)
        copy.skills = .init(startTradeSkill: patch.skills?.startTradeSkill ?? skills.startTradeSkill, startBuildingSkill: patch.skills?.startBuildingSkill ?? skills.startBuildingSkill)
        copy.inventory = .init(startFoodPerHouse: patch.inventory?.startFoodPerHouse ?? inventory.startFoodPerHouse, startMainFood: patch.inventory?.startMainFood ?? inventory.startMainFood, startHouseBudget: patch.inventory?.startHouseBudget ?? inventory.startHouseBudget, startWoodPerHouse: patch.inventory?.startWoodPerHouse ?? inventory.startWoodPerHouse, startStonePerHouse: patch.inventory?.startStonePerHouse ?? inventory.startStonePerHouse, startIronPerHouse: patch.inventory?.startIronPerHouse ?? inventory.startIronPerHouse, startGoodsPerHouse: patch.inventory?.startGoodsPerHouse ?? inventory.startGoodsPerHouse, startNailsPerHouse: patch.inventory?.startNailsPerHouse ?? inventory.startNailsPerHouse, startBricksPerHouse: patch.inventory?.startBricksPerHouse ?? inventory.startBricksPerHouse, startWoolPerHouse: patch.inventory?.startWoolPerHouse ?? inventory.startWoolPerHouse)
        copy.world = .init(startFarms: patch.world?.startFarms ?? world.startFarms, startFarmType: patch.world?.startFarmType ?? world.startFarmType, startMarkets: patch.world?.startMarkets ?? world.startMarkets, startObjectsPerKind: patch.world?.startObjectsPerKind ?? world.startObjectsPerKind, startCoopHens: patch.world?.startCoopHens ?? world.startCoopHens, startCollapseAfterDays: patch.world?.startCollapseAfterDays ?? world.startCollapseAfterDays)
        return copy
    }
}

public struct StartValuesPatch: Codable, Sendable, Equatable {
    public var simulation: SimulationSettings?
    public var population: PopulationSettings?
    public var levels: LevelSettings?
    public var skills: SkillSettings?
    public var inventory: InventorySettings?
    public var world: WorldStartSettings?
    public init(simulation: SimulationSettings? = nil, population: PopulationSettings? = nil, levels: LevelSettings? = nil, skills: SkillSettings? = nil, inventory: InventorySettings? = nil, world: WorldStartSettings? = nil) {
        self.simulation = simulation; self.population = population; self.levels = levels; self.skills = skills; self.inventory = inventory; self.world = world
    }
    public static let empty = StartValuesPatch()
}
