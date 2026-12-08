import Foundation
import Testing
@testable import GameCore

@Suite struct ContractTests {
    @Test func mockSnapshotHasCurrentSchemaVersion() {
        #expect(MockWorldSnapshot.make().schemaVersion == 14)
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

    @Test func severityOrdering() {
        #expect(EventSeverity.low < .critical)
    }
}

@Suite struct CastleContractTests {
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
