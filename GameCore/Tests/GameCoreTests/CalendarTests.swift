import Testing
@testable import GameCore

@Suite struct CalendarTests {
    @Test func seasonsFollowD345() {
        #expect(WorldCalendar.season(day: 1) == .summer)
        #expect(WorldCalendar.season(day: 20) == .summer)
        #expect(WorldCalendar.season(day: 21) == .autumn)
        #expect(WorldCalendar.season(day: 41) == .winter)
        #expect(WorldCalendar.season(day: 61) == .spring)
        #expect(WorldCalendar.season(day: 81) == .summer)
    }

    @Test func weatherChangesAtThreeAndEverySixHours() {
        let p = { WorldCalendar.periodIndex(day: 5, minute: $0) }
        #expect(p(2 * 60 + 59) == p(0))
        #expect(p(3 * 60) != p(2 * 60 + 59))
        #expect(p(3 * 60) == p(8 * 60 + 59))
        #expect(p(9 * 60) != p(8 * 60 + 59))
        #expect(p(21 * 60) != p(20 * 60 + 59))
        #expect(WorldCalendar.periodIndex(day: 6, minute: 0) == p(21 * 60))
    }

    @Test func deterministicAndWithinRanges() {
        for day in 1...80 {
            for minute in stride(from: 0, to: 1440, by: 60) {
                let a = WorldCalendar.conditions(seed: 42, day: day, minute: minute)
                #expect(a == WorldCalendar.conditions(seed: 42, day: day, minute: minute))
                let weatherDay = minute < Balance.firstWeatherChangeMinute ? max(day - 1, 1) : day
                let range = WorldCalendar.temperatureRange(season: WorldCalendar.season(day: weatherDay), weather: a.weather)
                #expect(range.contains(a.daytimeTemperature))
                let night = WorldCalendar.isNight(minute: minute)
                #expect(a.temperature == a.daytimeTemperature + (night ? -10 : 0))
                if WorldCalendar.season(day: day) != .winter { #expect(a.slipChance == 0) }
            }
        }
    }

    @Test func weatherTypesPerSeason() {
        var seen: [Season: Set<Weather>] = [:]
        for day in 1...80 { for p in 0..<4 {
            let c = WorldCalendar.conditions(seed: 7, day: day, minute: 3 * 60 + p * 360)
            seen[WorldCalendar.season(day: day), default: []].insert(c.weather)
        } }
        #expect(seen[.summer]!.isSubset(of: [.sunny, .heatwave]))
        #expect(seen[.winter]!.isSubset(of: [.sunny, .snow]))
        #expect(seen[.autumn]!.isSubset(of: [.sunny, .rain, .storm]))
        #expect(seen[.spring]!.isSubset(of: [.sunny, .rain, .storm]))
    }

    @Test func slipChanceIsLinear() {
        #expect(WorldCalendar.slipChance(temperature: -10) == 0.75)
        #expect(WorldCalendar.slipChance(temperature: -15) == 0.75)
        #expect(WorldCalendar.slipChance(temperature: 0) == 0)
        #expect(abs(WorldCalendar.slipChance(temperature: -5) - 0.375) < 1e-9)
    }

    @Test func rngIsReproducible() {
        var a = SplitMix64(seed: 1), b = SplitMix64(seed: 1)
        #expect((0..<5).map { _ in a.next() } == (0..<5).map { _ in b.next() })
    }
    @Test func weatherPersistsOverSeasonMidnight() {
        for seed in UInt64(0)..<100 {
            for day in [21, 41, 61, 81] {
                let before = WorldCalendar.conditions(seed: seed, day: day - 1, minute: 23 * 60)
                let after = WorldCalendar.conditions(seed: seed, day: day, minute: 0)
                #expect(before.weather == after.weather)
                #expect(before.daytimeTemperature == after.daytimeTemperature)
            }
        }
    }

}
