import Foundation
import Shared

enum MarketRulesApplier {
    static func apply(_ config: MarketAndEconomyConfig) {
        Balance.firstMarketCost = config.market.firstMarketCost
        Balance.firstMarketWorkUnits = config.market.firstMarketWorkUnits
        Balance.marketOfferSlots = config.market.marketOfferSlots
        let mapped = config.market.marketPriorityKinds.compactMap { raw -> ResourceKind? in
            let key = raw.trimmingCharacters(in: CharacterSet(charactersIn: "."))
            return ResourceKind(rawValue: key)
        }
        if !mapped.isEmpty { Balance.marketPriorityKinds = mapped }
        Balance.marketFoodReserveDays = config.market.marketFoodReserveDays
        Balance.basicMarketPrice = config.market.basicMarketPrice
        Balance.marketPriceScale = config.market.marketPriceScale
        Balance.housingMarketLeadDays = config.market.housingMarketLeadDays
        Balance.workErrandMaximumMinutes = config.market.workErrandMaximumMinutes ?? 60
        Balance.restaurantMealPricePerPerson = config.prices.restaurantMealPricePerPerson
        Balance.feastMealPricePerPerson = config.prices.feastMealPricePerPerson
        Balance.toolBasePrice = config.prices.toolBasePrice
        Balance.furnitureBasePrice = config.prices.furnitureBasePrice
        Balance.nailBasePrice = config.prices.nailBasePrice
        Balance.decorationBasePrice = config.prices.decorationBasePrice
        Balance.brickBasePrice = config.prices.brickBasePrice
        Balance.fenceBasePrice = config.prices.fenceBasePrice
        Balance.grindingStoneBasePrice = config.prices.grindingStoneBasePrice
        Balance.foodWage = config.tax_and_wages.foodWage
        Balance.chestCoins = config.tax_and_wages.chestCoins
        Balance.constructionCoinsPerLevel = config.tax_and_wages.constructionCoinsPerLevel
        Balance.immigrantHouseCoins = config.tax_and_wages.immigrantHouseCoins
    }
}
