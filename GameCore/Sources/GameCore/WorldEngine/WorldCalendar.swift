/// Calendar, seasons and weather (D-345, D-390). Pure functions of (seed, day, minute).
public enum WorldCalendar {
    public static func season(day: Int) -> Season {
        let index = ((max(day, 1) - 1) / Balance.daysPerSeason) % 4
        return [Season.summer, .autumn, .winter, .spring][index]
    }

    public static func dayInSeason(day: Int) -> Int {
        (max(day, 1) - 1) % Balance.daysPerSeason + 1
    }

    /// D-726 (seasonal feast): the whole last day of each season is a feast.
    public static func isFeastDay(day: Int) -> Bool {
        dayInSeason(day: day) == Balance.daysPerSeason
    }

    /// D-873: the fair occurs on the first seven days of spring, never on a feast.
    public static func fairEditionStartDay(day: Int) -> Int? {
        guard day > 0, season(day: day) == .spring,
              dayInSeason(day: day) <= Balance.fairDays,
              !isFeastDay(day: day) else { return nil }
        return day - dayInSeason(day: day) + 1
    }

    /// D-873: zero during fair week; otherwise the days to the next fair week.
    public static func daysUntilFair(day: Int) -> Int? {
        guard day > 0 else { return nil }
        for offset in 0..<(Balance.daysPerSeason * 4) {
            let (candidate, overflow) = day.addingReportingOverflow(offset)
            guard !overflow else { return nil }
            if fairEditionStartDay(day: candidate) != nil { return offset }
        }
        return nil
    }

    public static func isFairOpen(day: Int, minute: Int) -> Bool {
        fairEditionStartDay(day: day) != nil &&
            minute >= Balance.fairOpenMinute && minute < Balance.fairCloseMinute
    }

    /// D-726 (seasonal feast): ordinary businesses, including markets and
    /// restaurants, are closed. Temporary feast stalls are not businesses
    /// covered by this predicate.
    public static func ordinaryBusinessesClosedForFeast(day: Int) -> Bool {
        isFeastDay(day: day)
    }

    public static func isNight(minute: Int) -> Bool {
        minute < Balance.sunriseMinute || minute >= Balance.sunsetMinute
    }

    /// Index of the weather period; changes at 03:00, 09:00, 15:00 and 21:00.
    /// Before 03:00 the weather of the previous day's 21:00 period still applies.
    public static func periodIndex(day: Int, minute: Int) -> Int {
        let periodsPerDay = Balance.minutesPerDay / Balance.weatherChangeMinutes
        let shifted = minute - Balance.firstWeatherChangeMinute
        if shifted < 0 { return day * periodsPerDay - 1 }
        return day * periodsPerDay + shifted / Balance.weatherChangeMinutes
    }

    public struct Conditions: Equatable, Sendable {
        public var weather: Weather
        public var daytimeTemperature: Int
        public var temperature: Int      // includes the night offset
        public var slipChance: Double
    }

    public static func conditions(seed: UInt64, day: Int, minute: Int) -> Conditions {
        // D-390: the preceding 21:00 weather survives midnight, including
        // a season transition; day one starts in summer.
        let weatherDay = minute < Balance.firstWeatherChangeMinute ? max(day - 1, 1) : day
        let weatherSeason = season(day: weatherDay)
        var rng = SplitMix64.derived(seed: seed, periodIndex(day: day, minute: minute))
        let weather = pickWeather(season: weatherSeason, roll: rng.nextUnit())
        let range = temperatureRange(season: weatherSeason, weather: weather)
        let daytime = range.lowerBound + Int(rng.nextUnit() * Double(range.count))
        let temp = isNight(minute: minute) ? daytime + Balance.nightTemperatureOffset : daytime
        return Conditions(weather: weather, daytimeTemperature: daytime, temperature: temp,
                          slipChance: season(day: day) == .winter ? slipChance(temperature: temp) : 0)
    }

    static func pickWeather(season: Season, roll: Double) -> Weather {
        switch season {
        case .summer: return roll < Balance.heatwaveChance ? .heatwave : .sunny
        case .winter: return roll < Balance.snowChance ? .snow : .sunny
        case .autumn, .spring:
            if roll < Balance.stormChance { return .storm }
            if roll < Balance.stormChance + Balance.rainChance { return .rain }
            return .sunny
        }
    }

    /// Inclusive whole-degree range as a ClosedRange converted to a Range for sampling.
    static func temperatureRange(season: Season, weather: Weather) -> Range<Int> {
        switch (season, weather) {
        case (.winter, .snow): return -10..<(-4)      // -10...-5
        case (.winter, _): return -5..<3              // -5...2
        case (.summer, .heatwave): return 25..<36     // 25...35
        case (.summer, _): return 16..<26             // 16...25
        default: return 2..<17                        // 2...16
        }
    }

    /// 75% at -10 and below, 0% at 0 and above, linear in between (D-390).
    public static func slipChance(temperature: Int) -> Double {
        if temperature >= Balance.slipFreeTemperature { return 0 }
        if temperature <= Balance.slipMaxTemperature { return Balance.slipChanceAtMinusTen }
        return Balance.slipChanceAtMinusTen * Double(-temperature) / Double(-Balance.slipMaxTemperature)
    }
}
