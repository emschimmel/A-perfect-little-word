import Shared

enum QueenRulesApplier {
    static func apply(_ config: QueenConfig) {
        Balance.queenRoomMinimumMinutes = config.movement.queenRoomMinimumMinutes
        Balance.queenRoomMaximumMinutes = config.movement.queenRoomMaximumMinutes
        Balance.queenPurchaseChance = config.shopping.queenPurchaseChance
        Balance.queenShoppingBeforeClose = config.shopping.queenShoppingBeforeClose
        Balance.queenFoodPerDay = config.shopping.queenFoodPerDay
        Balance.queenEconomicAdultWorkProxy = config.economy.queenEconomicAdultWorkProxy
        Balance.queenEconomicChildWorkProxy = config.economy.queenEconomicChildWorkProxy
        Balance.queenEconomicInvestedDayWeight = config.economy.queenEconomicInvestedDayWeight
        Balance.queenEconomicBirthBonus = config.economy.queenEconomicBirthBonus
        Balance.queenEconomicHighRiskStep = config.economy.risk.queenEconomicHighRiskStep
        Balance.queenSurvivalScore = config.scoring.queenSurvivalScore
        Balance.queenHouseholdScore = config.scoring.queenHouseholdScore
        Balance.queenVillageScore = config.scoring.queenVillageScore
        Balance.queenBreakfastMinute = config.general.queenBreakfastMinute
        Balance.queenEarliestDepartureMinute = config.general.queenEarliestDepartureMinute
        Balance.queenBedtimeMinute = config.general.queenBedtimeMinute
        Balance.queenDinnerEndMinute = config.general.queenDinnerEndMinute
        Balance.queenArrivalBeforeClose = config.general.queenArrivalBeforeClose
    }
}
