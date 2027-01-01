import Foundation
import Testing
@testable import GameCore

struct FairResidentReturnTests {
    @Test func rideBecomesAvailableWhenOnlyRiderDies() throws {
        var world = World(seed: 2)
        world.day = 3 * Balance.daysPerSeason + 1
        world.minute = Balance.dinnerEndMinute + 1
        addFairEligibleResidents(&world)
        let engine = GameEngine(world: world)
        let first = try #require(engine.world.people.indices.first)
        let second = try #require(engine.world.people.indices.first {
            engine.world.people[$0].homeID != engine.world.people[first].homeID
        })
        let home1 = try #require(engine.world.houses.first { $0.id == engine.world.people[first].homeID })
        let home2 = try #require(engine.world.houses.first { $0.id == engine.world.people[second].homeID })
        let site = try #require(engine.world.fairSiteReservation)
        let route1 = try #require(engine.fairResidentRoute(from: home1.position, site: site))
        let route2 = try #require(engine.fairResidentRoute(from: home2.position, site: site))
        let stall = try #require(site.residentStallPath(for: .west))
        let ride = try #require(site.residentRidePath(for: .west))
        engine.world.people[second].position = ride.last
        _ = try engine.recordFairResidentArrival(adultID: engine.world.people[second].id, childIDs: []).get()
        engine.world.people[first].isDead = true
        var active = World.FairResidentTrip(
            day: world.day, adultID: engine.world.people[first].id, childIDs: [], homeID: home1.id,
            outwardPoints: route1.points, stallPoints: stall,
            returnMinute: Balance.fairCloseMinute - 1, phase: .riding
        )
        active.rideAttraction = .carousel
        active.ridePoints = ride
        active.rideStartMinute = world.minute - 2
        active.rideEndMinute = world.minute + 15
        var waiting = World.FairResidentTrip(
            day: world.day, adultID: engine.world.people[second].id, childIDs: [], homeID: home2.id,
            outwardPoints: route2.points, stallPoints: stall,
            returnMinute: Balance.fairCloseMinute - 1, phase: .waitingForRide
        )
        waiting.rideAttraction = .carousel
        waiting.ridePoints = ride
        engine.world.fairResidentTrips = [active, waiting]
        #expect(engine.setFairResidentSoloEnabled(true))
        engine.setFairResidentRidesEnabled(true)

        engine.advanceFairResidentTrips()

        #expect(engine.world.failure == nil)
        #expect(engine.world.fairResidentTrips?.count == 1)
        #expect(engine.world.fairResidentTrips?.first?.phase == .riding)
        #expect(engine.world.fairResidentTrips?.first?.adultID == engine.world.people[second].id)
    }

    @Test(arguments: [
        World.FairResidentTrip.Phase.outbound, .toStall, .visiting, .toRide,
        .waitingForRide, .riding, .fromRide
    ])
    func childTurnsHomeAfterEscortDies(phase: World.FairResidentTrip.Phase) throws {
        var world = World(seed: 2)
        world.day = 3 * Balance.daysPerSeason + 1
        world.minute = Balance.dinnerEndMinute + 1
        addFairEligibleResidents(&world)
        let engine = GameEngine(world: world)
        let home = try #require(engine.world.houses.first)
        let members = engine.world.people.indices.filter { engine.world.people[$0].homeID == home.id }
        try #require(members.count >= 2)
        let adult = members[0], child = members[1]
        engine.world.people[adult].isDead = true
        engine.world.people[child].kind = .child
        let site = try #require(engine.world.fairSiteReservation)
        let route = try #require(engine.fairResidentRoute(from: home.position, site: site))
        let stall = try #require(site.residentStallPath(for: .west))
        let ride = try #require(site.residentRidePath(for: .west))
        var trip = World.FairResidentTrip(
            day: world.day, adultID: engine.world.people[adult].id,
            childIDs: [engine.world.people[child].id], homeID: home.id,
            outwardPoints: route.points, stallPoints: stall,
            returnMinute: Balance.fairCloseMinute - 1, phase: phase
        )
        if [.toRide, .waitingForRide, .riding, .fromRide].contains(phase) {
            trip.rideAttraction = .carousel
            trip.ridePoints = ride
        }
        if phase == .riding {
            trip.rideStartMinute = world.minute - 2
            trip.rideEndMinute = world.minute + 15
        }
        let points: [GridPoint]?
        switch phase {
        case .outbound: points = route.points
        case .toStall: points = stall
        case .toRide: points = ride
        case .fromRide: points = Array(ride.reversed())
        case .visiting, .waitingForRide, .riding: points = nil
        case .fromStall, .returning: return
        }
        if let points {
            var journey = World.Journey(purpose: .fair, points: points)
            journey.next = min(3, points.count - 1)
            journey.remainingOnEdge = engine.world.journeyStepMinutes(journey, at: journey.next - 1) / 2
            engine.world.people[child].position = points[journey.next - 1]
            engine.world.people[child].journey = journey
        } else {
            engine.world.people[child].position = phase == .visiting ? stall.last : ride.last
            engine.world.people[child].journey = nil
        }
        engine.world.fairResidentTrips = [trip]

        let restored = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.setFairResidentSoloEnabled(true))
        restored.advance(minutes: 1)
        #expect(restored.world.failure == nil)
        let rerestored = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(restored.world)))
        #expect(rerestored.setFairResidentSoloEnabled(true))
        for _ in 0..<Balance.minutesPerDay where !(rerestored.world.fairResidentTrips ?? []).isEmpty {
            rerestored.advance(minutes: 1)
            if rerestored.world.failure != nil { break }
        }
        #expect(rerestored.world.failure == nil)
        #expect((rerestored.world.fairResidentTrips ?? []).isEmpty)
        #expect(rerestored.world.people[child].journey == nil)
        #expect(rerestored.world.people[child].position == nil ||
                rerestored.world.people[child].position == home.position)
    }

    @Test(arguments: [World.FairResidentTrip.Phase.fromStall, .returning])
    func childContinuesHomeAfterEscortDies(phase: World.FairResidentTrip.Phase) throws {
        var world = World(seed: 2)
        world.day = 3 * Balance.daysPerSeason + 1
        world.minute = Balance.dinnerEndMinute + 1
        addFairEligibleResidents(&world)
        let engine = GameEngine(world: world)
        let home = try #require(engine.world.houses.first)
        let members = engine.world.people.indices.filter { engine.world.people[$0].homeID == home.id }
        try #require(members.count >= 2)
        let adult = members[0], child = members[1]
        engine.world.people[adult].isDead = true
        engine.world.people[child].kind = .child
        let site = try #require(engine.world.fairSiteReservation)
        let route = try #require(engine.fairResidentRoute(from: home.position, site: site))
        let stallPoints = try #require(site.residentStallPath(for: .west))
        let points = Array((phase == .fromStall ? stallPoints : route.points).reversed())
        engine.world.people[adult].journey = .init(purpose: .fair, points: points)
        engine.world.people[child].position = points[0]
        engine.world.people[child].journey = .init(purpose: .fair, points: points)
        engine.world.fairResidentTrips = [.init(
            day: world.day, adultID: engine.world.people[adult].id,
            childIDs: [engine.world.people[child].id], homeID: home.id,
            outwardPoints: route.points, stallPoints: stallPoints,
            returnMinute: Balance.fairCloseMinute - 1, phase: phase
        )]

        let restored = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.setFairResidentSoloEnabled(true))
        for _ in 0..<Balance.minutesPerDay where !(restored.world.fairResidentTrips ?? []).isEmpty {
            restored.advance(minutes: 1)
            if restored.world.failure != nil { break }
        }
        #expect(restored.world.failure == nil)
        #expect((restored.world.fairResidentTrips ?? []).isEmpty)
        #expect(restored.world.people[child].journey == nil)
        #expect(restored.world.people[child].position == nil ||
                restored.world.people[child].position == home.position)
    }
}
