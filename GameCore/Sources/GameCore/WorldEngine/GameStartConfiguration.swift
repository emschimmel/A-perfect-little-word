import Foundation

public struct GameStartConfiguration: Sendable, Equatable {
    public var startHouses: Int
    public var startAdultsPerHouse: Int
    public var extraHouseRandomOccupations: [Skill]

    public var startHouseLevel: Int
    public var startBuildingLevel: Int
    public var startMainLevel: Int

    public var startTradeSkill: Int
    public var startBuildingSkill: Int

    public var startFoodPerHouse: Int?
    public var startMainFood: Int
    public var startHouseBudget: Int?
    public var startWoodPerHouse: Int
    public var startStonePerHouse: Int
    public var startIronPerHouse: Int
    public var startGoodsPerHouse: Int
    public var startNailsPerHouse: Int
    public var startBricksPerHouse: Int
    public var startWoolPerHouse: Int

    public var startFarms: Int
    public var startFarmType: FarmType
    public var startMarkets: Int
    public var startObjectsPerKind: Int
    public var startCoopHens: Int
    public var startCollapseAfterDays: Int

    public init(
        startHouses: Int = 2,
        startAdultsPerHouse: Int = 2,
        extraHouseRandomOccupations: [Skill] = [.buildingEfficiency, .farming, .woodGathering, .ironGathering, .stoneGathering, .hunting],
        startHouseLevel: Int = Balance.starterLevel,
        startBuildingLevel: Int = Balance.starterLevel,
        startMainLevel: Int = Balance.starterLevel,
        startTradeSkill: Int = Balance.starterTradeSkill,
        startBuildingSkill: Int = Balance.starterBuildingSkill,
        startFoodPerHouse: Int? = nil,
        startMainFood: Int = Balance.startFoodMainBuilding,
        startHouseBudget: Int? = nil,
        startWoodPerHouse: Int = 0,
        startStonePerHouse: Int = 0,
        startIronPerHouse: Int = 0,
        startGoodsPerHouse: Int = 0,
        startNailsPerHouse: Int = 0,
        startBricksPerHouse: Int = 0,
        startWoolPerHouse: Int = 0,
        startFarms: Int = 0,
        startFarmType: FarmType = .grain,
        startMarkets: Int = 1,
        startObjectsPerKind: Int = 4,
        startCoopHens: Int = 4,
        startCollapseAfterDays: Int = Balance.defaultCollapseAfterDays
    ) {
        self.startHouses = startHouses
        self.startAdultsPerHouse = startAdultsPerHouse
        self.extraHouseRandomOccupations = extraHouseRandomOccupations
        self.startHouseLevel = startHouseLevel
        self.startBuildingLevel = startBuildingLevel
        self.startMainLevel = startMainLevel
        self.startTradeSkill = startTradeSkill
        self.startBuildingSkill = startBuildingSkill
        self.startFoodPerHouse = startFoodPerHouse
        self.startMainFood = startMainFood
        self.startHouseBudget = startHouseBudget
        self.startWoodPerHouse = startWoodPerHouse
        self.startStonePerHouse = startStonePerHouse
        self.startIronPerHouse = startIronPerHouse
        self.startGoodsPerHouse = startGoodsPerHouse
        self.startNailsPerHouse = startNailsPerHouse
        self.startBricksPerHouse = startBricksPerHouse
        self.startWoolPerHouse = startWoolPerHouse
        self.startFarms = startFarms
        self.startFarmType = startFarmType
        self.startMarkets = startMarkets
        self.startObjectsPerKind = startObjectsPerKind
        self.startCoopHens = startCoopHens
        self.startCollapseAfterDays = startCollapseAfterDays
    }

    public static let standard = GameStartConfiguration()
}
