import Foundation
import Testing
@testable import GameCore

@Suite struct RoadWideningMigrationTests {
    private func legacyWorld(seed: UInt64) -> World {
        var world = World(seed: seed)
        world.roads = StarterLayout.sorted(StarterLayout.roadCells)
        world.squareCells = StarterLayout.sorted(StarterLayout.squareCells)
        world.squareFootpaths = nil
        // This fixture represents a save from before the station and bus
        // migrations. Their modern placements cannot be retained after the
        // fixture replaces the roads with the old layout.
        world.trainStation = nil
        world.busService = nil
        for i in world.houses.indices {
            world.houses[i].position = [GridPoint(x: 2, y: 2), GridPoint(x: 7, y: 2)][i]
        }
        for i in world.buildings.indices {
            switch world.buildings[i].type {
            case .school: world.buildings[i].position = GridPoint(x: 3, y: 4)
            case .woodGathererOffice: world.buildings[i].position = GridPoint(x: 6, y: 4)
            case .ironGathererOffice: world.buildings[i].position = GridPoint(x: 3, y: 6)
            case .stoneGathererOffice: world.buildings[i].position = GridPoint(x: 5, y: 6)
            case .huntingOffice: world.buildings[i].position = GridPoint(x: 9, y: 2)
            case .chickenCoop: world.buildings[i].position = GridPoint(x: 5, y: 5)
            default: break
            }
        }
        for i in world.cats.indices {
            if let home = world.houses.first(where: { $0.id == world.cats[i].homeID }) {
                world.cats[i].position = home.position
            }
        }
        world.roadWideningVersion = nil
        return world
    }

    @Test func legacyVillageMigratesOnceWithoutChangingRandomness() throws {
        let legacy = legacyWorld(seed: 42)
        let engine = GameEngine(world: legacy)
        #expect(engine.world.failure == nil)
        let migrated = engine.world
        #expect(migrated.roadWideningVersion == 2)
        #expect(Set(legacy.roads).isSubset(of: Set(migrated.roads)))
        #expect(Set(migrated.roads).isDisjoint(with: Set(migrated.houses.map(\.position) +
            migrated.buildings.map(\.position) + migrated.gatherables.map(\.position))))
        #expect(migrated.rng == legacy.rng)
        let data = try JSONEncoder().encode(migrated)
        let reloaded = GameEngine(world: try JSONDecoder().decode(World.self, from: data))
        #expect(reloaded.world.roads == migrated.roads)
        #expect(reloaded.world.houses.map(\.position) == migrated.houses.map(\.position))
        #expect(reloaded.world.buildings.map(\.position) == migrated.buildings.map(\.position))
        #expect(reloaded.world.gatherables.map(\.position) == migrated.gatherables.map(\.position))
    }

    @Test func activePersonAndAnimalKeepProgressAndRemainingTime() throws {
        var legacy = legacyWorld(seed: 8)
        let a = GridPoint(x: 30, y: 30), b = GridPoint(x: 31, y: 30)
        let end = GridPoint(x: 32, y: 30)
        legacy.people[0].position = a
        legacy.people[0].journey = .init(purpose: .exploration, points: [a, b, end],
                                         remainingOnEdge: 3, stepMinutes: [4, 6])
        legacy.cats[0].position = a
        legacy.cats[0].journey = .init(points: [a, b, end], remaining: 3,
                                        stepMinutes: [4, 6])
        let engine = GameEngine(world: legacy)
        #expect(engine.world.failure == nil)
        let person = try #require(engine.world.people[0].journey)
        let cat = try #require(engine.world.cats[0].journey)
        #expect(person.points.last == end && cat.points.last == end)
        #expect(abs(person.remainingOnEdge + (person.stepMinutes?.dropFirst().reduce(0, +) ?? 0) - 9) < 1e-8)
        #expect(abs(cat.remaining + (cat.stepMinutes?.dropFirst().reduce(0, +) ?? 0) - 9) < 1e-8)
        #expect(abs(engine.world.routeTimes(person).progress - 0.25) < 1e-8)
        let view = try #require(engine.world.animalViews().first { $0.id == legacy.cats[0].id })
        #expect(abs(view.routeProgress - 0.25) < 1e-8)
    }

    @Test func failedMigrationDoesNotCommitPartialGeometry() {
        var legacy = legacyWorld(seed: 42)
        legacy.people[0].journey = .init(purpose: .home, points: [])
        let engine = GameEngine(world: legacy)
        #expect(engine.world.failure != nil)
        #expect(engine.world.roadWideningVersion == nil)
        #expect(engine.world.roads == legacy.roads)
        #expect(engine.world.houses.map(\.position) == legacy.houses.map(\.position))
    }

    @Test func activeCarriageAndReservedReturnUseConnectedMigratedRoads() throws {
        var legacy = legacyWorld(seed: 9)
        let a = GridPoint(x: 4, y: 1), b = GridPoint(x: 4, y: 2), c = GridPoint(x: 4, y: 3)
        let outbound = World.Journey(purpose: .workplace, points: [a, b, c],
                                     remainingOnEdge: 2, stepMinutes: [4, 6])
        let back = World.Journey(purpose: .home, points: [c, b, a, legacy.main.position],
                                 stepMinutes: [3, 4, 5])
        legacy.queenVisitTrip = .init(day: legacy.day, phase: .outbound,
                                     buildingID: legacy.houses[0].id, position: a,
                                     journey: outbound, returnJourney: back, duration: 10,
                                     usesCarriage: true)
        let engine = GameEngine(world: legacy)
        #expect(engine.world.failure == nil)
        let trip = try #require(engine.world.queenVisitTrip)
        let route = try #require(trip.journey)
        let returnRoute = try #require(trip.returnJourney)
        #expect(route.points.last == returnRoute.points.first)
        #expect(returnRoute.points.last == legacy.main.position)
        #expect(abs(route.remainingOnEdge + (route.stepMinutes?.dropFirst().reduce(0, +) ?? 0) - 8) < 1e-8)
        #expect(abs((returnRoute.stepMinutes?.reduce(0, +) ?? 0) - 12) < 1e-8)
        #expect(Set(route.points + returnRoute.points).isSubset(of:
            Set(engine.world.roads).union([engine.world.main.position])))
    }
}
