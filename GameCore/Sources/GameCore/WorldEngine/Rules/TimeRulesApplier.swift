import Shared

enum TimeRulesApplier {
    static func apply(_ config: TimeAndCalendarConfig) {
        applyFair(config.fair)
        Balance.minutesPerDay = config.day.minutesPerDay
        Balance.realSecondsPerDay = config.day.realSecondsPerDay
        Balance.sunriseMinute = config.day.sunriseMinute
        Balance.sunsetMinute = config.day.sunsetMinute
        Balance.workStartMinute = config.day.workStartMinute
        Balance.bridgeOpenMinutes = config.day.bridgeOpenMinutes
        Balance.bridgeTransitionMinutes = config.day.bridgeTransitionMinutes
        Balance.departureMinute = config.day.departureMinute
        Balance.daysPerSeason = config.season_and_weather.daysPerSeason
        Balance.weatherChangeMinutes = config.season_and_weather.weatherChangeMinutes
        Balance.firstWeatherChangeMinute = config.season_and_weather.firstWeatherChangeMinute
        Balance.nightTemperatureOffset = config.season_and_weather.nightTemperatureOffset
        Balance.rainChance = config.season_and_weather.rainChance
        Balance.stormChance = config.season_and_weather.stormChance
        Balance.snowChance = config.season_and_weather.snowChance
        Balance.heatwaveChance = config.season_and_weather.heatwaveChance
        Balance.slipChanceAtMinusTen = config.season_and_weather.slipChanceAtMinusTen
        Balance.slipFreeTemperature = config.season_and_weather.slipFreeTemperature
        Balance.slipMaxTemperature = config.season_and_weather.slipMaxTemperature
        Balance.slipTravelDelayMinutes = config.season_and_weather.slipTravelDelayMinutes
        Balance.winterDepartureMarginMinutes = config.season_and_weather.winterDepartureMarginMinutes
    }

    static func applyFair(_ config: FairCalendarConfig) {
        Balance.fairDays = config.days
        Balance.fairOpenMinute = config.openMinute
        Balance.fairCloseMinute = config.closeMinute
        Balance.fairSouvenirInitialPrice = config.souvenirInitialPrice
        Balance.fairAdmissionPrice = config.admissionPrice
        Balance.fairMoodEndMinute = config.moodEndMinute
        Balance.fairChildLearningBonus = config.childLearningBonus
        Balance.fairAdultWorkBonus = config.adultWorkBonus
        Balance.fairSouvenirCarryDays = config.souvenirCarryDays
        Balance.fairChildInitiativeWeight = config.childInitiativeWeight
        Balance.fairSouvenirPurchaseChance = config.souvenirPurchaseChance
        Balance.fairFoodStaffPayment = config.foodStaffPayment
        Balance.fairResidentRideMinutes = config.residentRideMinutes
        Balance.fairMinimumResidents = config.minimumResidents
        Balance.fairSecondStallVisitorThreshold = config.secondStallVisitorThreshold
    }
}
