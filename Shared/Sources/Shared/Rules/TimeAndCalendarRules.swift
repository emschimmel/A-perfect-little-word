import Foundation

public struct TimeAndCalendarDayConfig: Codable, Sendable, Equatable {
    public var minutesPerDay: Int
    public var realSecondsPerDay: Double
    public var sunriseMinute: Int
    public var sunsetMinute: Int
    public var workStartMinute: Int
    public var bridgeOpenMinutes: Int
    public var bridgeTransitionMinutes: Int
    public var departureMinute: Int

    public init(minutesPerDay: Int = 1440, realSecondsPerDay: Double = 900.0, sunriseMinute: Int = 420, sunsetMinute: Int = 1140, workStartMinute: Int = 420, bridgeOpenMinutes: Int = 60, bridgeTransitionMinutes: Int = 1, departureMinute: Int = 390) {
        self.minutesPerDay = minutesPerDay
        self.realSecondsPerDay = realSecondsPerDay
        self.sunriseMinute = sunriseMinute
        self.sunsetMinute = sunsetMinute
        self.workStartMinute = workStartMinute
        self.bridgeOpenMinutes = bridgeOpenMinutes
        self.bridgeTransitionMinutes = bridgeTransitionMinutes
        self.departureMinute = departureMinute
    }
    public static let defaults = TimeAndCalendarDayConfig()
}

public struct TimeAndCalendarSeasonAndWeatherConfig: Codable, Sendable, Equatable {
    public var daysPerSeason: Int
    public var weatherChangeMinutes: Int
    public var firstWeatherChangeMinute: Int
    public var nightTemperatureOffset: Int
    public var rainChance: Double
    public var stormChance: Double
    public var snowChance: Double
    public var heatwaveChance: Double
    public var slipChanceAtMinusTen: Double
    public var slipFreeTemperature: Int
    public var slipMaxTemperature: Int
    public var slipTravelDelayMinutes: Int
    public var winterDepartureMarginMinutes: Int

    public init(daysPerSeason: Int = 20, weatherChangeMinutes: Int = 360, firstWeatherChangeMinute: Int = 180, nightTemperatureOffset: Int = -10, rainChance: Double = 0.2, stormChance: Double = 0.05, snowChance: Double = 0.2, heatwaveChance: Double = 0.2, slipChanceAtMinusTen: Double = 0.75, slipFreeTemperature: Int = 0, slipMaxTemperature: Int = -10, slipTravelDelayMinutes: Int = 3, winterDepartureMarginMinutes: Int = 5) {
        self.daysPerSeason = daysPerSeason
        self.weatherChangeMinutes = weatherChangeMinutes
        self.firstWeatherChangeMinute = firstWeatherChangeMinute
        self.nightTemperatureOffset = nightTemperatureOffset
        self.rainChance = rainChance
        self.stormChance = stormChance
        self.snowChance = snowChance
        self.heatwaveChance = heatwaveChance
        self.slipChanceAtMinusTen = slipChanceAtMinusTen
        self.slipFreeTemperature = slipFreeTemperature
        self.slipMaxTemperature = slipMaxTemperature
        self.slipTravelDelayMinutes = slipTravelDelayMinutes
        self.winterDepartureMarginMinutes = winterDepartureMarginMinutes
    }
    public static let defaults = TimeAndCalendarSeasonAndWeatherConfig()
}

public struct TimeAndCalendarConfig: Codable, Sendable, Equatable {
    public var day: TimeAndCalendarDayConfig
    public var season_and_weather: TimeAndCalendarSeasonAndWeatherConfig

    public init(day: TimeAndCalendarDayConfig = .defaults, season_and_weather: TimeAndCalendarSeasonAndWeatherConfig = .defaults) {
        self.day = day
        self.season_and_weather = season_and_weather
    }
    public static let defaults = TimeAndCalendarConfig()
}
