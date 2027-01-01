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
    public var moodEndMinute: Int
    public var childLearningBonus: Double
    public var adultWorkBonus: Double
    public var souvenirCarryDays: Int
    public var childInitiativeWeight: Int
    public var souvenirPurchaseChance: Double
    public var foodStaffPayment: Int
    public var residentRideMinutes: Int
    public var minimumResidents: Int
    public var secondStallVisitorThreshold: Int

    public init(days: Int = 7, openMinute: Int = 960, closeMinute: Int = 1320,
                souvenirInitialPrice: Int = 10, admissionPrice: Int = 100,
                moodEndMinute: Int = 1320, childLearningBonus: Double = 0.25,
                adultWorkBonus: Double = 0.10, souvenirCarryDays: Int = 7,
                childInitiativeWeight: Int = 2, souvenirPurchaseChance: Double = 0.5,
                foodStaffPayment: Int = 10, residentRideMinutes: Int = 20,
                minimumResidents: Int = 20, secondStallVisitorThreshold: Int = 15) {
        self.days = days
        self.openMinute = openMinute
        self.closeMinute = closeMinute
        self.souvenirInitialPrice = souvenirInitialPrice
        self.admissionPrice = admissionPrice
        self.moodEndMinute = moodEndMinute
        self.childLearningBonus = childLearningBonus
        self.adultWorkBonus = adultWorkBonus
        self.souvenirCarryDays = souvenirCarryDays
        self.childInitiativeWeight = childInitiativeWeight
        self.souvenirPurchaseChance = souvenirPurchaseChance
        self.foodStaffPayment = foodStaffPayment
        self.residentRideMinutes = residentRideMinutes
        self.minimumResidents = minimumResidents
        self.secondStallVisitorThreshold = secondStallVisitorThreshold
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
        let optional = Set(["moodEndMinute", "childLearningBonus", "adultWorkBonus", "souvenirCarryDays",
                            "childInitiativeWeight", "souvenirPurchaseChance", "foodStaffPayment",
                            "residentRideMinutes", "minimumResidents", "secondStallVisitorThreshold"])
        guard required.isSubset(of: keys), keys.isSubset(of: required.union(optional)) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath,
                debugDescription: "Fair requires days, openMinute, closeMinute, souvenirInitialPrice and admissionPrice."))
        }
        days = try container.decode(Int.self, forKey: Key(stringValue: "days")!)
        openMinute = try container.decode(Int.self, forKey: Key(stringValue: "openMinute")!)
        closeMinute = try container.decode(Int.self, forKey: Key(stringValue: "closeMinute")!)
        souvenirInitialPrice = try container.decode(Int.self, forKey: Key(stringValue: "souvenirInitialPrice")!)
        admissionPrice = try container.decode(Int.self, forKey: Key(stringValue: "admissionPrice")!)
        let moodKey = Key(stringValue: "moodEndMinute")!
        let learningKey = Key(stringValue: "childLearningBonus")!
        let workKey = Key(stringValue: "adultWorkBonus")!
        let carryKey = Key(stringValue: "souvenirCarryDays")!
        let initiativeKey = Key(stringValue: "childInitiativeWeight")!
        let purchaseKey = Key(stringValue: "souvenirPurchaseChance")!
        let foodStaffKey = Key(stringValue: "foodStaffPayment")!
        let rideKey = Key(stringValue: "residentRideMinutes")!
        let minimumResidentsKey = Key(stringValue: "minimumResidents")!
        let secondStallThresholdKey = Key(stringValue: "secondStallVisitorThreshold")!
        moodEndMinute = container.contains(moodKey) ? try container.decode(Int.self, forKey: moodKey) : 1320
        childLearningBonus = container.contains(learningKey) ? try container.decode(Double.self, forKey: learningKey) : 0.25
        adultWorkBonus = container.contains(workKey) ? try container.decode(Double.self, forKey: workKey) : 0.10
        souvenirCarryDays = container.contains(carryKey) ? try container.decode(Int.self, forKey: carryKey) : 7
        childInitiativeWeight = container.contains(initiativeKey) ? try container.decode(Int.self, forKey: initiativeKey) : 2
        souvenirPurchaseChance = container.contains(purchaseKey) ? try container.decode(Double.self, forKey: purchaseKey) : 0.5
        foodStaffPayment = container.contains(foodStaffKey) ? try container.decode(Int.self, forKey: foodStaffKey) : 10
        residentRideMinutes = container.contains(rideKey) ? try container.decode(Int.self, forKey: rideKey) : 20
        minimumResidents = container.contains(minimumResidentsKey) ? try container.decode(Int.self, forKey: minimumResidentsKey) : 20
        secondStallVisitorThreshold = container.contains(secondStallThresholdKey) ? try container.decode(Int.self, forKey: secondStallThresholdKey) : 15
    }

    private enum CodingKeys: String, CodingKey {
        case days, openMinute, closeMinute, souvenirInitialPrice, admissionPrice, moodEndMinute
        case childLearningBonus, adultWorkBonus, souvenirCarryDays, childInitiativeWeight, souvenirPurchaseChance
        case foodStaffPayment, residentRideMinutes, minimumResidents, secondStallVisitorThreshold
    }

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
        guard moodEndMinute >= 0, moodEndMinute < minutesPerDay else {
            throw FairCalendarError.invalidMoodEndMinute(moodEndMinute)
        }
        guard childLearningBonus.isFinite, childLearningBonus >= 0, (1 + childLearningBonus).isFinite,
              adultWorkBonus.isFinite, adultWorkBonus >= 0, (1 + adultWorkBonus).isFinite else {
            throw FairCalendarError.invalidBonuses
        }
        guard souvenirCarryDays > 0, !souvenirCarryDays.multipliedReportingOverflow(by: minutesPerDay).overflow else {
            throw FairCalendarError.invalidSouvenirCarryDays
        }
        guard minimumResidents >= 0, secondStallVisitorThreshold >= 0,
              childInitiativeWeight > 1, foodStaffPayment >= 0,
              residentRideMinutes > 0, residentRideMinutes < closeMinute - openMinute,
              souvenirPurchaseChance.isFinite,
              (0...1).contains(souvenirPurchaseChance) else {
            throw FairCalendarError.invalidResidentChoices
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
    case invalidMoodEndMinute(Int)
    case invalidBonuses
    case invalidSouvenirCarryDays
    case invalidResidentChoices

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
        case let .invalidMoodEndMinute(minute):
            return "Fair mood end minute must fall within the day; got \(minute)."
        case .invalidBonuses:
            return "Fair learning and work bonuses must be finite and non-negative."
        case .invalidSouvenirCarryDays:
            return "Fair souvenir carry days must be positive and fit within the game clock."
        case .invalidResidentChoices:
            return "Fair resident choices, staff payment, ride duration or souvenir purchase chance are invalid."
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
