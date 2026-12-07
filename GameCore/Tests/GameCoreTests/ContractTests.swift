import Foundation
import Testing
@testable import GameCore

@Suite struct ContractTests {
    @Test func mockSnapshotHasSchemaVersion5() {
        #expect(MockWorldSnapshot.make().schemaVersion == 5)
    }

    @Test func mockSnapshotRoundTripsThroughJSON() throws {
        let snapshot = MockWorldSnapshot.make()
        let data = try JSONEncoder().encode(snapshot)
        let decoded = try JSONDecoder().decode(WorldSnapshot.self, from: data)
        #expect(decoded.workers == snapshot.workers)
        #expect(decoded.castle == snapshot.castle)
        #expect(decoded.season == snapshot.season)
    }

    @Test func severityOrdering() {
        #expect(EventSeverity.low < .critical)
    }
}
