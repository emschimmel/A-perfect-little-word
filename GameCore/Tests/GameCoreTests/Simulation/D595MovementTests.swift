import Foundation
import Testing
@testable import GameCore

/// D-595: all movement is five times slower; the clock, schedules and
/// deadlines are unchanged. A route already under way in an older save
/// finishes at its old pace; every subsequent route uses the new pace.
@Suite struct D595MovementTests {
    private func sortedJSON(_ world: World) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try encoder.encode(world)
    }

    @Test func paceConstantsKeepRatiosAndSchedule() {
        #expect(Balance.movementSlowdownFactor == 5)
        #expect(Balance.walkingMinutesPerHouseWidth == Balance.legacyWalkingMinutesPerHouseWidth * 5)
        #expect(Balance.legacyWalkingMinutesPerHouseWidth == 1)
        #expect(Balance.roadTravelMultiplier == 0.75)
        #expect(Balance.mouseSpeedFactor == 2)
        #expect(Balance.departureMinute == 6 * 60 + 30)
        #expect(Balance.workStartMinute == 7 * 60)
        #expect(Balance.dinnerMinute == 18 * 60)
    }

    @Test func newRoutesTakeFiveTimesLongerWithTheRoadFactor() throws {
        let world = World(seed: 1)
        let engine = GameEngine(world: world)
        let route = try #require(engine.route(world.houses[0].position, world.buildings.first { $0.type == .school }!.position))
        let journey = World.Journey(purpose: .workplace, points: route.points)
        #expect(journey.walkingMinutesPerHouseWidth == Balance.walkingMinutesPerHouseWidth)
        let steps = world.routeTimes(journey).steps
        #expect(abs(steps.reduce(0, +) - route.minutes) < 1e-9)
        var legacy = journey
        legacy.walkingMinutesPerHouseWidth = nil
        let legacySteps = world.routeTimes(legacy).steps
        let currentTotal = steps.reduce(0, +)
        let legacyTotal = legacySteps.reduce(0, +)
        let legacyRatioError = abs(currentTotal - 5 * legacyTotal)
        #expect(legacyRatioError < 1e-9)
        // Road edge: 0.75 of a house-width at either pace.
        let a = GridPoint(x: 4, y: 1), b = GridPoint(x: 4, y: 2)
        #expect(world.roads.contains(a) && world.roads.contains(b))
        #expect(world.edgeMinutes(from: a, to: b) == 3.75)
        #expect(world.edgeMinutes(from: a, to: b, pace: Balance.legacyWalkingMinutesPerHouseWidth) == 0.75)
    }

    @Test func legacyJourneyDecodesWithoutPaceAndIsNotRewritten() throws {
        var world = World(seed: 91)
        let home = world.houses[0].position
        let start = GridPoint(x: home.x, y: home.y + 1)
        world.people[0].position = start
        world.people[0].job = .init(kind: .errand, buildingID: nil, skill: 0, finished: true)
        world.people[0].journey = .init(purpose: .home, points: [start, home])
        // Write the save as a pre-D-595 build did: without the pace key.
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(world)) as? [String: Any])
        var people = try #require(object["people"] as? [[String: Any]])
        var journey = try #require(people[0]["journey"] as? [String: Any])
        #expect(journey["walkingMinutesPerHouseWidth"] as? Double == Balance.walkingMinutesPerHouseWidth)
        journey.removeValue(forKey: "walkingMinutesPerHouseWidth")
        people[0]["journey"] = journey
        object["people"] = people
        let old = try JSONDecoder().decode(World.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(old.people[0].journey?.walkingMinutesPerHouseWidth == nil)
        #expect(old.routeTimes(old.people[0].journey).steps == [1])
        let engine = GameEngine(world: old)
        #expect(engine.world.simulationError == nil)
        // Loading never migrates the saved journey.
        let resaved = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(engine.world)) as? [String: Any])
        let resavedJourney = try #require((resaved["people"] as? [[String: Any]])?[0]["journey"] as? [String: Any])
        #expect(resavedJourney["walkingMinutesPerHouseWidth"] == nil)
        // The old route finishes at the old pace; the same route started now takes five minutes.
        world.minute = 700
        var oldWorld = old
        oldWorld.minute = 700
        let legacy = GameEngine(world: oldWorld), current = GameEngine(world: world)
        for game in [legacy, current] { game.world.minute += 1; game.advanceWorkMinute() }
        #expect(legacy.world.people[0].journey == nil)
        #expect(current.world.people[0].journey != nil)
        for _ in 0..<4 { current.world.minute += 1; current.advanceWorkMinute() }
        #expect(current.world.people[0].journey == nil)
    }

    @Test func legacyJourneyFinishesIdenticallyAfterReloadMidRoute() throws {
        var world = World(seed: 91)
        world.minute = 700
        let home = world.houses[0].position
        let points = [GridPoint(x: home.x, y: home.y + 3), GridPoint(x: home.x, y: home.y + 2),
                      GridPoint(x: home.x, y: home.y + 1), home]
        world.people[0].position = points[0]
        world.people[0].job = .init(kind: .errand, buildingID: nil, skill: 0, finished: true)
        world.people[0].journey = .init(purpose: .home, points: points, walkingMinutesPerHouseWidth: nil)
        let engine = GameEngine(world: world)
        engine.world.minute += 1; engine.advanceWorkMinute()
        let reloaded = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        #expect(reloaded.world.people[0].journey?.walkingMinutesPerHouseWidth == nil)
        for game in [engine, reloaded] { for _ in 0..<2 { game.world.minute += 1; game.advanceWorkMinute() } }
        #expect(engine.world.people[0].journey == nil)
        #expect(try sortedJSON(engine.world) == sortedJSON(reloaded.world))
    }

    @Test func turningBackUsesTheCurrentPaceAndKeepsTheWalkedFraction() throws {
        let world = World(seed: 91)
        let a = GridPoint(x: 20, y: 20), b = GridPoint(x: 21, y: 20)
        var legacy = World.Journey(purpose: .workplace, points: [a, b], walkingMinutesPerHouseWidth: nil)
        legacy.remainingOnEdge = 0.25
        // 0.75 of the legacy minute was walked; turning back is a new route.
        #expect(world.currentPaceEdgeMinutes(0.75, onCurrentEdgeOf: legacy) == 0.75 * Balance.walkingMinutesPerHouseWidth)
        var current = World.Journey(purpose: .workplace, points: [a, b])
        current.remainingOnEdge = 1
        #expect(world.currentPaceEdgeMinutes(4, onCurrentEdgeOf: current) == 4)
        #expect(world.currentPaceEdgeMinutes(6, onCurrentEdgeOf: current) == nil)
    }

    @Test func catsAndMiceAreFiveTimesSlowerAndMiceStayTwiceAsSlow() throws {
        var world = World(seed: 42)
        let cat = try #require(world.cats.first)
        let start = cat.position, next = GridPoint(x: start.x + 1, y: start.y)
        world.cats[0].journey = .init(points: [start, next])
        world.mice = [.init(id: world.nextID, position: start, journey: .init(points: [start, next]))]
        world.nextID += 1
        var views = world.animalViews()
        #expect(views.first { $0.id == cat.id }?.routeStepMinutes == [5])
        #expect(views.first { $0.kind == .mouse }?.routeStepMinutes == [10])
        world.cats[0].journey?.walkingMinutesPerHouseWidth = nil
        world.mice[0].journey?.walkingMinutesPerHouseWidth = nil
        views = world.animalViews()
        #expect(views.first { $0.id == cat.id }?.routeStepMinutes == [1])
        #expect(views.first { $0.kind == .mouse }?.routeStepMinutes == [2])
    }

    @Test func legacyCatFinishesAtOldPaceAndNewCatRouteIsSlow() throws {
        var world = World(seed: 42)
        let start = world.cats[0].position, next = GridPoint(x: start.x + 1, y: start.y)
        world.cats[0].journey = .init(points: [start, next], walkingMinutesPerHouseWidth: nil)
        let legacy = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world)))
        legacy.advanceAnimals()
        #expect(legacy.world.cats[0].journey == nil)
        #expect(legacy.world.cats[0].position == next)
        world.cats[0].journey = .init(points: [start, next])
        let current = GameEngine(world: world)
        current.advanceAnimals()
        #expect(current.world.cats[0].journey?.remaining == 4)
        #expect(current.world.cats[0].position == start)
    }

    @Test func carriageTotalIsFiveTimesTheFormerTime() throws {
        let engine = GameEngine(seed: 42)
        let market = try #require(engine.world.buildings.first { $0.type == .market })
        let walk = try #require(engine.route(engine.world.main.position, market.position))
        let leg = try #require(engine.carriageJourney(from: engine.world.main.position, to: market.position, purpose: .shopping))
        let total = try #require(leg.stepMinutes).reduce(0, +)
        #expect(abs(total - walk.minutes) < 1e-9)
        let legacyWalk = GridRoute.find(from: engine.world.main.position, to: market.position,
                                        blocked: engine.blockedCells, roads: Set(engine.world.roads))
        #expect(abs(total - Balance.movementSlowdownFactor * (try #require(legacyWalk)).minutes / Balance.movementSlowdownFactor * 1) < 1e-9)
        #expect(leg.walkingMinutesPerHouseWidth == Balance.walkingMinutesPerHouseWidth)
    }

    @Test func pendingLegacyCarriageLegIsScaledButStartedLegKeepsItsTimes() throws {
        let engine = GameEngine(seed: 42)
        let points = [GridPoint(x: 4, y: 1), GridPoint(x: 4, y: 2), GridPoint(x: 4, y: 3)]
        let pending = World.Journey(purpose: .home, points: points, stepMinutes: [0.5, 0.5], walkingMinutesPerHouseWidth: nil)
        let scaled = try #require(engine.currentPaceLeg(pending))
        #expect(scaled.points == points)
        #expect(scaled.stepMinutes == [2.5, 2.5])
        #expect(scaled.walkingMinutesPerHouseWidth == Balance.walkingMinutesPerHouseWidth)
        var started = pending
        started.remainingOnEdge = 0.25
        #expect(engine.currentPaceLeg(started)?.stepMinutes == [0.5, 0.5])
        #expect(engine.currentPaceLeg(started)?.walkingMinutesPerHouseWidth == nil)
        let current = World.Journey(purpose: .home, points: points, stepMinutes: [2.5, 2.5])
        #expect(engine.currentPaceLeg(current)?.stepMinutes == [2.5, 2.5])
    }

    @Test func invalidSavedPaceStopsTheSimulation() throws {
        for pace in [0.0, -1.0] {
            var world = World(seed: 91)
            let home = world.houses[0].position
            world.people[0].journey = .init(purpose: .home, points: [GridPoint(x: home.x, y: home.y + 1), home],
                                            walkingMinutesPerHouseWidth: pace)
            let engine = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world)))
            #expect(engine.world.simulationError == "Saved movement pace is invalid.")
            #expect(engine.world.people[0].journey?.walkingMinutesPerHouseWidth == pace)
        }
        var world = World(seed: 42)
        let start = world.cats[0].position
        world.cats[0].journey = .init(points: [start, GridPoint(x: start.x + 1, y: start.y)], walkingMinutesPerHouseWidth: 0)
        #expect(GameEngine(world: world).world.simulationError != nil)
    }

    @Test func chickenMoveIsShownOverFiveMinutesAndLegacyMoveOverOne() throws {
        var world = World(seed: 42)
        let coop = try #require(world.coops.indices.first)
        let bird = try #require(world.coops[coop].animals.first)
        let from = GridPoint(x: 30, y: 30), to = GridPoint(x: 31, y: 30)
        world.minute = 600
        world.coops[coop].foragingGroups = [.init(animalIDs: [bird.id], position: to, movedFrom: from,
                                                  movedAtMinute: 598, movedPace: Balance.walkingMinutesPerHouseWidth)]
        var view = try #require(world.animalViews().first { $0.id == bird.id })
        #expect(view.route == [from, to])
        #expect(view.routeStepMinutes == [5])
        #expect(abs(view.routeProgress - 0.4) < 1e-9)
        world.minute = 603
        view = try #require(world.animalViews().first { $0.id == bird.id })
        #expect(view.route.isEmpty && view.position == to)
        world.minute = 598
        world.coops[coop].foragingGroups?[0].movedPace = nil
        view = try #require(world.animalViews().first { $0.id == bird.id })
        #expect(view.routeStepMinutes == [1] && view.routeProgress == 0)
        world.minute = 599
        view = try #require(world.animalViews().first { $0.id == bird.id })
        #expect(view.route.isEmpty)
    }

    @Test func starterHouseCanNoLongerReachTheHuntingOfficeBeforeWork() throws {
        // D-595 keeps the 06:30 departure and 07:00 start: a 30-minute walk limit.
        var world = World(seed: 88)
        world.firstMarketEligibleDay = nil
        world.houses[0].food = 0; world.houses[1].food = 0
        world.people[0].skills = [.init(skill: .hunting, level: 10)]
        world.people[1].kind = .child
        let engine = GameEngine(world: world)
        let office = try #require(world.buildings.first { $0.type == .huntingOffice })
        let walk = try #require(engine.route(world.houses[0].position, office.position))
        #expect(walk.minutes > Double(Balance.workStartMinute - Balance.departureMinute))
        engine.assignJobs()
        #expect(engine.world.people[0].job?.kind != .hunting)
    }

    @Test func sameSeedRunsAndMidDayReloadsAreIdentical() throws {
        let a = GameEngine(seed: 12), b = GameEngine(seed: 12)
        a.advance(minutes: Balance.departureMinute + 15)
        b.advance(minutes: Balance.departureMinute + 15)
        #expect(a.world.people.contains { $0.journey != nil })
        let reloaded = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(a.world)))
        for game in [a, b, reloaded] { game.advance(minutes: Balance.minutesPerDay + 200) }
        #expect(try sortedJSON(a.world) == sortedJSON(b.world))
        #expect(try sortedJSON(a.world) == sortedJSON(reloaded.world))
        #expect(a.world.simulationError == nil)
    }
}
