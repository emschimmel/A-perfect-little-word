import Testing
@testable import Shared

@Suite struct GameConfigLoadingTests {
    @Test func bundledFairAndFullBalanceUseTheSameConfiguration() throws {
        let fair = try GameConfig.loadBundledFairCalendar()
        let balance = try GameConfig.loadBundledBalance()
        #expect(fair == balance.time_and_calendar.fair)
        #expect(fair.minimumResidents == 20)
        #expect(fair.secondStallVisitorThreshold == 15)
        try fair.validate(minutesPerDay: balance.time_and_calendar.day.minutesPerDay,
                          daysPerSeason: balance.time_and_calendar.season_and_weather.daysPerSeason)
    }

    @Test func fairSettingsRejectMissingUnknownAndInvalidValues() throws {
        let valid = """
        global:
          unrelated: true
        time_and_calendar:
          fair:
            days: 7
            openMinute: 960
            closeMinute: 1320
            souvenirInitialPrice: 10
            admissionPrice: 100
            minimumResidents: 20
            secondStallVisitorThreshold: 15
        """
        func load(_ yaml: String) throws -> FairCalendarConfig {
            try GameConfig.loadFairCalendar(yaml: yaml, minutesPerDay: 1440, daysPerSeason: 20)
        }
        #expect(try load(valid).days == 7)
        #expect(try load(valid).minimumResidents == 20)
        #expect(try load(valid).secondStallVisitorThreshold == 15)
        #expect(throws: (any Error).self) { try load(valid.replacingOccurrences(of: "minimumResidents: 20", with: "minimumResidents: -1")) }
        #expect(throws: (any Error).self) { try load(valid.replacingOccurrences(of: "secondStallVisitorThreshold: 15", with: "secondStallVisitorThreshold: -1")) }
        #expect(throws: (any Error).self) { try load(valid.replacingOccurrences(of: "days: 7", with: "days: 0")) }
        #expect(throws: (any Error).self) { try load(valid.replacingOccurrences(of: "closeMinute: 1320", with: "closeMinute: 960")) }
        #expect(throws: (any Error).self) { try load(valid.replacingOccurrences(of: "souvenirInitialPrice: 10", with: "souvenirInitialPrice: 1001")) }
        #expect(throws: (any Error).self) { try load(valid.replacingOccurrences(of: "souvenirInitialPrice: 10", with: "")) }
        #expect(throws: (any Error).self) { try load(valid.replacingOccurrences(of: "openMinute: 960", with: "openingMinute: 960")) }
        #expect(throws: (any Error).self) { try load(valid.replacingOccurrences(of: "  fair:", with: "  missing:")) }
    }
}
