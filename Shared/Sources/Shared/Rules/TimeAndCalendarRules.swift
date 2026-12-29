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

public struct FairCalendarConfig: Codable, Sendable, Equatable {
    public var days: Int
    public var openMinute: Int
    public var closeMinute: Int
    public var souvenirInitialPrice: Int
    public var admissionPrice: Int

    public init(days: Int = 7, openMinute: Int = 960, closeMinute: Int = 1320,
                souvenirInitialPrice: Int = 10, admissionPrice: Int = 100) {
        self.days = days
        self.openMinute = openMinute
        self.closeMinute = closeMinute
        self.souvenirInitialPrice = souvenirInitialPrice
        self.admissionPrice = admissionPrice
    }

    public static let defaults = FairCalendarConfig()

    private struct Key: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }
        init?(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { return nil }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: Key.self)
        let required = Set(["days", "openMinute", "closeMinute", "souvenirInitialPrice", "admissionPrice"])
        let keys = Set(container.allKeys.map(\.stringValue))
        guard keys == required else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath,
                debugDescription: "Fair requires days, openMinute, closeMinute, souvenirInitialPrice and admissionPrice."))
        }
        days = try container.decode(Int.self, forKey: Key(stringValue: "days")!)
        openMinute = try container.decode(Int.self, forKey: Key(stringValue: "openMinute")!)
        closeMinute = try container.decode(Int.self, forKey: Key(stringValue: "closeMinute")!)
        souvenirInitialPrice = try container.decode(Int.self, forKey: Key(stringValue: "souvenirInitialPrice")!)
        admissionPrice = try container.decode(Int.self, forKey: Key(stringValue: "admissionPrice")!)
    }

    private enum CodingKeys: String, CodingKey { case days, openMinute, closeMinute, souvenirInitialPrice, admissionPrice }

    public func validate(minutesPerDay: Int, daysPerSeason: Int) throws {
        guard days > 0, days < daysPerSeason else {
            throw FairCalendarError.invalidDays(days: days, daysPerSeason: daysPerSeason)
        }
        guard openMinute >= 0, openMinute < closeMinute, closeMinute <= minutesPerDay else {
            throw FairCalendarError.invalidHours(open: openMinute, close: closeMinute, minutesPerDay: minutesPerDay)
        }
        guard FairSouvenirPriceLimits.range.contains(souvenirInitialPrice) else {
            throw FairCalendarError.invalidSouvenirInitialPrice(souvenirInitialPrice)
        }
        guard admissionPrice >= 0 else {
            throw FairCalendarError.invalidAdmissionPrice(admissionPrice)
        }
    }
}

/// D-889/D-890: the player may set prices from free through 1,000 coins.
public enum FairSouvenirPriceLimits {
    public static let range = 0...1000
}

public enum FairCalendarError: Error, LocalizedError {
    case invalidDays(days: Int, daysPerSeason: Int)
    case invalidHours(open: Int, close: Int, minutesPerDay: Int)
    case invalidSouvenirInitialPrice(Int)
    case invalidAdmissionPrice(Int)

    public var errorDescription: String? {
        switch self {
        case let .invalidDays(days, season):
            return "Fair days (\(days)) must be positive and less than days per season (\(season)) to avoid the feast."
        case let .invalidHours(open, close, day):
            return "Fair hours must satisfy 0 <= open < close <= minutes per day; got \(open), \(close), \(day)."
        case let .invalidSouvenirInitialPrice(price):
            return "Fair souvenir initial price must be in \(FairSouvenirPriceLimits.range); got \(price)."
        case let .invalidAdmissionPrice(price):
            return "Fair admission price cannot be negative; got \(price)."
        }
    }
}

public struct TimeAndCalendarConfig: Codable, Sendable, Equatable {
    public var day: TimeAndCalendarDayConfig
    public var season_and_weather: TimeAndCalendarSeasonAndWeatherConfig
    public var fair: FairCalendarConfig

    public init(day: TimeAndCalendarDayConfig = .defaults, season_and_weather: TimeAndCalendarSeasonAndWeatherConfig = .defaults, fair: FairCalendarConfig = .defaults) {
        self.day = day
        self.season_and_weather = season_and_weather
        self.fair = fair
    }

    private enum CodingKeys: String, CodingKey { case day, season_and_weather, fair }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        day = try container.decode(TimeAndCalendarDayConfig.self, forKey: .day)
        season_and_weather = try container.decode(TimeAndCalendarSeasonAndWeatherConfig.self, forKey: .season_and_weather)
        fair = container.contains(.fair) ? try container.decode(FairCalendarConfig.self, forKey: .fair) : .defaults
    }
    public static let defaults = TimeAndCalendarConfig()
}
