import Foundation

public struct QueenMovementConfig: Codable, Sendable, Equatable {
    public var queenRoomMinimumMinutes: Int
    public var queenRoomMaximumMinutes: Int

    public init(queenRoomMinimumMinutes: Int = 60, queenRoomMaximumMinutes: Int = 120) {
        self.queenRoomMinimumMinutes = queenRoomMinimumMinutes
        self.queenRoomMaximumMinutes = queenRoomMaximumMinutes
    }
    public static let defaults = QueenMovementConfig()
}

public struct QueenShoppingConfig: Codable, Sendable, Equatable {
    public var queenPurchaseChance: Double
    public var queenShoppingBeforeClose: Int
    public var queenFoodPerDay: Int

    public init(queenPurchaseChance: Double = 0.75, queenShoppingBeforeClose: Int = 10, queenFoodPerDay: Int = 20) {
        self.queenPurchaseChance = queenPurchaseChance
        self.queenShoppingBeforeClose = queenShoppingBeforeClose
        self.queenFoodPerDay = queenFoodPerDay
    }
    public static let defaults = QueenShoppingConfig()
}

public struct QueenEconomyRiskConfig: Codable, Sendable, Equatable {
    public var queenEconomicHighRiskStep: Int

    public init(queenEconomicHighRiskStep: Int = 5) {
        self.queenEconomicHighRiskStep = queenEconomicHighRiskStep
    }
    public static let defaults = QueenEconomyRiskConfig()
}

public struct QueenEconomyConfig: Codable, Sendable, Equatable {
    public var queenEconomicAdultWorkProxy: Int
    public var queenEconomicChildWorkProxy: Int
    public var queenEconomicInvestedDayWeight: Int
    public var queenEconomicBirthBonus: Double
    public var risk: QueenEconomyRiskConfig

    public init(queenEconomicAdultWorkProxy: Int = 10, queenEconomicChildWorkProxy: Int = 15, queenEconomicInvestedDayWeight: Int = 2, queenEconomicBirthBonus: Double = 0.1, risk: QueenEconomyRiskConfig = .defaults) {
        self.queenEconomicAdultWorkProxy = queenEconomicAdultWorkProxy
        self.queenEconomicChildWorkProxy = queenEconomicChildWorkProxy
        self.queenEconomicInvestedDayWeight = queenEconomicInvestedDayWeight
        self.queenEconomicBirthBonus = queenEconomicBirthBonus
        self.risk = risk
    }
    public static let defaults = QueenEconomyConfig()
}

public struct QueenScoringConfig: Codable, Sendable, Equatable {
    public var queenSurvivalScore: Int
    public var queenHouseholdScore: Int
    public var queenVillageScore: Int

    public init(queenSurvivalScore: Int = 4, queenHouseholdScore: Int = 2, queenVillageScore: Int = 3) {
        self.queenSurvivalScore = queenSurvivalScore
        self.queenHouseholdScore = queenHouseholdScore
        self.queenVillageScore = queenVillageScore
    }
    public static let defaults = QueenScoringConfig()
}

public struct QueenGeneralConfig: Codable, Sendable, Equatable {
    public var queenBreakfastMinute: Int
    public var queenEarliestDepartureMinute: Int
    public var queenBedtimeMinute: Int
    public var queenDinnerEndMinute: Int
    public var queenArrivalBeforeClose: Int

    public init(queenBreakfastMinute: Int = 420, queenEarliestDepartureMinute: Int = 450, queenBedtimeMinute: Int = 1320, queenDinnerEndMinute: Int = 1110, queenArrivalBeforeClose: Int = 60) {
        self.queenBreakfastMinute = queenBreakfastMinute
        self.queenEarliestDepartureMinute = queenEarliestDepartureMinute
        self.queenBedtimeMinute = queenBedtimeMinute
        self.queenDinnerEndMinute = queenDinnerEndMinute
        self.queenArrivalBeforeClose = queenArrivalBeforeClose
    }
    public static let defaults = QueenGeneralConfig()
}

public struct QueenConfig: Codable, Sendable, Equatable {
    public var movement: QueenMovementConfig
    public var shopping: QueenShoppingConfig
    public var economy: QueenEconomyConfig
    public var scoring: QueenScoringConfig
    public var general: QueenGeneralConfig

    public init(movement: QueenMovementConfig = .defaults, shopping: QueenShoppingConfig = .defaults, economy: QueenEconomyConfig = .defaults, scoring: QueenScoringConfig = .defaults, general: QueenGeneralConfig = .defaults) {
        self.movement = movement
        self.shopping = shopping
        self.economy = economy
        self.scoring = scoring
        self.general = general
    }
    public static let defaults = QueenConfig()
}
