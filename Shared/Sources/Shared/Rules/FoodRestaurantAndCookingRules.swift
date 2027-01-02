import Foundation

public struct FoodRestaurantAndCookingFoodRiskConfig: Codable, Sendable, Equatable {
    public var riskFoodTolerancePerLevel: Double
    public var riskBuildFoodTolerancePerLevel: Double
    public var riskJobFoodTolerancePerLevel: Double

    public init(riskFoodTolerancePerLevel: Double = 0.2, riskBuildFoodTolerancePerLevel: Double = 0.17, riskJobFoodTolerancePerLevel: Double = 0.15) {
        self.riskFoodTolerancePerLevel = riskFoodTolerancePerLevel
        self.riskBuildFoodTolerancePerLevel = riskBuildFoodTolerancePerLevel
        self.riskJobFoodTolerancePerLevel = riskJobFoodTolerancePerLevel
    }
    public static let defaults = FoodRestaurantAndCookingFoodRiskConfig()
}

public struct FoodRestaurantAndCookingFoodConfig: Codable, Sendable, Equatable {
    public var restaurantFoodPerHousehold: Int
    public var sheepFoodPerWool: Int
    public var foodDemandDays: Int
    public var adultLearningMaximumFoodDays: Int
    public var newAdultMovingFood: Int
    public var newAdultMoveMinimumRemainingFood: Int
    public var immigrantHouseFood: Int
    public var mouseFood: Int
    public var coopHenFood: Int
    public var coopFoodPerCollection: Int
    public var eggFood: Int
    public var newspaperNonFoodGiftReserve: Int
    public var childBreakfastFood: Int
    public var childDinnerFood: Int
    public var adultFoodPerDay: Int
    public var childFoodPerDay: Int
    public var startFoodDaysPerHouse: Int
    public var startFoodMainBuilding: Int
    public var risk: FoodRestaurantAndCookingFoodRiskConfig

    public init(restaurantFoodPerHousehold: Int = 200, sheepFoodPerWool: Int = 10, foodDemandDays: Int = 1, adultLearningMaximumFoodDays: Int = 2, newAdultMovingFood: Int = 100, newAdultMoveMinimumRemainingFood: Int = 0, immigrantHouseFood: Int = 1000, mouseFood: Int = 5, coopHenFood: Int = 20, coopFoodPerCollection: Int = 20, eggFood: Int = 5, newspaperNonFoodGiftReserve: Int = 1, childBreakfastFood: Int = 2, childDinnerFood: Int = 3, adultFoodPerDay: Int = 10, childFoodPerDay: Int = 5, startFoodDaysPerHouse: Int = 4, startFoodMainBuilding: Int = 100, risk: FoodRestaurantAndCookingFoodRiskConfig = .defaults) {
        self.restaurantFoodPerHousehold = restaurantFoodPerHousehold
        self.sheepFoodPerWool = sheepFoodPerWool
        self.foodDemandDays = foodDemandDays
        self.adultLearningMaximumFoodDays = adultLearningMaximumFoodDays
        self.newAdultMovingFood = newAdultMovingFood
        self.newAdultMoveMinimumRemainingFood = newAdultMoveMinimumRemainingFood
        self.immigrantHouseFood = immigrantHouseFood
        self.mouseFood = mouseFood
        self.coopHenFood = coopHenFood
        self.coopFoodPerCollection = coopFoodPerCollection
        self.eggFood = eggFood
        self.newspaperNonFoodGiftReserve = newspaperNonFoodGiftReserve
        self.childBreakfastFood = childBreakfastFood
        self.childDinnerFood = childDinnerFood
        self.adultFoodPerDay = adultFoodPerDay
        self.childFoodPerDay = childFoodPerDay
        self.startFoodDaysPerHouse = startFoodDaysPerHouse
        self.startFoodMainBuilding = startFoodMainBuilding
        self.risk = risk
    }
    public static let defaults = FoodRestaurantAndCookingFoodConfig()
}

