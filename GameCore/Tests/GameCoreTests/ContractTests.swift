import Foundation
import Testing
@testable import GameCore

@Suite struct ContractTests {
    @Test func mockSnapshotHasCurrentSchemaVersion() {
        #expect(MockWorldSnapshot.make().schemaVersion == 15)
    }

    @Test func mockSnapshotRoundTripsThroughJSON() throws {
        let snapshot = MockWorldSnapshot.make()
        let data = try JSONEncoder().encode(snapshot)
        let decoded = try JSONDecoder().decode(WorldSnapshot.self, from: data)
        #expect(decoded.workers == snapshot.workers)
        #expect(decoded.castle == snapshot.castle)
        #expect(decoded.castle.position == StarterLayout.main)
        #expect(decoded.workers.allSatisfy { $0.route.isEmpty })
        #expect(decoded.season == snapshot.season)
        #expect(decoded.roads == snapshot.roads)
        #expect(decoded.squareCells == snapshot.squareCells)
    }

    @Test func activeRouteMatchesRemainingJourneyAndRestores() throws {
        let engine = GameEngine(seed: 91)
        engine.advance(minutes: Balance.departureMinute + 1)
        let person = try #require(engine.world.people.first { $0.journey != nil })
        let journey = try #require(person.journey)
        let view = try #require(engine.snapshot.workers.first { $0.id == person.id })
        #expect(view.route == Array(journey.points[max(0, journey.next - 1)...]))
        #expect(view.route.last == view.destination)
        #expect(engine.snapshot.castle.position == engine.world.main.position)
        let restored = try JSONDecoder().decode(WorldSnapshot.self, from: JSONEncoder().encode(engine.snapshot))
        #expect(restored.workers.first { $0.id == person.id }?.route == view.route)
    }

    @Test func queenJourneySnapshotAndLegacySnapshotDecode() throws {
        var world = World(seed: 91)
        let destination = GridPoint(x: world.main.position.x + 1, y: world.main.position.y)
        world.queenMarketTrip = .init(day: world.day, phase: .outbound, marketID: nil,
                                      position: world.main.position,
                                      journey: .init(purpose: .shopping, points: [world.main.position, destination],
                                                     remainingOnEdge: 0.5))
        let snapshot = world.snapshot()
        #expect(snapshot.castle.queenPosition == world.main.position)
        #expect(snapshot.castle.queenRoute == [world.main.position, destination])
        #expect(snapshot.castle.queenRouteProgress != nil)
        let decoded = try JSONDecoder().decode(WorldSnapshot.self, from: JSONEncoder().encode(snapshot))
        #expect(decoded.castle == snapshot.castle)

        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(snapshot)) as? [String: Any])
        var castle = try #require(json["castle"] as? [String: Any])
        for key in ["queenPosition", "queenRoute", "queenRouteProgress", "queenRouteStepMinutes"] {
            castle.removeValue(forKey: key)
        }
        json["castle"] = castle
        let legacy = try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(legacy.castle.queenPosition == nil)
    }

    @Test func severityOrdering() {
        #expect(EventSeverity.low < .critical)
    }
}

@Suite struct CastleContractTests {
    @Test func treasuryChestsReflectEarningsNotSpending() throws {
        var world = World(seed: 3)
        func chests(_ world: World) -> Int? {
            world.snapshot().castle.rooms.first { $0.room == .treasury }?.chestCount
        }
        #expect(chests(world) == 2)
        world.queenEarned = 9_999
        #expect(chests(world) == 2)
        world.queenEarned = 10_000
        world.queenSpent = 99_999
        #expect(chests(world) == 3)
        world.queenEarned = 20_000
        let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))
        #expect(chests(restored) == 4)
        #expect(restored.snapshot().queen.moneyEarnedTotal == 20_000)
    }

    @Test func castleExposesMainBuildingIdentity() {
        let engine = GameEngine(seed: 3)
        let castle = engine.snapshot.castle
        #expect(castle.id == engine.world.main.id)
        #expect(castle.name == engine.world.main.name)
        #expect(castle.level == engine.snapshot.queen.mainBuildingLevel)
        #expect(!engine.snapshot.buildings.contains { $0.id == castle.id })
        #expect(engine.snapshot.houses.allSatisfy { $0.id != castle.id })
    }
}
