import Foundation
import Testing
@testable import GameCore

struct FairResidentMovementBoundaryTests {
    enum GroupTimingCase {
        case matching, differentPace, differentSteps
    }

    private func returningTrip(day: Int, minute: Int) throws -> (GameEngine, Int, [GridPoint]) {
        var world = World(seed: 2)
        world.day = day
        world.minute = minute
        addFairEligibleResidents(&world)
        let engine = GameEngine(world: world)
        let person = try #require(engine.world.people.indices.first)
        let home = try #require(engine.world.houses.first { $0.id == engine.world.people[person].homeID })
        let site = try #require(engine.world.fairSiteReservation)
        let outward = try #require(engine.fairResidentRoute(from: home.position, site: site)).points
        let points = Array(outward.reversed())
        try #require(points.count > 4)
        engine.world.people[person].position = points[0]
        engine.world.people[person].journey = .init(purpose: .fair, points: points)
        engine.world.fairResidentTrips = [.init(
            day: day, adultID: engine.world.people[person].id, childIDs: [], homeID: home.id,
            outwardPoints: outward, returnMinute: Balance.fairCloseMinute - 1, phase: .returning
        )]
        #expect(engine.setFairResidentSoloEnabled(true))
        return (engine, person, points)
    }

    @Test func stoppedJourneyAndSnapshotSurviveReload() throws {
        let day = 3 * Balance.daysPerSeason + 1
        let (engine, person, points) = try returningTrip(day: day, minute: Balance.dinnerEndMinute)
        let boundary = FairResidentMovementBoundary(minimum: points[1], maximum: points[1], stopsNewEntry: true)
        try engine.setFairResidentMovementBoundary(boundary).get()
        engine.advanceFairResidentTrips()
        #expect(engine.world.failure == nil)
        #expect(engine.world.people[person].position == points[0])
        #expect(engine.world.people[person].journey?.remainingOnEdge == 0)
        let id = engine.world.people[person].id
        let view = try #require(engine.snapshot.workers.first { $0.id == id })
        #expect(view.isRouteDelayed)
        #expect(view.route == points)
        #expect(view.routeStepMinutes.count == points.count - 1)

        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.setFairResidentSoloEnabled(true))
        restored.advanceFairResidentTrips()
        #expect(restored.world.people[person].position == points[0])
        #expect(restored.snapshot.workers.first { $0.id == id }?.isRouteDelayed == true)
        var open = boundary
        open.stopsNewEntry = false
        try restored.setFairResidentMovementBoundary(open).get()
        restored.advanceFairResidentTrips()
        #expect(restored.world.failure == nil)
        #expect(restored.world.people[person].position != points[0])
    }

    @Test func occupiedEdgeCanFinishWhenBoundaryCloses() throws {
        let (engine, person, points) = try returningTrip(
            day: 3 * Balance.daysPerSeason + 1, minute: Balance.dinnerEndMinute)
        var journey = try #require(engine.world.people[person].journey)
        journey.remainingOnEdge = engine.world.journeyStepMinutes(journey, at: 0) / 2
        engine.world.people[person].journey = journey
        try engine.setFairResidentMovementBoundary(.init(
            minimum: points[1], maximum: points[1], stopsNewEntry: true)).get()
        #expect(engine.snapshot.workers.first { $0.id == engine.world.people[person].id }?.isRouteDelayed == false)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.setFairResidentSoloEnabled(true))
        #expect(restored.world.people[person].journey?.remainingOnEdge == journey.remainingOnEdge)
        restored.advanceFairResidentTrips()
        #expect(restored.world.failure == nil)
        #expect(restored.world.people[person].position != points[0])
    }

    @Test func unstartedSavedEdgeDoesNotCountAsOccupied() throws {
        let (engine, person, points) = try returningTrip(
            day: 3 * Balance.daysPerSeason + 1, minute: Balance.dinnerEndMinute)
        var journey = try #require(engine.world.people[person].journey)
        journey.remainingOnEdge = engine.world.journeyStepMinutes(journey, at: 0)
        engine.world.people[person].journey = journey
        try engine.setFairResidentMovementBoundary(.init(
            minimum: points[1], maximum: points[1], stopsNewEntry: true)).get()
        engine.advanceFairResidentTrips()
        #expect(engine.world.failure == nil)
        #expect(engine.world.people[person].position == points[0])
        #expect(engine.world.people[person].journey?.remainingOnEdge == journey.remainingOnEdge)
        #expect(engine.snapshot.workers.first { $0.id == engine.world.people[person].id }?.isRouteDelayed == true)
    }

    @Test func occupantCanLeaveWholeBoundaryAndGeometryCannotBeReplaced() throws {
        let (engine, person, points) = try returningTrip(
            day: 3 * Balance.daysPerSeason + 1, minute: Balance.dinnerEndMinute)
        let inside = Array(points.prefix(3))
        let boundary = FairResidentMovementBoundary(
            minimum: .init(x: inside.map(\.x).min()!, y: inside.map(\.y).min()!),
            maximum: .init(x: inside.map(\.x).max()!, y: inside.map(\.y).max()!),
            stopsNewEntry: true)
        try engine.setFairResidentMovementBoundary(boundary).get()
        if case .failure(.activeTrips) = engine.setFairResidentMovementBoundary(nil) {
            // The currently occupied rectangle remains in force.
        } else {
            Issue.record("An active trip must prevent removing the boundary.")
        }
        for _ in 0..<20 {
            engine.advanceFairResidentTrips()
            guard let position = engine.world.people[person].position else { break }
            if !boundary.contains(position) { break }
        }
        #expect(engine.world.failure == nil)
        let position = try #require(engine.world.people[person].position)
        #expect(!boundary.contains(position))
    }

    @Test func noBoundaryKeepsExistingMovement() throws {
        let (engine, person, points) = try returningTrip(
            day: 3 * Balance.daysPerSeason + 1, minute: Balance.dinnerEndMinute)
        #expect(engine.world.fairResidentMovementBoundary == nil)
        #expect(engine.snapshot.workers.first { $0.id == engine.world.people[person].id }?.isRouteDelayed == false)
        engine.advanceFairResidentTrips()
        #expect(engine.world.failure == nil)
        #expect(engine.world.people[person].position != points[0])
    }

    @Test func childAndEscortWaitAndResumeTogether() throws {
        let (engine, adult, points) = try returningTrip(
            day: 3 * Balance.daysPerSeason + 1, minute: Balance.dinnerEndMinute)
        let child = try #require(engine.world.people.indices.first {
            $0 != adult && engine.world.people[$0].homeID == engine.world.people[adult].homeID
        })
        let adultJourney = engine.world.people[adult].journey
        let childID = engine.world.people[child].id
        engine.world.people[child].kind = .child
        engine.world.people[child].position = points[0]
        engine.world.people[child].journey = adultJourney
        engine.world.fairResidentTrips?[0].childIDs = [childID]
        var boundary = FairResidentMovementBoundary(minimum: points[1], maximum: points[1], stopsNewEntry: true)
        try engine.setFairResidentMovementBoundary(boundary).get()
        engine.advanceFairResidentTrips()
        #expect(engine.world.people[adult].position == points[0])
        #expect(engine.world.people[child].position == points[0])
        #expect(engine.snapshot.workers.first { $0.id == engine.world.people[child].id }?.isRouteDelayed == true)
        boundary.stopsNewEntry = false
        try engine.setFairResidentMovementBoundary(boundary).get()
        engine.advanceFairResidentTrips()
        #expect(engine.world.failure == nil)
        #expect(engine.world.people[child].position == engine.world.people[adult].position)
        #expect(engine.world.people[child].position != points[0])
    }

    @Test(arguments: [GroupTimingCase.matching, .differentPace, .differentSteps])
    func savedGroupTimingsMustMatch(case timing: GroupTimingCase) throws {
        let (engine, adult, points) = try returningTrip(
            day: 3 * Balance.daysPerSeason + 1, minute: Balance.dinnerEndMinute)
        let child = try #require(engine.world.people.indices.first {
            $0 != adult && engine.world.people[$0].homeID == engine.world.people[adult].homeID
        })
        let childID = engine.world.people[child].id
        var adultJourney = try #require(engine.world.people[adult].journey)
        let pace = try #require(adultJourney.walkingMinutesPerHouseWidth)
        adultJourney.stepMinutes = Array(repeating: pace, count: points.count - 1)
        adultJourney.remainingOnEdge = pace / 2
        var childJourney = adultJourney
        switch timing {
        case .matching: break
        case .differentPace: childJourney.walkingMinutesPerHouseWidth = pace * 2
        case .differentSteps: childJourney.stepMinutes?[0] = pace * 2
        }
        engine.world.people[adult].journey = adultJourney
        engine.world.people[child].kind = .child
        engine.world.people[child].position = points[0]
        engine.world.people[child].journey = childJourney
        engine.world.fairResidentTrips?[0].childIDs = [childID]

        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.setFairResidentSoloEnabled(true))
        restored.advanceFairResidentTrips()
        if timing == .matching {
            #expect(restored.world.failure == nil)
            #expect(restored.world.people[adult].position != points[0])
            #expect(restored.world.people[adult].position == restored.world.people[child].position)
        } else {
            #expect(restored.world.failure == "Invalid or interrupted fair group journey.")
            #expect(restored.world.people[adult].position == points[0])
            #expect(restored.world.people[child].position == points[0])
            #expect(restored.world.people[adult].journey?.next == adultJourney.next)
            #expect(restored.world.people[child].journey?.next == childJourney.next)
            #expect(restored.world.people[adult].journey?.remainingOnEdge == adultJourney.remainingOnEdge)
            #expect(restored.world.people[child].journey?.remainingOnEdge == childJourney.remainingOnEdge)
            #expect(restored.world.people[child].journey?.walkingMinutesPerHouseWidth ==
                    childJourney.walkingMinutesPerHouseWidth)
            #expect(restored.world.people[child].journey?.stepMinutes == childJourney.stepMinutes)
        }
    }

    @Test func waitsAcrossLastFairMidnightAndMorningAssignment() throws {
        let day = 3 * Balance.daysPerSeason + Balance.fairDays
        let (engine, person, points) = try returningTrip(day: day, minute: Balance.minutesPerDay - 1)
        let boundary = FairResidentMovementBoundary(minimum: points[1], maximum: points[1], stopsNewEntry: true)
        try engine.setFairResidentMovementBoundary(boundary).get()
        engine.advance(minutes: 1)
        #expect(engine.world.day == day + 1)
        #expect(engine.world.failure == nil)
        #expect(engine.world.fairSiteReservation == nil)
        engine.advance(minutes: 1)
        #expect(engine.world.failure == nil)
        #expect(engine.world.people[person].position == points[0])
        engine.advance(minutes: Balance.workStartMinute)
        #expect(engine.world.failure == nil)
        #expect(engine.world.people[person].journey?.purpose == .fair)
        #expect(engine.world.people[person].position == points[0])

        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.setFairResidentSoloEnabled(true))
        var open = boundary
        open.stopsNewEntry = false
        try restored.setFairResidentMovementBoundary(open).get()
        for _ in 0..<Balance.minutesPerDay where !(restored.world.fairResidentTrips ?? []).isEmpty {
            restored.advance(minutes: 1)
            if restored.world.failure != nil { break }
        }
        #expect(restored.world.failure == nil)
        #expect((restored.world.fairResidentTrips ?? []).isEmpty)
    }

    @Test func slippedReturnCrossesFairWeekMidnightWithoutBoundary() throws {
        let day = 3 * Balance.daysPerSeason + Balance.fairDays
        let (engine, person, points) = try returningTrip(day: day, minute: Balance.minutesPerDay - 1)
        let now = (day - 1) * Balance.minutesPerDay + engine.world.minute
        engine.world.people[person].slipDelayUntil = now + 3
        engine.advance(minutes: 1)
        #expect(engine.world.failure == nil)
        #expect(engine.world.day == day + 1)
        #expect(engine.world.fairSiteReservation == nil)
        #expect(engine.world.people[person].position == points[0])

        let restored = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.setFairResidentSoloEnabled(true))
        for _ in 0..<Balance.minutesPerDay where !(restored.world.fairResidentTrips ?? []).isEmpty {
            restored.advance(minutes: 1)
            if restored.world.failure != nil { break }
        }
        #expect(restored.world.failure == nil)
        #expect((restored.world.fairResidentTrips ?? []).isEmpty)
    }

    @Test func slipDelayRemainsVisibleWhenBoundaryOpens() throws {
        let day = 3 * Balance.daysPerSeason + 1
        let (engine, person, points) = try returningTrip(day: day, minute: Balance.dinnerEndMinute)
        var boundary = FairResidentMovementBoundary(minimum: points[1], maximum: points[1], stopsNewEntry: true)
        try engine.setFairResidentMovementBoundary(boundary).get()
        engine.world.people[person].slipDelayUntil = (day - 1) * Balance.minutesPerDay + engine.world.minute + 5
        boundary.stopsNewEntry = false
        try engine.setFairResidentMovementBoundary(boundary).get()
        #expect(engine.snapshot.workers.first { $0.id == engine.world.people[person].id }?.isRouteDelayed == true)
    }

    @Test(arguments: [false, true], [false, true])
    func slippedGroupWaitsAndResumesAfterReload(childSlips: Bool, boundaryEnabled: Bool) throws {
        let day = 3 * Balance.daysPerSeason + 1
        let (engine, adult, points) = try returningTrip(day: day, minute: Balance.dinnerEndMinute)
        let child = try #require(engine.world.people.indices.first {
            $0 != adult && engine.world.people[$0].homeID == engine.world.people[adult].homeID
        })
        let adultID = engine.world.people[adult].id
        let childID = engine.world.people[child].id
        var journey = try #require(engine.world.people[adult].journey)
        journey.remainingOnEdge = engine.world.journeyStepMinutes(journey, at: 0) / 2
        engine.world.people[adult].journey = journey
        engine.world.people[child].kind = .child
        engine.world.people[child].position = points[0]
        engine.world.people[child].journey = journey
        engine.world.fairResidentTrips?[0].childIDs = [childID]

        let delay = Balance.slipTravelDelayMinutes
        try #require(delay > 1)
        let now = (day - 1) * Balance.minutesPerDay + engine.world.minute
        engine.world.people[childSlips ? child : adult].slipDelayUntil = now + delay
        let boundary = FairResidentMovementBoundary(minimum: points[1], maximum: points[1], stopsNewEntry: true)
        if boundaryEnabled { try engine.setFairResidentMovementBoundary(boundary).get() }

        engine.advance(minutes: 1)
        #expect(engine.world.failure == nil)
        for i in [adult, child] {
            #expect(engine.world.people[i].position == points[0])
            #expect(engine.world.people[i].journey?.next == journey.next)
            #expect(engine.world.people[i].journey?.remainingOnEdge == journey.remainingOnEdge)
        }
        for id in [adultID, childID] {
            let view = try #require(engine.snapshot.workers.first { $0.id == id })
            #expect(view.isRouteDelayed)
            #expect(view.routeProgress > 0)
        }

        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.setFairResidentSoloEnabled(true))
        restored.advance(minutes: delay - 2)
        for i in [adult, child] {
            #expect(restored.world.people[i].position == points[0])
            #expect(restored.world.people[i].journey?.remainingOnEdge == journey.remainingOnEdge)
        }
        for id in [adultID, childID] {
            #expect(restored.snapshot.workers.first { $0.id == id }?.isRouteDelayed == true)
        }
        restored.advance(minutes: 1)
        engine.advance(minutes: delay - 1)
        #expect(restored.world.failure == nil)
        for i in [adult, child] {
            #expect(restored.world.people[i].position == engine.world.people[i].position)
            #expect(restored.world.people[i].journey?.next == engine.world.people[i].journey?.next)
            #expect(restored.world.people[i].journey?.remainingOnEdge ==
                    engine.world.people[i].journey?.remainingOnEdge)
            #expect(restored.world.people[i].position != points[0])
        }
        for id in [adultID, childID] {
            #expect(restored.snapshot.workers.first { $0.id == id }?.isRouteDelayed == false)
        }
    }

    @Test func waitingTripRetainsItsRouteIfOldHouseDisappears() throws {
        let (engine, person, points) = try returningTrip(
            day: 3 * Balance.daysPerSeason + 1, minute: Balance.dinnerEndMinute)
        try engine.setFairResidentMovementBoundary(.init(
            minimum: points[1], maximum: points[1], stopsNewEntry: true)).get()
        let oldHomeID = try #require(engine.world.people[person].homeID)
        engine.world.houses.removeAll { $0.id == oldHomeID }
        engine.advanceFairResidentTrips()
        #expect(engine.world.failure == nil)
        #expect(engine.world.people[person].journey?.points == points)
        #expect(engine.world.people[person].position == points[0])
    }

    @Test func openBoundaryReloadsStoppedAndPreviewDoesNotAdvanceIntoIt() throws {
        let (engine, person, points) = try returningTrip(
            day: 3 * Balance.daysPerSeason + 1, minute: Balance.dinnerEndMinute)
        var boundary = FairResidentMovementBoundary(minimum: points[2], maximum: points[2], stopsNewEntry: true)
        try engine.setFairResidentMovementBoundary(boundary).get()
        let id = engine.world.people[person].id
        let view = try #require(engine.snapshot.workers.first { $0.id == id })
        #expect(view.isRouteDelayed)
        #expect(view.route == points)
        #expect(view.routeStepMinutes.count == points.count - 1)

        boundary.stopsNewEntry = false
        try engine.setFairResidentMovementBoundary(boundary).get()
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.world.fairResidentMovementBoundary?.stopsNewEntry == true)
        #expect(restored.setFairResidentSoloEnabled(true))
        restored.advanceFairResidentTrips()
        #expect(restored.world.people[person].position == points[1])
        #expect(restored.snapshot.workers.first { $0.id == id }?.isRouteDelayed == true)
    }

    @Test(arguments: [false, true], [false, true])
    func arrivalAtStallAfterClosingReturnsWithoutServing(nextDay: Bool, boundaryEnabled: Bool) throws {
        let (engine, person, _) = try returningTrip(
            day: 3 * Balance.daysPerSeason + 1, minute: Balance.fairCloseMinute)
        let site = try #require(engine.world.fairSiteReservation)
        let stall = try #require(site.residentStallPath(for: .west))
        var trip = try #require(engine.world.fairResidentTrips?.first)
        trip.phase = .toStall
        trip.stallPoints = stall
        var journey = World.Journey(purpose: .fair, points: stall)
        journey.next = stall.count - 1
        engine.world.people[person].position = stall[stall.count - 2]
        engine.world.people[person].journey = journey
        engine.world.fairResidentTrips = [trip]
        let wallet = engine.world.fairState?.wallet
        let food = engine.world.fairState?.foodStalls
        let distant = try #require(trip.outwardPoints.first)
        if boundaryEnabled {
            try engine.setFairResidentMovementBoundary(.init(
                minimum: distant, maximum: distant, stopsNewEntry: false)).get()
        } else if nextDay {
            let now = (engine.world.day - 1) * Balance.minutesPerDay + engine.world.minute
            engine.world.people[person].slipDelayUntil = now + 1
            engine.advanceFairResidentTrips()
            #expect(engine.world.fairResidentTrips?.first?.movementBoundarySite == site)
            engine.world.people[person].slipDelayUntil = nil
        }
        if nextDay {
            engine.world.day += 1
            engine.world.minute = Balance.fairOpenMinute + 1
        }
        engine.advanceFairResidentTrips()
        #expect(engine.world.failure == nil)
        #expect(engine.world.fairResidentTrips?.first?.phase == .fromStall)
        #expect(engine.world.fairState?.wallet == wallet)
        #expect(engine.world.fairState?.foodStalls?.stalls.map(\.staffWages) == food?.stalls.map(\.staffWages))
    }
}
