import Shared

enum FoodRulesApplier {
    static func apply(_ config: FoodRestaurantAndCookingConfig) {
        Balance.restaurantFoodPerHousehold = config.food.restaurantFoodPerHousehold
        Balance.sheepFoodPerWool = config.food.sheepFoodPerWool
        Balance.foodDemandDays = config.food.foodDemandDays
        Balance.adultLearningMaximumFoodDays = config.food.adultLearningMaximumFoodDays
        Balance.newAdultMovingFood = config.food.newAdultMovingFood
        Balance.newAdultMoveMinimumRemainingFood = config.food.newAdultMoveMinimumRemainingFood
        Balance.immigrantHouseFood = config.food.immigrantHouseFood
        Balance.mouseFood = config.food.mouseFood
        Balance.coopHenFood = config.food.coopHenFood
        Balance.coopFoodPerCollection = config.food.coopFoodPerCollection
        Balance.eggFood = config.food.eggFood
        Balance.newspaperNonFoodGiftReserve = config.food.newspaperNonFoodGiftReserve
        Balance.childBreakfastFood = config.food.childBreakfastFood
        Balance.childDinnerFood = config.food.childDinnerFood
        Balance.adultFoodPerDay = config.food.adultFoodPerDay
        Balance.childFoodPerDay = config.food.childFoodPerDay
        Balance.startFoodDaysPerHouse = config.food.startFoodDaysPerHouse
        Balance.startFoodMainBuilding = config.food.startFoodMainBuilding
        Balance.riskFoodTolerancePerLevel = config.food.risk.riskFoodTolerancePerLevel
        Balance.riskBuildFoodTolerancePerLevel = config.food.risk.riskBuildFoodTolerancePerLevel
        Balance.riskJobFoodTolerancePerLevel = config.food.risk.riskJobFoodTolerancePerLevel
        Balance.restaurantDinnerDurationMinutes = config.meals.restaurantDinnerDurationMinutes
        Balance.breakfastMinute = config.meals.breakfastMinute
        Balance.earliestHouseholdBreakfastMinute = config.meals.earliestHouseholdBreakfastMinute
        Balance.householdBreakfastDuration = config.meals.householdBreakfastDuration
        Balance.newspaperAcuteMissedMeals = config.meals.newspaperAcuteMissedMeals
        Balance.dinnerMinute = config.meals.dinnerMinute
        Balance.dinnerEndMinute = config.meals.dinnerEndMinute
        Balance.dinnerOutdoorMinimumExclusiveCelsius = config.meals.dinnerOutdoorMinimumExclusiveCelsius
        Balance.mealsPerDay = config.meals.mealsPerDay
        Balance.fatalMissedMeals = config.meals.fatalMissedMeals
        Balance.restaurantMinimumCookingLevel = config.restaurant.restaurantMinimumCookingLevel
        Balance.restaurantDiningChance = config.restaurant.restaurantDiningChance
        Balance.restaurantRecentMoodDiningMultiplier = config.restaurant.restaurantRecentMoodDiningMultiplier
        Balance.newspaperRestaurantChanceMultiplier = config.restaurant.newspaperRestaurantChanceMultiplier
        Balance.restaurantOpenMinute = config.restaurant.restaurantOpenMinute
        Balance.restaurantCloseMinute = config.restaurant.restaurantCloseMinute
    }
}