public struct FoodRestaurantAndCookingMealsConfig: Codable, Sendable, Equatable {
    public var restaurantDinnerDurationMinutes: Int
    public var breakfastMinute: Int
    public var earliestHouseholdBreakfastMinute: Int
    public var householdBreakfastDuration: Int
    public var newspaperAcuteMissedMeals: Int
    public var dinnerMinute: Int
    public var dinnerEndMinute: Int
    public var dinnerOutdoorMinimumExclusiveCelsius: Int
    public var mealsPerDay: Int
    public var fatalMissedMeals: Int

    public init(restaurantDinnerDurationMinutes: Int = 60, breakfastMinute: Int = 360, earliestHouseholdBreakfastMinute: Int = 330, householdBreakfastDuration: Int = 30, newspaperAcuteMissedMeals: Int = 2, dinnerMinute: Int = 1080, dinnerEndMinute: Int = 1110, dinnerOutdoorMinimumExclusiveCelsius: Int = 0, mealsPerDay: Int = 2, fatalMissedMeals: Int = 4) {
        self.restaurantDinnerDurationMinutes = restaurantDinnerDurationMinutes
        self.breakfastMinute = breakfastMinute
        self.earliestHouseholdBreakfastMinute = earliestHouseholdBreakfastMinute
        self.householdBreakfastDuration = householdBreakfastDuration
        self.newspaperAcuteMissedMeals = newspaperAcuteMissedMeals
        self.dinnerMinute = dinnerMinute
        self.dinnerEndMinute = dinnerEndMinute
        self.dinnerOutdoorMinimumExclusiveCelsius = dinnerOutdoorMinimumExclusiveCelsius
        self.mealsPerDay = mealsPerDay
        self.fatalMissedMeals = fatalMissedMeals
    }
    public static let defaults = FoodRestaurantAndCookingMealsConfig()
}

public struct FoodRestaurantAndCookingRestaurantConfig: Codable, Sendable, Equatable {
    public var restaurantMinimumCookingLevel: Int
    public var restaurantDiningChance: Double
    public var restaurantRecentMoodDiningMultiplier: Double
    public var newspaperRestaurantChanceMultiplier: Double
    public var restaurantOpenMinute: Int
    public var restaurantCloseMinute: Int

    public init(restaurantMinimumCookingLevel: Int = 10, restaurantDiningChance: Double = 0.8, restaurantRecentMoodDiningMultiplier: Double = 1.1, newspaperRestaurantChanceMultiplier: Double = 1.25, restaurantOpenMinute: Int = 960, restaurantCloseMinute: Int = 1320) {
        self.restaurantMinimumCookingLevel = restaurantMinimumCookingLevel
        self.restaurantDiningChance = restaurantDiningChance
        self.restaurantRecentMoodDiningMultiplier = restaurantRecentMoodDiningMultiplier
        self.newspaperRestaurantChanceMultiplier = newspaperRestaurantChanceMultiplier
        self.restaurantOpenMinute = restaurantOpenMinute
        self.restaurantCloseMinute = restaurantCloseMinute
    }
    public static let defaults = FoodRestaurantAndCookingRestaurantConfig()
}

public struct FoodRestaurantAndCookingConfig: Codable, Sendable, Equatable {
    public var food: FoodRestaurantAndCookingFoodConfig
    public var meals: FoodRestaurantAndCookingMealsConfig
    public var restaurant: FoodRestaurantAndCookingRestaurantConfig

    public init(food: FoodRestaurantAndCookingFoodConfig = .defaults, meals: FoodRestaurantAndCookingMealsConfig = .defaults, restaurant: FoodRestaurantAndCookingRestaurantConfig = .defaults) {
        self.food = food
        self.meals = meals
        self.restaurant = restaurant
    }
    public static let defaults = FoodRestaurantAndCookingConfig()
}
