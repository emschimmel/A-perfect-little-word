import Foundation

public struct ChickenCoopConfig: Codable, Sendable, Equatable {
    public var coopStarterHens: Int
    public var extraCoopStarterHens: Int
    public var maximumChickenCoopCount: Int
    public var coopAnimalCapacity: Int
    public var chickenNestVisitMinutes: Int
    public var chickenNestBoxes: Int

    public init(coopStarterHens: Int = 4, extraCoopStarterHens: Int = 3, maximumChickenCoopCount: Int = 6, coopAnimalCapacity: Int = 15, chickenNestVisitMinutes: Int = 30, chickenNestBoxes: Int = 4) {
        self.coopStarterHens = coopStarterHens
        self.extraCoopStarterHens = extraCoopStarterHens
        self.maximumChickenCoopCount = maximumChickenCoopCount
        self.coopAnimalCapacity = coopAnimalCapacity
        self.chickenNestVisitMinutes = chickenNestVisitMinutes
        self.chickenNestBoxes = chickenNestBoxes
    }
    public static let defaults = ChickenCoopConfig()
}

public struct ChickenChickensConfig: Codable, Sendable, Equatable {
    public var chickenGroupMaximum: Int
    public var chickenFamilyProximity: Int
    public var chickenMoveMaxInterval: Int
    public var chickenForageRadius: Int
    public var chickMaturityDays: Int

    public init(chickenGroupMaximum: Int = 3, chickenFamilyProximity: Int = 1, chickenMoveMaxInterval: Int = 120, chickenForageRadius: Int = 3, chickMaturityDays: Int = 7) {
        self.chickenGroupMaximum = chickenGroupMaximum
        self.chickenFamilyProximity = chickenFamilyProximity
        self.chickenMoveMaxInterval = chickenMoveMaxInterval
        self.chickenForageRadius = chickenForageRadius
        self.chickMaturityDays = chickMaturityDays
    }
    public static let defaults = ChickenChickensConfig()
}

public struct ChickenEggsConfig: Codable, Sendable, Equatable {
    public var eggLayChance: Double
    public var broodyChance: Double
    public var broodDays: Int
    public var eggsPerCollection: Int

    public init(eggLayChance: Double = 0.33, broodyChance: Double = 0.1, broodDays: Int = 3, eggsPerCollection: Int = 4) {
        self.eggLayChance = eggLayChance
        self.broodyChance = broodyChance
        self.broodDays = broodDays
        self.eggsPerCollection = eggsPerCollection
    }
    public static let defaults = ChickenEggsConfig()
}

public struct ChickenConfig: Codable, Sendable, Equatable {
    public var coop: ChickenCoopConfig
    public var chickens: ChickenChickensConfig
    public var eggs: ChickenEggsConfig

    public init(coop: ChickenCoopConfig = .defaults, chickens: ChickenChickensConfig = .defaults, eggs: ChickenEggsConfig = .defaults) {
        self.coop = coop
        self.chickens = chickens
        self.eggs = eggs
    }
    public static let defaults = ChickenConfig()
}
