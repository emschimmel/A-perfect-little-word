import Foundation

public enum MarketConfigurationError: Error {
    case invalidWorkErrandMaximumMinutes
}

public struct MarketAndEconomyMarketConfig: Codable, Sendable, Equatable {
    public var firstMarketCost: Int
    public var firstMarketWorkUnits: Int
    public var marketOfferSlots: Int
    public var marketPriorityKinds: [String]
    public var marketFoodReserveDays: Int
    public var basicMarketPrice: Int
    public var marketPriceScale: Int
    public var housingMarketLeadDays: Int
    public var workErrandMaximumMinutes: Int?

    public init(firstMarketCost: Int = 10, firstMarketWorkUnits: Int = 100, marketOfferSlots: Int = 10, marketPriorityKinds: [String] = [".food", ".wood", ".stone", ".iron"], marketFoodReserveDays: Int = 2, basicMarketPrice: Int = 10, marketPriceScale: Int = 100, housingMarketLeadDays: Int = 1, workErrandMaximumMinutes: Int? = 60) {
        self.firstMarketCost = firstMarketCost
        self.firstMarketWorkUnits = firstMarketWorkUnits
        self.marketOfferSlots = marketOfferSlots
        self.marketPriorityKinds = marketPriorityKinds
        self.marketFoodReserveDays = marketFoodReserveDays
        self.basicMarketPrice = basicMarketPrice
        self.marketPriceScale = marketPriceScale
        self.housingMarketLeadDays = housingMarketLeadDays
        self.workErrandMaximumMinutes = workErrandMaximumMinutes
    }
    public static let defaults = MarketAndEconomyMarketConfig()

    public func validate() throws {
        guard workErrandMaximumMinutes.map({ (1...60).contains($0) }) != false else {
            throw MarketConfigurationError.invalidWorkErrandMaximumMinutes
        }
    }
}

public struct MarketAndEconomyPricesConfig: Codable, Sendable, Equatable {
    public var restaurantMealPricePerPerson: Int
    public var feastMealPricePerPerson: Int
    public var toolBasePrice: Int
    public var furnitureBasePrice: Int
    public var nailBasePrice: Int
    public var decorationBasePrice: Int
    public var brickBasePrice: Int
    public var fenceBasePrice: Int
    public var grindingStoneBasePrice: Int

    public init(restaurantMealPricePerPerson: Int = 50, feastMealPricePerPerson: Int = 50, toolBasePrice: Int = 300, furnitureBasePrice: Int = 300, nailBasePrice: Int = 200, decorationBasePrice: Int = 100, brickBasePrice: Int = 300, fenceBasePrice: Int = 100, grindingStoneBasePrice: Int = 500) {
        self.restaurantMealPricePerPerson = restaurantMealPricePerPerson
        self.feastMealPricePerPerson = feastMealPricePerPerson
        self.toolBasePrice = toolBasePrice
        self.furnitureBasePrice = furnitureBasePrice
        self.nailBasePrice = nailBasePrice
        self.decorationBasePrice = decorationBasePrice
        self.brickBasePrice = brickBasePrice
        self.fenceBasePrice = fenceBasePrice
        self.grindingStoneBasePrice = grindingStoneBasePrice
    }
    public static let defaults = MarketAndEconomyPricesConfig()
}

public struct MarketAndEconomyTaxAndWagesConfig: Codable, Sendable, Equatable {
    public var foodWage: Int
    public var chestCoins: Int
    public var constructionCoinsPerLevel: Int
    public var immigrantHouseCoins: Int

    public init(foodWage: Int = 15, chestCoins: Int = 1000, constructionCoinsPerLevel: Int = 10, immigrantHouseCoins: Int = 1000) {
        self.foodWage = foodWage
        self.chestCoins = chestCoins
        self.constructionCoinsPerLevel = constructionCoinsPerLevel
        self.immigrantHouseCoins = immigrantHouseCoins
    }
    public static let defaults = MarketAndEconomyTaxAndWagesConfig()
}

public struct MarketAndEconomyConfig: Codable, Sendable, Equatable {
    public var market: MarketAndEconomyMarketConfig
    public var prices: MarketAndEconomyPricesConfig
    public var tax_and_wages: MarketAndEconomyTaxAndWagesConfig

    public init(market: MarketAndEconomyMarketConfig = .defaults, prices: MarketAndEconomyPricesConfig = .defaults, tax_and_wages: MarketAndEconomyTaxAndWagesConfig = .defaults) {
        self.market = market
        self.prices = prices
        self.tax_and_wages = tax_and_wages
    }
    public static let defaults = MarketAndEconomyConfig()
}
