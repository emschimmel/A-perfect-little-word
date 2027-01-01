import Foundation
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

    @Test func fairCountdownFollowsD873AcrossEditions() {
        for (day, expected) in [(1, 60), (60, 1), (61, 0), (67, 0),
                                (68, 73), (140, 1), (141, 0), (148, 73)] {
            #expect(WorldCalendar.daysUntilFair(day: day) == expected)
        }
        #expect(WorldCalendar.daysUntilFair(day: 0) == nil)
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

    @Test func winterConditionsUseCalendarDayNotTemperature() {
        let winter = WorldCalendar.conditions(seed: 42, day: 45, minute: 9 * 60)
        #expect(winter.slipChance == WorldCalendar.slipChance(temperature: winter.temperature))
        let summer = WorldCalendar.conditions(seed: 42, day: 1, minute: 3 * 60)
        #expect(summer.slipChance == 0)
    }

    @Test func slipDelaysJourneyAndSurvivesSave() throws {
        let day = 41, minute = 9 * 60
        let seed = (UInt64(1)...1000).first { seed in
            let conditions = WorldCalendar.conditions(seed: seed, day: day, minute: minute)
            var w = World(seed: seed)
            return conditions.slipChance > 0 && w.rng.nextUnit() < conditions.slipChance
        }!
        var w = World(seed: seed)
        w.day = day; w.minute = minute - 1; w.coopScheduledDay = day
        w.coops = []; w.cats = []; w.mice = []
        for i in 1..<w.people.count { w.people[i].isDead = true }
        let home = w.houses.first { $0.id == w.people[0].homeID }!
        w.people[0].position = home.position
        w.people[0].job = .init(kind: .plant, buildingID: nil, skill: 1)
        w.people[0].journey = .init(purpose: .exploration, points: [home.position, GridPoint(x: home.position.x + 1, y: home.position.y)])
        let e = GameEngine(world: w)
        e.advance(minutes: 1)
        let event = try #require(e.snapshot.newEvents.first { $0.kind == .slippedOnIce })
        #expect(event.facts.contains { $0.key == "delayMinutes" && $0.number == Balance.slipTravelDelayMinutes })
        #expect(event.facts.contains { $0.key == "subject" && $0.entityID == w.people[0].id })
        let saved = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world))
        let restored = GameEngine(world: saved)
        e.advance(minutes: Balance.slipTravelDelayMinutes - 1)
        restored.advance(minutes: Balance.slipTravelDelayMinutes - 1)
        #expect(e.world.people[0].position == home.position)
        #expect(e.world.people[0].journey?.next == 1)
        e.advance(minutes: 1); restored.advance(minutes: 1)
        #expect(e.world.people[0].journey?.remainingOnEdge == restored.world.people[0].journey?.remainingOnEdge)
        #expect(e.world.people[0].journey?.remainingOnEdge != 0)
    }
    @Test func stationarySlipDoesNotReduceFarmOrBuilderWork() throws {
        let day = 41, minute = 9 * 60
        let seed = (UInt64(1)...1000).first { seed in
            let conditions = WorldCalendar.conditions(seed: seed, day: day, minute: minute)
            var w = World(seed: seed)
            return conditions.slipChance > 0 && w.rng.nextUnit() < conditions.slipChance
        }!
        var w = World(seed: seed)
        w.day = day; w.minute = minute
        for i in 1..<w.people.count { w.people[i].isDead = true }
        var farm = World.Building(id: w.nextID, name: "Farm", type: .farmPlants, position: GridPoint(x: 8, y: 1))
        farm.farmStock = 100
        w.buildings.append(farm); w.nextID += 1
        var job = World.Job(kind: .farm, buildingID: farm.id, skill: 1, output: 100)
        job.farmWorkMinutes = 1
        job.returnMinute = Balance.workStartMinute + 600
        w.people[0].job = job; w.people[0].position = farm.position
        let e = GameEngine(world: w)
        e.applyWinterSlips()
        let event = try #require(e.world.events.first { $0.kind == .slippedOnIce })
        #expect(event.facts.contains { $0.key == "delayMinutes" && $0.number == 0 })
        #expect(e.world.people[0].slipDelayUntil == nil)
        e.world.minute = job.returnMinute
        e.advanceWorkMinute()
        #expect(e.world.people[0].carriedAmount == 100)
        job.kind = .builder
        w.people[0].job = job
        #expect(GameEngine(world: w).builderWorkUnits(w.people[0]) == Balance.builderBaseWorkUnits)
    }
    @Test func winterDepartureStartsEarlierAndKeepsSummerUnchanged() {
        for (day, margin) in [(1, 0), (41, Balance.winterDepartureMarginMinutes)] {
            var w = World(seed: 77)
            w.day = day; w.coopScheduledDay = day
            let e = GameEngine(world: w)
            let departure = Balance.departureMinute - margin
            e.advance(minutes: departure - 1)
            #expect(e.world.people.allSatisfy { $0.position == nil })
            e.advance(minutes: 1)
            #expect(e.world.people.contains { $0.position != nil && $0.journey != nil })
        }
    }
    @Test func oldHourDelayIsCappedOnRestore() {
        var w = World(seed: 1)
        w.day = 45; w.minute = 600
        let now = (w.day - 1) * Balance.minutesPerDay + w.minute
        w.people[0].slipDelayUntil = now + 60
        let e = GameEngine(world: w)
        #expect(e.world.people[0].slipDelayUntil == now + Balance.slipTravelDelayMinutes)
    }
    @Test func noSlipRollForIndoorOrNonWinterWorkers() throws {
        var w = World(seed: 55)
        w.day = 45; w.minute = 9 * 60
        let school = try #require(w.buildings.first { $0.type == .school })
        for i in 1..<w.people.count { w.people[i].isDead = true }
        w.people[0].job = .init(kind: .teacher, buildingID: school.id, skill: 1)
        w.people[0].position = school.position
        let e = GameEngine(world: w)
        let before = e.world.rng
        e.applyWinterSlips()
        #expect(e.world.rng == before)
        #expect(!e.world.events.contains { $0.kind == .slippedOnIce })
        e.world.day = 1
        e.world.people[0].job = .init(kind: .plant, buildingID: nil, skill: 1)
        e.applyWinterSlips()
        #expect(e.world.rng == before)
    }
}
