import Foundation

public struct StarterConfig: Codable, Sendable, Equatable {
    public var starterLevel: Int
    public var starterHouseCapacity: Int
    public var starterWorkerCapacity: Int
    public var starterCoinsPerAdult: Int
    public var starterTradeSkill: Int
    public var starterBuildingSkill: Int
    public var starterHousingTaxPerAdult: Int
    public var nameMaximumLength: Int
    public var initialObjectsPerKind: Int
    public var maximumObjectsPerKind: Int

    public init(starterLevel: Int = 1, starterHouseCapacity: Int = 2, starterWorkerCapacity: Int = 1, starterCoinsPerAdult: Int = 100, starterTradeSkill: Int = 10, starterBuildingSkill: Int = 5, starterHousingTaxPerAdult: Int = 1, nameMaximumLength: Int = 20, initialObjectsPerKind: Int = 4, maximumObjectsPerKind: Int = 50) {
        self.starterLevel = starterLevel
        self.starterHouseCapacity = starterHouseCapacity
        self.starterWorkerCapacity = starterWorkerCapacity
        self.starterCoinsPerAdult = starterCoinsPerAdult
        self.starterTradeSkill = starterTradeSkill
        self.starterBuildingSkill = starterBuildingSkill
        self.starterHousingTaxPerAdult = starterHousingTaxPerAdult
        self.nameMaximumLength = nameMaximumLength
        self.initialObjectsPerKind = initialObjectsPerKind
        self.maximumObjectsPerKind = maximumObjectsPerKind
    }
    public static let defaults = StarterConfig()
}
